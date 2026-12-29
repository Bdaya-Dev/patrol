// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:io' as io show exit;
import 'dart:io' as p show Platform;
import 'dart:io' show stdin;

import 'package:adb_plus/adb.dart';
import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:ci/ci.dart' as ci;
import 'package:cli_completion/cli_completion.dart';
import 'package:dispose_scope/dispose_scope.dart';
import 'package:file/file.dart';
import 'package:file/local.dart';
import 'package:meta/meta.dart';
import 'package:patrol_cli_plus/src/analytics/analytics.dart';
import 'package:patrol_cli_plus/src/android/android_test_backend.dart';
import 'package:patrol_cli_plus/src/base/constants.dart' as constants;
import 'package:patrol_cli_plus/src/base/exceptions.dart';
import 'package:patrol_cli_plus/src/base/logger.dart';
import 'package:patrol_cli_plus/src/base/process.dart';
import 'package:patrol_cli_plus/src/base/redact.dart';
import 'package:patrol_cli_plus/src/commands/build.dart';
import 'package:patrol_cli_plus/src/commands/coverage.dart';
import 'package:patrol_cli_plus/src/commands/develop.dart';
import 'package:patrol_cli_plus/src/commands/devices.dart';
import 'package:patrol_cli_plus/src/commands/doctor.dart';
import 'package:patrol_cli_plus/src/commands/test.dart';
import 'package:patrol_cli_plus/src/commands/test_without_building.dart';
import 'package:patrol_cli_plus/src/commands/update.dart';
import 'package:patrol_cli_plus/src/compatibility_checker/compatibility_checker.dart';
import 'package:patrol_cli_plus/src/compatibility_checker/version_compatibility.dart';
import 'package:patrol_cli_plus/src/coverage/coverage_tool.dart';
import 'package:patrol_cli_plus/src/crossplatform/flutter_tool.dart';
import 'package:patrol_cli_plus/src/dart_defines_reader.dart';
import 'package:patrol_cli_plus/src/desktop/desktop_test_backend.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart';
import 'package:patrol_cli_plus/src/macos/macos_test_backend.dart';
import 'package:patrol_cli_plus/src/pubspec_reader.dart';
import 'package:patrol_cli_plus/src/runner/patrol_command.dart'
    show addGlobalFlags;
import 'package:patrol_cli_plus/src/runner/signals.dart';
import 'package:patrol_cli_plus/src/test_bundler.dart';
import 'package:patrol_cli_plus/src/test_finder.dart';
import 'package:patrol_cli_plus/src/web/web_test_backend.dart';
import 'package:platform/platform.dart';
import 'package:process/process.dart';
import 'package:pub_updater/pub_updater.dart';
import 'package:version/version.dart';

Future<int> patrolCommandRunner(List<String> args) async {
  final pubUpdater = PubUpdater();
  final logger = Logger();
  const fs = LocalFileSystem();
  const platform = LocalPlatform();
  final processManager = LoggingLocalProcessManager(logger: logger);
  final isCI = ci.isCI;
  final analyticsEnv = p.Platform.environment[_patrolAnalyticsEnvName];
  final analyticsEnabled = bool.tryParse(analyticsEnv ?? '');

  final termination = Termination();

  final runner = PatrolCommandRunner(
    termination: termination,
    pubUpdater: pubUpdater,
    platform: platform,
    fs: fs,
    logger: logger,
    analytics: Analytics(
      // This fork ships no analytics destination: upstream reports to
      // LeanCode's Google Analytics property, which is not ours to use.
      measurementId: '',
      apiSecret: '',
      fs: fs,
      platform: platform,
      isCI: isCI,
      envAnalyticsEnabled: analyticsEnabled,
      logger: logger,
    ),
    processManager: processManager,
    isCI: isCI,
  );

  disposeOnSignals(
    dispose: () => runner.dispose().onError((err, st) {
      logger
        ..err('error while disposing')
        ..err('$err')
        ..err('$st');
    }),
    log: logger.detail,
    exit: io.exit,
    termination: termination,
  );

  final exitCode = await runner.run(args) ?? 0;

  if (!runner._disposeScope.disposed) {
    await runner.dispose();
  }

  return termination.exitCodeFor(exitCode);
}

