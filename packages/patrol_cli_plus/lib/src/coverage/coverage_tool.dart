// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;

import 'package:adb_plus/adb.dart';
import 'package:coverage/coverage.dart' as coverage;
import 'package:dispose_scope/dispose_scope.dart';
import 'package:file/file.dart';
import 'package:glob/glob.dart';
import 'package:patrol_cli_plus/src/base/logger.dart';
import 'package:patrol_cli_plus/src/coverage/collect_stats.dart';
import 'package:patrol_cli_plus/src/coverage/coverage_common.dart';
import 'package:patrol_cli_plus/src/coverage/device_to_host_port_transformer.dart';
import 'package:patrol_cli_plus/src/coverage/service_extension_wait.dart';
import 'package:patrol_cli_plus/src/coverage/vm_connection_details.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';
import 'package:platform/platform.dart';
import 'package:process/process.dart';
import 'package:vm_service/vm_service_io.dart';

/// How long one test's coverage may take to collect. `flutter test
/// --coverage` sets no limit of its own; this one only ends a connection that
/// hangs, so the next test can start. patrol_plus waits longer than this for
/// the collection to end.
const coverageCollectTimeout = Duration(seconds: 60);

/// What [collect] answers, or a [TimeoutException] when it takes longer than
/// [limit], after calling [close] to end the connection it waits on.
Future<T> collectWithin<T>(
  Duration limit,
  Future<T> Function() collect, {
  required Future<void> Function() close,
}) async {
  try {
    return await collect().timeout(limit);
  } finally {
    unawaited(close());
  }
}

class CoverageTool {
  CoverageTool({
    required FileSystem fs,
    required Directory rootDirectory,
    required ProcessManager processManager,
    required Platform platform,
    required Adb adb,
    required DisposeScope parentDisposeScope,
    required Logger logger,
  }) : _fs = fs,
       _rootDirectory = rootDirectory,
       _processManager = processManager,
       _platform = platform,
       _adb = adb,
       _logger = logger,
       _disposeScope = DisposeScope() {
    _disposeScope.disposedBy(parentDisposeScope);
  }

  final FileSystem _fs;
  final Directory _rootDirectory;
  final ProcessManager _processManager;
  final Platform _platform;
  final Adb _adb;
  final Logger _logger;
  final DisposeScope _disposeScope;

  /// Why coverage of one test or more is missing from the report.
  final _failures = <String>[];

  /// Collects the coverage of each test until the app's VM service addresses
  /// stop coming, then writes the report. Returns why coverage is missing from
  /// it, and nothing when it is complete.
  Future<List<String>> run({
    required Device device,
    required Set<RegExp> packagesRegExps,
    required TargetPlatform platform,
    required Logger logger,
    required Set<Glob> ignoreGlobs,
    required FlutterCommand flutterCommand,
    bool includeWorkspacePackages = false,
    Stream<VMConnectionDetails>? vmConnectionStream,
    bool proactive = false,
  }) async {
    final homeDirectory =
        _platform.environment['HOME'] ?? _platform.environment['USERPROFILE'];
    final hitMap = <String, coverage.HitMap>{};
    _failures.clear();

    // Resolved once per run; the package_config.json contents do not change
    // mid-run and we'd otherwise re-walk + re-parse for every test isolate.
    final packages = await getCoveragePackages(
      rootDirectory: _rootDirectory,
      packagesRegExps: packagesRegExps,
      includeWorkspacePackages: includeWorkspacePackages,
      logger: _logger,
    );

    await _disposeScope.run((scope) async {
      final Stream<VMConnectionDetails> vmConnectionDetailsStream;

      final portTransformer = DeviceToHostPortTransformer(
        device: device,
        devicePlatform: platform,
        adb: _adb,
        logger: logger,
      );

      if (vmConnectionStream != null) {
        vmConnectionDetailsStream = vmConnectionStream
            .transform(portTransformer)
            .asBroadcastStream();
      } else {
        final logsProcess =
            await _processManager.start(
                [
                  flutterCommand.executable,
                  ...flutterCommand.arguments,
                  'logs',
                  '-d',
                  device.id,
                ],
                workingDirectory: homeDirectory,
                runInShell: true,
              )
              ..disposedBy(scope);

        vmConnectionDetailsStream = logsProcess.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .map(VMConnectionDetails.tryExtractFromLogs)
            .where((details) => details != null)
            .cast<VMConnectionDetails>()
            .transform(portTransformer)
            .asBroadcastStream();
      }

      if (proactive) {
        // Proactive mode: collect immediately from each VM URI without
        // waiting for extension events. Used on iOS where COVERAGE_ENABLED
        // is skipped to avoid keeping the VM service alive.
        // Skip the first URI (discovery phase — no test runs, no coverage).
        var count = 0;
        var skippedFirst = false;
        final coverageCollectionCompleter = Completer<void>()
          ..disposedBy(scope, null);
        vmConnectionDetailsStream
            .asyncMap((details) async {
              if (!skippedFirst) {
                skippedFirst = true;
                logger.detail('Skipping discovery VM URI');
                return <String, coverage.HitMap>{};
              }
              final service = await vmServiceConnectUri(
                details.webSocketUri.toString(),
              );
              Timer? cleanupTimer;
              try {
                cleanupTimer = Timer(const Duration(seconds: 5), () {
                  logger.warn(
                    'Proactive coverage timed out, closing connection',
                  );
                  service.dispose();
                });
                final data = await coverage.collect(
                  details.uri,
                  false,
                  false,
                  false,
                  packages,
                  serviceOverrideForTesting: service,
                );
                cleanupTimer.cancel();
                return await coverage.HitMap.parseJson(
                  data['coverage'] as List<Map<String, dynamic>>,
                );
              } on Exception catch (e) {
                cleanupTimer?.cancel();
                logger.warn('Proactive coverage failed for ${details.uri}: $e');
                return <String, coverage.HitMap>{};
              } finally {
                try {
                  await service.dispose();
                } catch (_) {}
              }
            })
            .listen((cov) {
              hitMap.merge(cov);
              logger.info('Collected proactive coverage ${++count}');
            })
          ..onDone(coverageCollectionCompleter.complete)
          ..disposedBy(scope);
        await coverageCollectionCompleter.future;
      } else {
        // Event-based mode: skip the first VM URI (test discovery phase) and
        // collect coverage from each subsequent URI via waitForCoverageCollection
        // events until the stream closes.
        var skippedFirst = false;
        var count = 0;
        final coverageCollectionCompleter = Completer<void>()
          ..disposedBy(scope, null);
        vmConnectionDetailsStream
            .asyncMap((details) async {
              if (!skippedFirst) {
                skippedFirst = true;
                logger.detail('Skipping discovery VM URI');
                return <String, coverage.HitMap>{};
              }
              try {
                return await _collectFromVM(
                  packages: packages,
                  connectionDetails: details,
                );
              } on Object catch (e) {
                // The app may be there and waiting for this collection.
                logger.warn('Coverage collection failed: $e');
                _failures.add('Coverage collection failed: $e');
                return <String, coverage.HitMap>{};
              }
            })
            .listen((cov) {
              if (cov.isNotEmpty) {
                hitMap.merge(cov);
                logger.info('Collected coverage ${++count}');
              }
            })
          ..onDone(coverageCollectionCompleter.complete)
          ..disposedBy(scope);
        await coverageCollectionCompleter.future;
      }

      await formatAndSaveLcovReport(
        fs: _fs,
        hitMap: hitMap,
        packagePath: _rootDirectory.path,
        ignoreGlobs: ignoreGlobs,
        logger: logger,
      );
    });
    return List.of(_failures);
  }

