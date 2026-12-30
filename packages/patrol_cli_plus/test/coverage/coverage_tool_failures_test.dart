import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;

import 'package:adb_plus/adb.dart';
import 'package:dispose_scope/dispose_scope.dart';
import 'package:file/local.dart';
import 'package:file/memory.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/base/logger.dart';
import 'package:patrol_cli_plus/src/coverage/coverage_tool.dart';
import 'package:patrol_cli_plus/src/coverage/vm_connection_details.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';
import 'package:patrol_cli_plus/src/test_results_json.dart';
import 'package:platform/platform.dart';
import 'package:process/process.dart';
import 'package:test/test.dart';

class _Logger extends Mock implements Logger {
  @override
  Level get level => Level.info;
}

class _Adb extends Mock implements Adb {}

class _Processes extends Mock implements ProcessManager {}

/// The VM service of an app that waits for its coverage to be read.
/// [sourceReport] is the answer to `getSourceReport`, an error when null.
class _App {
  _App._(this._server, this.sourceReport);

  static Future<_App> start(Map<String, Object?>? sourceReport) async {
    final app = _App._(
      await io.HttpServer.bind(io.InternetAddress.loopbackIPv4, 0),
      sourceReport,
    );
    app._server.listen((request) async {
      final socket = await io.WebSocketTransformer.upgrade(request);
      socket.listen((message) => app._answer(socket, message as String));
    });
    return app;
  }

  final io.HttpServer _server;
  final Map<String, Object?>? sourceReport;
  bool toldToGoOn = false;

  VMConnectionDetails get details =>
      VMConnectionDetails(port: _server.port, auth: 'auth');

  Future<void> close() => _server.close(force: true);

  void _answer(io.WebSocket socket, String message) {
    final request = jsonDecode(message) as Map<String, dynamic>;
    final method = request['method'] as String;
    if (method == 'ext.patrol.markTestCompleted') {
      toldToGoOn = true;
    }
    const isolate = {
      'type': '@Isolate',
      'id': 'i/1',
      'number': '1',
      'name': 'main',
      'isSystemIsolate': false,
    };
    final result = switch (method) {
      'getVM' => {
        'type': 'VM',
        'isolates': [isolate],
      },
      'getIsolate' => {
        ...isolate,
        'type': 'Isolate',
        'extensionRPCs': ['ext.patrol.coverageReady'],
      },
      'ext.patrol.coverageReady' => {
        'mainIsolateId': 'i/1',
        'testName': 'a test',
      },
      'getSourceReport' => sourceReport,
      _ => {'type': 'Success'},
    };
    socket.add(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': request['id'],
        if (result == null)
          'error': {'code': -32000, 'message': 'gone'}
        else
          'result': result,
      }),
    );
  }
}

void main() {
  late io.Directory project;

  setUp(() {
    project = io.Directory.systemTemp.createTempSync('coverage_tool');
    io.File('${project.path}/.dart_tool/package_config.json')
      ..createSync(recursive: true)
      ..writeAsStringSync('{"configVersion": 2, "packages": []}');
  });

  tearDown(() => project.deleteSync(recursive: true));

  /// Runs the tool for one test whose app is at [details]; returns the tests
  /// whose coverage it read.
  Future<List<String>> run(VMConnectionDetails details) {
    // The report goes to memory; the package config is read from disk too.
    final fs = MemoryFileSystem.test(
      style: io.Platform.isWindows
          ? FileSystemStyle.windows
          : FileSystemStyle.posix,
    );
    final root = fs.directory(
      const LocalFileSystem().path.absolute(project.path),
    )..createSync(recursive: true);
    root.childDirectory('.dart_tool').childFile('package_config.json')
      ..createSync(recursive: true)
      ..writeAsStringSync('{"configVersion": 2, "packages": []}');
    final tool = CoverageTool(
      fs: fs,
      rootDirectory: root,
      processManager: _Processes(),
      platform: FakePlatform(environment: {}),
      adb: _Adb(),
      parentDisposeScope: DisposeScope(),
      logger: _Logger(),
    );
    return tool.run(
      device: const Device(
        name: 'linux',
        id: 'linux',
        targetPlatform: TargetPlatform.linux,
        real: true,
      ),
      platform: TargetPlatform.linux,
      logger: _Logger(),
      ignoreGlobs: {},
      packagesRegExps: {},
      flutterCommand: const FlutterCommand('flutter'),
      // The first address is the test discovery's and is skipped.
      vmConnectionStream: Stream.fromIterable([details, details]),
    );
  }

  Future<(List<String>, bool)> collect(Map<String, Object?>? report) async {
    final app = await _App.start(report);
    addTearDown(app.close);
    final collected = await run(app.details);
    return (collected, app.toldToGoOn);
  }

  const empty = {
    'type': 'SourceReport',
    'ranges': <Object>[],
    'scripts': <Object>[],
  };

  /// What is missing after a run of the one test.
  List<String> missing(List<String> collected) => missingCoverage({
    'tests': [
      {'name': 'a test', 'status': 'passed'},
    ],
  }, collected);

  const lost = ['Coverage of 1 of 1 tests is missing.', 'a test'];

  test('a collection that works leaves nothing missing', () async {
    final (collected, toldToGoOn) = await collect(empty);

    expect(missing(collected), isEmpty);
    expect(toldToGoOn, isTrue);
  });

  test('an error from the VM loses the test and the app goes on', () async {
    final (collected, toldToGoOn) = await collect(null);

    expect(missing(collected), lost);
    expect(toldToGoOn, isTrue);
  });

  test('a report that cannot be read loses the test too', () async {
    final (collected, toldToGoOn) = await collect({
      'type': 'SourceReport',
      'ranges': [
        {'scriptIndex': 5, 'startPos': 0, 'endPos': 1, 'compiled': true},
      ],
      'scripts': <Object>[],
    });

    expect(missing(collected), lost);
    expect(toldToGoOn, isTrue);
  });

  test('an app that cannot be reached loses the test', () async {
    final app = await _App.start(empty);
    final details = app.details;
    await app.close();

    expect(missing(await run(details)), lost);
  });
}