const _patrolAnalyticsEnvName = 'PATROL_ANALYTICS_ENABLED';

class PatrolCommandRunner extends CompletionCommandRunner<int> {
  PatrolCommandRunner({
    required PubUpdater pubUpdater,
    required Platform platform,
    required FileSystem fs,
    required ProcessManager processManager,
    required Analytics analytics,
    required Logger logger,
    required bool isCI,
    Termination? termination,
  }) : _platform = platform,
       _pubUpdater = pubUpdater,
       _fs = fs,
       _analytics = analytics,
       _processManager = processManager,
       _disposeScope = DisposeScope(),
       _logger = logger,
       _isCI = isCI,
       super(
         'patrol_plus',
         'Tool for running Flutter-native UI tests with superpowers',
       ) {
    final adb = Adb();

    final rootDirectory = findRootDirectory(_fs) ?? _fs.currentDirectory;

    final testBundler = TestBundler(
      projectRoot: rootDirectory,
      logger: _logger,
    );

    final androidTestBackend = AndroidTestBackend(
      adb: adb,
      processManager: _processManager,
      platform: _platform,
      rootDirectory: rootDirectory,
      parentDisposeScope: _disposeScope,
      logger: _logger,
    );

    final iosTestBackend = IOSTestBackend(
      processManager: _processManager,
      platform: _platform,
      fs: _fs,
      rootDirectory: rootDirectory,
      parentDisposeScope: _disposeScope,
      logger: _logger,
    );

    final macosTestBackend = MacOSTestBackend(
      processManager: _processManager,
      platform: _platform,
      fs: _fs,
      rootDirectory: rootDirectory,
      parentDisposeScope: _disposeScope,
      logger: _logger,
    );

    final webTestBackend = WebTestBackend(
      processManager: _processManager,
      parentDisposeScope: _disposeScope,
      logger: _logger,
    );

    final desktopTestBackend = DesktopTestBackend(
      processManager: _processManager,
      parentDisposeScope: _disposeScope,
      logger: _logger,
    );

    final testFinderFactory = TestFinderFactory(rootDirectory: rootDirectory);

    final deviceFinder = DeviceFinder(
      processManager: _processManager,
      parentDisposeScope: _disposeScope,
      logger: _logger,
    );

    addCommand(
      BuildCommand(
        testFinderFactory: testFinderFactory,
        testBundler: testBundler,
        dartDefinesReader: DartDefinesReader(projectRoot: rootDirectory),
        pubspecReader: PubspecReader(projectRoot: rootDirectory),
        androidTestBackend: androidTestBackend,
        iosTestBackend: iosTestBackend,
        macosTestBackend: macosTestBackend,
        compatibilityChecker: CompatibilityChecker(
          projectRoot: rootDirectory,
          processManager: _processManager,
          logger: _logger,
        ),
        analytics: _analytics,
        logger: _logger,
      ),
    );

    addCommand(
      DevelopCommand(
        deviceFinder: deviceFinder,
        testFinderFactory: testFinderFactory,
        testBundler: testBundler,
        dartDefinesReader: DartDefinesReader(projectRoot: rootDirectory),
        compatibilityChecker: CompatibilityChecker(
          projectRoot: rootDirectory,
          processManager: _processManager,
          logger: _logger,
        ),
        pubspecReader: PubspecReader(projectRoot: rootDirectory),
        flutterTool: FlutterTool(
          stdin: stdin,
          processManager: _processManager,
          platform: _platform,
          parentDisposeScope: _disposeScope,
          logger: _logger,
          // The app ending on request must not report a terminated run as
          // passed.
          onExit: () async => io.exit(termination?.exitCodeFor(0) ?? 0),
        ),
        androidTestBackend: androidTestBackend,
        iosTestBackend: iosTestBackend,
        macosTestBackend: macosTestBackend,
        webTestBackend: webTestBackend,
        analytics: _analytics,
        logger: _logger,
        stdin: stdin,
      ),
    );

    addCommand(
      TestCommand(
        deviceFinder: deviceFinder,
        testBundler: testBundler,
        testFinderFactory: testFinderFactory,
        dartDefinesReader: DartDefinesReader(projectRoot: rootDirectory),
        compatibilityChecker: CompatibilityChecker(
          projectRoot: rootDirectory,
          processManager: _processManager,
          logger: _logger,
        ),
        pubspecReader: PubspecReader(projectRoot: rootDirectory),
        androidTestBackend: androidTestBackend,
        iosTestBackend: iosTestBackend,
        macOSTestBackend: macosTestBackend,
        webTestBackend: webTestBackend,
        desktopTestBackend: desktopTestBackend,
        coverageTool: CoverageTool(
          fs: _fs,
          rootDirectory: rootDirectory,
          processManager: _processManager,
          platform: platform,
          adb: adb,
          logger: _logger,
          parentDisposeScope: _disposeScope,
        ),
        analytics: _analytics,
        logger: _logger,
      ),
    );

    addCommand(
      TestWithoutBuildingCommand(
        deviceFinder: deviceFinder,
        testBundler: testBundler,
        pubspecReader: PubspecReader(projectRoot: rootDirectory),
        androidTestBackend: androidTestBackend,
        iosTestBackend: iosTestBackend,
        analytics: _analytics,
        logger: _logger,
      ),
    );

    addCommand(DevicesCommand(deviceFinder: deviceFinder, logger: _logger));

    addCommand(CoverageCommand(logger: _logger, fs: _fs));

    addCommand(DoctorCommand(logger: _logger, platform: _platform));

    addCommand(
      UpdateCommand(
        pubUpdater: _pubUpdater,
        analytics: _analytics,
        logger: _logger,
      ),
    );

    addGlobalFlags(argParser);
    argParser.addFlag(
      'version',
      abbr: 'V',
      help: 'Print version of this program.',
      negatable: false,
    );
  }