  Future<Map<String, coverage.HitMap>> _collectFromVM({
    required Set<String> packages,
    required VMConnectionDetails connectionDetails,
  }) async {
    final serviceClient = await vmServiceConnectUri(
      connectionDetails.webSocketUri.toString(),
    );
    _disposeScope.addDispose(serviceClient.dispose);

    var appIsReady = false;
    final mainIsolateId = await findCoverageMainIsolateId(
      VmServiceExtensionSource(serviceClient),
      callCoverageReady: (isolateId) async {
        appIsReady = true;
        final response = await serviceClient.callServiceExtension(
          'ext.patrol.coverageReady',
          isolateId: isolateId,
        );
        return response.json;
      },
      warn: _logger.warn,
    );
    if (mainIsolateId == null) {
      // Without a failure: an app that exits without getting ready ran no
      // test. A connection lost during the test looks the same and is only
      // warned about.
      if (appIsReady) {
        _failures.add('The app could not say which isolate ran the test.');
      }
      await serviceClient.dispose();
      return {};
    }

    // Dispose the polling connection BEFORE collecting coverage.
    // markTestCompleted (inside _collectAndMarkTestCompleted) unblocks the
    // binding, which triggers XCTest to launch the next test. If this
    // connection is still open at that point, terminate() fails.
    await serviceClient.dispose();

    return <String, coverage.HitMap>{}..merge(
      await _collectAndMarkTestCompleted(
        connectionDetails: connectionDetails,
        packages: packages,
        mainIsolateId: mainIsolateId,
      ),
    );
  }

  Future<Map<String, coverage.HitMap>> _collectAndMarkTestCompleted({
    required VMConnectionDetails connectionDetails,
    required Set<String> packages,
    required String mainIsolateId,
  }) async {
    Map<String, dynamic>? data;
    var hits = <String, coverage.HitMap>{};
    final stopwatch = Stopwatch()..start();
    try {
      final service = await vmServiceConnectUri(
        connectionDetails.webSocketUri.toString(),
      );
      final report = await collectWithin<Map<String, dynamic>>(
        coverageCollectTimeout,
        () => coverage.collect(
          connectionDetails.uri,
          false,
          false,
          false,
          packages,
          serviceOverrideForTesting: service,
        ),
        close: service.dispose,
      );
      data = report;
      hits = await coverage.HitMap.parseJson(
        report['coverage'] as List<Map<String, dynamic>>,
      );
    } on Object catch (e) {
      // Errors too: whatever goes wrong here, the test's lines are missing,
      // and the app below still has to be told to go on.
      _logger.warn(
        'coverage.collect() failed after ${stopwatch.elapsedMilliseconds} ms: '
        '$e',
      );
      _failures.add('coverage.collect() failed: $e');
    }
    if (logsCollectStats(_logger.level)) {
      _logger.detail(
        CoverageCollectStats.of(data, elapsed: stopwatch.elapsed).describe(),
      );
    }

    // Always send markTestCompleted so the binding unblocks, even if
    // coverage collection failed or timed out.
    try {
      final socket =
          await io.WebSocket.connect(connectionDetails.webSocketUri.toString())
            ..add(
              jsonEncode({
                'jsonrpc': '2.0',
                'id': 21,
                'method': 'ext.patrol.markTestCompleted',
                'params': {
                  'isolateId': mainIsolateId,
                  'command': 'markTestCompleted',
                },
              }),
            );
      await socket.close();
    } on Exception catch (e) {
      _logger.warn('markTestCompleted failed: $e');
    }

    return hits;
  }
}

extension<T> on Completer<T> {
  void disposedBy(DisposeScope disposeScope, T disposeValue) {
    disposeScope.addDispose(() {
      if (!isCompleted) {
        complete(disposeValue);
      }
    });
  }
}
