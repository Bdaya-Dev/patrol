import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dispose_scope/dispose_scope.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/base/exceptions.dart';
import 'package:patrol_cli_plus/src/crossplatform/app_options.dart';
import 'package:patrol_cli_plus/src/desktop/desktop_test_backend.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart';
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';
import 'package:test/test.dart';

import '../src/mocks.dart';

void main() {
  setUpAll(() => registerFallbackValue(ProcessSignal.sigterm));

  test('fails with exit code 79 when the app lists no test', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) {
      request.response
        ..write(
          jsonEncode({
            'group': {'name': '', 'type': 'group', 'entries': <Object>[]},
          }),
        )
        ..close();
    });

    final project = Directory.systemTemp.createTempSync('patrol_desktop_test_');
    addTearDown(() => project.deleteSync(recursive: true));
    File(
      '${project.path}/build/windows/x64/runner/Debug/app.exe',
    ).createSync(recursive: true);

    final app = MockProcess();
    final appExit = Completer<int>();
    when(() => app.stdout).thenAnswer((_) => const Stream.empty());
    when(() => app.stderr).thenAnswer((_) => const Stream.empty());
    when(() => app.exitCode).thenAnswer((_) => appExit.future);
    when(() => app.kill(any())).thenAnswer((_) {
      if (!appExit.isCompleted) {
        appExit.complete(0);
      }
      return true;
    });
    final processManager = MockProcessManager();
    when(
      () => processManager.start(
        any(),
        workingDirectory: any(named: 'workingDirectory'),
      ),
    ).thenAnswer((_) async => app);
    final logger = MockLogger();
    final task = MockTask();
    when(() => logger.task(any())).thenReturn(task);
    final backend = DesktopTestBackend(
      processManager: processManager,
      parentDisposeScope: DisposeScope(),
      logger: logger,
    );

    final root = Zone.current;
    final execution = IOOverrides.runZoned(
      () => backend.execute(
        DesktopAppOptions(
          flutter: const FlutterAppOptions(
            command: FlutterCommand('flutter'),
            target: 'patrol_test/test_bundle.dart',
            flavor: null,
            buildMode: BuildMode.debug,
            dartDefines: {},
            dartDefineFromFilePaths: [],
            buildName: null,
            buildNumber: null,
          ),
          platform: TargetPlatform.windows,
          appServerPort: server.port,
        ),
        const Device(
          name: 'windows',
          id: 'windows',
          targetPlatform: TargetPlatform.windows,
          real: true,
        ),
      ),
      // The backend looks for the built app relative to the working directory.
      createDirectory: (path) =>
          root.run(() => Directory('${project.path}/$path')),
    );

    await expectLater(
      execution,
      throwsA(
        isA<ToolExit>()
            .having((e) => e.message, 'message', contains('No tests'))
            .having((e) => e.exitCode, 'exitCode', 79),
      ),
    );
  });
}