  final PubUpdater _pubUpdater;
  final Platform _platform;
  final FileSystem _fs;
  final ProcessManager _processManager;
  final Analytics _analytics;

  final DisposeScope _disposeScope;
  final Logger _logger;
  final bool _isCI;

  Future<void> dispose() async {
    try {
      await _disposeScope.dispose();
    } catch (err, st) {
      _logger
        ..err('error while disposing')
        ..err('$err')
        ..err('$st');
    }
  }

  @override
  bool get enableAutoInstall {
    return !_platform.environment.containsKey('PATROL_NO_COMPLETION');
  }

  @override
  String? get usageFooter => '''
Read more at https://github.com/Bdaya-Dev/patrol
Report bugs, request features at https://github.com/Bdaya-Dev/patrol/issues
Ask questions, get support at Discord server: https://discord.gg/ukBK5t4EZg

To deactivate Patrol CLI, run:
  dart pub global deactivate patrol_cli

To install a specific version of Patrol CLI, run:
  dart pub global activate patrol_cli_plus <version>
  Example: dart pub global activate patrol_cli_plus 3.5.0''';

  @override
  Future<int?> run(Iterable<String> args) async {
    var verbose = false;

    var exitCode = 1;
    try {
      _handleFirstRun();

      final topLevelResults = parse(_normalizeArgs(args));
      verbose = topLevelResults['verbose'] == true;

      if (verbose) {
        _logger
          ..level = Level.verbose
          ..info('Verbose mode enabled. More logs will be printed.');

        // The two flags are independent, and nothing else tells them apart.
        if (topLevelResults.command case final command?
            when command.options.contains('show-flutter-logs') &&
                !command.flag('show-flutter-logs')) {
          _logger.info(
            "On Android, iOS and web, --verbose doesn't show the app's own "
            'output. Add --show-flutter-logs to see it.',
          );
        }
      }
      exitCode = await runCommand(topLevelResults) ?? 0;
    } on ToolExit catch (err, st) {
      if (verbose) {
        _logger
          ..err('$err')
          ..err('$st');
      } else {
        _logger.err('$err');
      }
    } on ToolInterrupted catch (err, st) {
      if (verbose) {
        _logger
          ..err('$err')
          ..err('$st');
      } else {
        _logger.err(err.message);
      }
    } on FormatException catch (err, st) {
      _logger
        ..err(err.message)
        ..err('source: ${err.source}')
        ..err('$st')
        ..info('')
        ..info(usage);
    } on UsageException catch (err) {
      _logger
        ..err(err.message)
        ..info('')
        ..info(err.usage);
    } on FileSystemException catch (err, st) {
      _logger
        ..err('${err.message}: ${err.path}')
        ..err('$err')
        ..err('$st');
    } catch (err, st) {
      _logger
        // A ProcessException prints the whole command line.
        ..err(redactText('$err'))
        ..err('$st');
    }

    return exitCode;
  }

