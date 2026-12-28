// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dispose_scope/dispose_scope.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/base/exceptions.dart';
import 'package:patrol_cli_plus/src/crossplatform/app_options.dart';
import 'package:patrol_cli_plus/src/desktop/desktop_test_backend.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart' show BuildMode;
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';
import 'package:test/test.dart';

import '../src/mocks.dart';

const _device = Device(
  name: 'Windows',
  id: 'windows',
  targetPlatform: TargetPlatform.windows,
  real: false,
);

void main() {
  setUpAll(() => registerFallbackValue(ProcessSignal.sigterm));

  test('writes an empty results file when no test is discovered', () async {
    final dir = Directory.systemTemp.createTempSync('patrol_desktop_');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/app.exe').createSync();

    final server = await HttpServer.bind('localhost', 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      await request.drain<void>();
      request.response.write(
        jsonEncode({
          'group': {'name': '', 'type': 'group', 'entries': <Object>[]},
        }),
      );
      await request.response.close();
    });

    final processManager = MockProcessManager();
    when(
      () => processManager.start(
        any(),
        workingDirectory: any(named: 'workingDirectory'),
      ),
    ).thenAnswer((_) async => _app());

    final logger = MockLogger();
    when(() => logger.task(any())).thenReturn(MockTask());
    final backend = DesktopTestBackend(
      processManager: processManager,
      parentDisposeScope: DisposeScope(),
      logger: logger,
    );
    final results = '${dir.path}/results.json';

    await expectLater(
      IOOverrides.runZoned(
        () => backend.execute(
          DesktopAppOptions(
            flutter: const FlutterAppOptions(
              command: FlutterCommand('flutter'),
              target: 'patrol_test/app_test.dart',
              buildMode: BuildMode.debug,
              flavor: null,
              buildName: null,
              buildNumber: null,
              dartDefines: {},
              dartDefineFromFilePaths: [],
            ),
            appServerPort: server.port,
            platform: TargetPlatform.windows,
          ),
          _device,
          resultsJsonPath: results,
        ),
        createDirectory: (path) => Zone.root.run(
          () => Directory(path.startsWith('build/') ? dir.path : path),
        ),
      ),
      throwsA(isA<ToolExit>()),
    );

    expect(
      jsonDecode(File(results).readAsStringSync()),
      allOf(containsPair('total', 0), containsPair('source', 'app-service')),
    );
  });

  test('closes the VM connection stream and fails when the results JSON '
      'cannot be written', () async {
    final dir = Directory.systemTemp.createTempSync('patrol_desktop_');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/app.exe').createSync();

    // Stands in for the app's PatrolAppService.
    final server = await HttpServer.bind('localhost', 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      await request.drain<void>();
      request.response.write(
        jsonEncode(
          request.uri.path == '/listDartTests'
              ? {
                  'group': {'name': 'a test', 'type': 'test'},
                }
              : {'result': 'success'},
        ),
      );
      await request.response.close();
    });

    final processManager = MockProcessManager();
    when(
      () => processManager.start(
        any(),
        workingDirectory: any(named: 'workingDirectory'),
      ),
    ).thenAnswer((_) async => _app());

    final logger = MockLogger();
    when(() => logger.task(any())).thenReturn(MockTask());
    final backend = DesktopTestBackend(
      processManager: processManager,
      parentDisposeScope: DisposeScope(),
      logger: logger,
    );
    // As coverage collection does.
    final streamEnded = backend.vmConnectionStream.drain<void>();

    // The backend looks for the built app relative to the working directory.
    final execution = IOOverrides.runZoned(
      () => backend.execute(
        DesktopAppOptions(
          flutter: const FlutterAppOptions(
            command: FlutterCommand('flutter'),
            target: 'patrol_test/app_test.dart',
            buildMode: BuildMode.debug,
            flavor: null,
            buildName: null,
            buildNumber: null,
            dartDefines: {},
            dartDefineFromFilePaths: [],
          ),
          appServerPort: server.port,
          platform: TargetPlatform.windows,
        ),
        _device,
        // A directory where the file should go.
        resultsJsonPath: dir.path,
      ),
      createDirectory: (path) => Zone.root.run(
        () => Directory(path.startsWith('build/') ? dir.path : path),
      ),
    );

    await expectLater(
      execution,
      throwsA(
        isA<ToolExit>().having(
          (e) => e.message,
          'message',
          contains('--results-json'),
        ),
      ),
    );
    await expectLater(
      streamEnded.timeout(const Duration(seconds: 10)),
      completes,
    );
  });
}

MockProcess _app() {
  final process = MockProcess();
  final exitCode = Completer<int>();
  when(() => process.stdout).thenAnswer((_) => const Stream.empty());
  when(() => process.stderr).thenAnswer((_) => const Stream.empty());
  when(() => process.exitCode).thenAnswer((_) => exitCode.future);
  when(() => process.kill(any())).thenAnswer((_) {
    if (!exitCode.isCompleted) {
      exitCode.complete(0);
    }
    return true;
  });
  return process;
}