  /// Rewrites the deprecated `--web-headless=<value>` and
  /// `--web-headless <value>` forms to the `--web-headless`/`--no-web-headless`
  /// flag syntax, warning about the deprecation.
  List<String> _normalizeArgs(Iterable<String> args) {
    final list = args.toList();
    final result = <String>[];

    for (var i = 0; i < list.length; i++) {
      final arg = list[i];

      // Everything after `--` is positional, not options.
      if (arg == '--') {
        result.addAll(list.sublist(i));
        break;
      }

      bool? headless;
      if (arg == '--web-headless' && i + 1 < list.length) {
        headless = bool.tryParse(list[i + 1]);
        if (headless != null) {
          i++;
        }
      } else if (arg.startsWith('--web-headless=')) {
        headless = bool.tryParse(arg.substring('--web-headless='.length));
      }

      if (headless == null) {
        result.add(arg);
        continue;
      }

      _logger.warn(
        'Passing a value to --web-headless is deprecated. '
        'Use --web-headless or --no-web-headless instead.',
      );
      result.add(headless ? '--web-headless' : '--no-web-headless');
    }

    return result;
  }

  @override
  Future<int?> runCommand(ArgResults topLevelResults) async {
    final commandName = topLevelResults.command?.name;

    if (_wantsUpdateCheck(commandName)) {
      final latestVersion = await _pubUpdater.getLatestVersion(
        'patrol_cli_plus',
      );
      const currentVersion = constants.version;

      await _checkForUpdates(
        currentVersion: currentVersion,
        latestVersion: latestVersion,
      );
    }

    final int? exitCode;
    if (topLevelResults['version'] == true) {
      _logger.info('patrol_cli v${constants.version}');
      exitCode = 0;
    } else {
      exitCode = await super.runCommand(topLevelResults);
    }

    return exitCode;
  }

  @override
  void printUsage() => _logger.info(usage);

  void _handleFirstRun() {
    if (_analytics.firstRun && !_isCI) {
      _handleAnalytics();
      _runDoctor();
    }
  }

  void _handleAnalytics() {
    // This fork ships no analytics destination (see [Analytics]), so there
    // is nothing to opt into: just record the first run so the doctor does
    // not repeat on every invocation.
    _analytics.enabled = false;
  }

  void _runDoctor() {
    DoctorCommand(logger: _logger, platform: _platform).run();
  }

  /// For testing purposes only
  @visibleForTesting
  bool testWantsUpdateCheck(String? commandName) =>
      _wantsUpdateCheck(commandName);

  /// For testing purposes only
  @visibleForTesting
  List<String> testNormalizeArgs(Iterable<String> args) => _normalizeArgs(args);

  /// For testing purposes only
  @visibleForTesting
  Future<void> testCheckForUpdates({
    required String currentVersion,
    required String latestVersion,
  }) => _checkForUpdates(
    currentVersion: currentVersion,
    latestVersion: latestVersion,
  );

  bool _wantsUpdateCheck(String? commandName) {
    if (_isCI) {
      // We don't want to check for updates on CI because of #1282
      return false;
    }

    if (commandName == 'update' ||
        commandName == 'doctor' ||
        commandName == HandleCompletionRequestCommand.commandName) {
      return false;
    }

    return true;
  }

  Future<void> _checkForUpdates({
    required String currentVersion,
    required String latestVersion,
  }) async {
    Version currentVersionParsed;
    Version latestVersionParsed;
    Version? patrolVer;
    String? patrolVersion;

    try {
      currentVersionParsed = Version.parse(currentVersion);
      latestVersionParsed = Version.parse(latestVersion);
      patrolVersion = _getPatrolVersion();

      // Parse patrol version if available
      patrolVer = patrolVersion != null ? Version.parse(patrolVersion) : null;
    } on FormatException catch (e) {
      _logger.detail('Failed to parse version string during update check: $e');
      return;
    }

    // Check for incompatibility first
    if (patrolVer != null) {
      final isCompatible = areVersionsCompatible(
        currentVersionParsed,
        patrolVer,
      );

      if (!isCompatible) {
        final maxCliVersion = getMaxCompatibleCliVersion(patrolVer);
        final versionInfo =
            'patrol_cli ${lightCyan.wrap(currentVersion)} is not compatible with patrol ${lightCyan.wrap(patrolVersion)}.';

        final command = maxCliVersion != null
            ? 'dart pub global activate patrol_cli_plus $maxCliVersion'
            : null;

        final actionMessage = maxCliVersion != null
            ? 'To resolve this issue, ${currentVersionParsed < maxCliVersion ? "upgrade" : "downgrade"} patrol_cli_plus to a compatible version:'
            : 'Please upgrade both "patrol_cli_plus" and "patrol_plus" dependencies to the latest versions.';

        _showVersionMessage(
          title: lightYellow.wrap('Version incompatibility detected!') ?? '',
          versionInfo: versionInfo,
          actionMessage: actionMessage,
          command: command,
        );
        return;
      }
    }

    // No update available
    if (latestVersionParsed <= currentVersionParsed) {
      return;
    }

    // Determine if we should show update notification and which message
    if (patrolVer != null) {
      final maxCliVersion = getMaxCompatibleCliVersion(patrolVer);

      // Already at max compatible version for this patrol version
      if (maxCliVersion != null && currentVersionParsed >= maxCliVersion) {
        return;
      }

      // Show constrained update message if latest is incompatible
      if (maxCliVersion != null && latestVersionParsed > maxCliVersion) {
        _showVersionMessage(
          title: lightYellow.wrap('Update available!') ?? '',
          versionInfo:
              '${lightCyan.wrap(currentVersion)} \u2192 ${lightCyan.wrap(maxCliVersion.toString())}',
          actionMessage: 'To update to the latest compatible version, run:',
          command: 'dart pub global activate patrol_cli_plus $maxCliVersion',
          additionalWarning:
              "⚠️  Newest patrol_cli $latestVersion is not compatible with your project's patrol version.\nConsider upgrading your patrol package for the latest features.",
        );
        return;
      }
    }

    // Show simple update message
    _showVersionMessage(
      title: lightYellow.wrap('Update available!') ?? '',
      versionInfo:
          '${lightCyan.wrap(currentVersion)} \u2192 ${lightCyan.wrap(latestVersion)}',
      actionMessage: 'Run ${lightCyan.wrap('patrol update')} to update.',
    );
  }

  String? _getPatrolVersion() {
    final rootDir = findRootDirectory(_fs);
    if (rootDir != null) {
      final pubspecReader = PubspecReader(projectRoot: rootDir);
      return pubspecReader.getPatrolVersion();
    }
    return null;
  }

  void _showVersionMessage({
    required String title,
    required String versionInfo,
    String? actionMessage,
    String? command,
    String? additionalWarning,
  }) {
    final buffer = StringBuffer()
      ..writeln('$title $versionInfo')
      ..writeln();

    if (command != null) {
      if (actionMessage != null) {
        buffer.writeln(actionMessage);
      }
      buffer
        ..writeln(lightCyan.wrap(command))
        ..writeln();
    }

    if (additionalWarning != null) {
      buffer
        ..writeln(additionalWarning)
        ..writeln();
    }

    buffer.writeln(
      'Check the compatibility table at: ${lightCyan.wrap('https://github.com/Bdaya-Dev/patrol/blob/master/docs/documentation/compatibility-table.mdx')}',
    );

    _logger
      ..info('')
      ..info(buffer.toString())
      ..info('');
  }
}

// from: https://github.com/flutter/flutter/blob/285b9b11ec0d888078317445e56d6c1da397f5cd/packages/flutter_tools/lib/src/base/os.dart#L613
Directory? findRootDirectory(FileSystem fileSystem) {
  const kProjectRootSentinel = 'pubspec.yaml';
  final directory = fileSystem.currentDirectory.path;
  var currentDirectory = fileSystem.directory(directory).absolute;
  while (true) {
    if (currentDirectory.childFile(kProjectRootSentinel).existsSync()) {
      return currentDirectory;
    }
    if (!currentDirectory.existsSync() ||
        currentDirectory.parent.path == currentDirectory.path) {
      return null;
    }
    currentDirectory = currentDirectory.parent;
  }
}
