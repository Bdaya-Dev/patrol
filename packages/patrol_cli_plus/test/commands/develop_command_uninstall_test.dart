// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import 'package:adb_plus/adb.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/commands/develop.dart';
import 'package:patrol_cli_plus/src/crossplatform/app_options.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart' show BuildMode;
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';
import 'package:test/test.dart';

import '../src/mocks.dart';

const _flutter = FlutterAppOptions(
  command: FlutterCommand('flutter'),
  target: 'patrol_test/test_bundle.dart',
  flavor: null,
  buildMode: BuildMode.debug,
  dartDefines: <String, String>{},
  dartDefineFromFilePaths: <String>[],
  buildName: null,
  buildNumber: null,
);

const _android = AndroidAppOptions(
  flutter: _flutter,
  packageName: 'com.example.app',
  appServerPort: 8080,
  testServerPort: 8081,
  uninstall: true,
);

final _ios = IOSAppOptions(
  flutter: _flutter,
  scheme: 'Runner',
  configuration: 'Debug',
  simulator: true,
  osVersion: 'latest',
  appServerPort: 8080,
  testServerPort: 8081,
);

const _device = Device(
  name: 'sdk gphone64 x86 64',
  id: 'emulator-5554',
  targetPlatform: TargetPlatform.android,
  real: false,
);

const _timeout = AdbTimeout(
  message: 'The package service on emulator-5554 was not ready after 120 s',
);

void main() {
  group('DevelopCommand', () {
    late MockAndroidTestBackend androidTestBackend;
    late MockFlutterTool flutterTool;
    late MockLogger logger;
    late DevelopCommand command;

    setUpAll(() {
      registerFallbackValue(_android);
      registerFallbackValue(_device);
      registerFallbackValue(const FlutterCommand('flutter'));
    });

    setUp(() {
      androidTestBackend = MockAndroidTestBackend();
      flutterTool = MockFlutterTool();
      logger = MockLogger();
      command = DevelopCommand(
        deviceFinder: MockDeviceFinder(),
        testFinderFactory: MockTestFinderFactory(),
        testBundler: MockTestBundler(),
        dartDefinesReader: MockDartDefinesReader(),
        compatibilityChecker: MockCompatibilityChecker(),
        pubspecReader: MockPubspecReader(),
        androidTestBackend: androidTestBackend,
        iosTestBackend: MockIOSTestBackend(),
        macosTestBackend: MockMacOSTestBackend(),
        webTestBackend: MockWebTestBackend(),
        flutterTool: flutterTool,
        analytics: MockAnalytics(),
        logger: logger,
        stdin: const Stream.empty(),
      );

      when(
        () => androidTestBackend.uninstall(any(), any()),
      ).thenThrow(_timeout);
      when(
        () => flutterTool.attachForHotRestart(
          flutterCommand: any(named: 'flutterCommand'),
          deviceId: any(named: 'deviceId'),
          target: any(named: 'target'),
          appId: any(named: 'appId'),
          dartDefines: any(named: 'dartDefines'),
          openDevtools: any(named: 'openDevtools'),
          attachUsingUrl: any(named: 'attachUsingUrl'),
          onQuit: any(named: 'onQuit'),
        ),
      ).thenAnswer((_) async {});
    });

    // The uninstall after the session runs in a `finally`. An error thrown
    // there used to replace the session's own error, so the real failure was
    // lost.
    test('a session error survives a failing uninstall', () async {
      when(
        () => androidTestBackend.execute(
          any(),
          any(),
          interruptible: any(named: 'interruptible'),
          showFlutterLogs: any(named: 'showFlutterLogs'),
          hideTestSteps: any(named: 'hideTestSteps'),
          flavor: any(named: 'flavor'),
          clearTestSteps: any(named: 'clearTestSteps'),
        ),
      ).thenAnswer(
        (_) => Future<void>.delayed(
          Duration.zero,
          () => throw StateError('the session failed'),
        ),
      );

      await expectLater(
        command.execute(
          _flutter,
          _android,
          _ios,
          MacOSAppOptions(
            flutter: _flutter,
            scheme: 'Runner',
            configuration: 'Debug',
            appServerPort: 8080,
            testServerPort: 8081,
          ),
          const WebAppOptions(flutter: _flutter),
          uninstall: true,
          device: _device,
          openDevtools: false,
          onQuitCleanup: () async {},
          showFlutterLogs: false,
          hideTestSteps: false,
          clearTestSteps: true,
        ),
        throwsA(isA<StateError>()),
      );

      verify(
        () => androidTestBackend.uninstall('com.example.app', _device),
      ).called(1);
      verify(
        () => logger.warn(
          any(that: contains('Could not uninstall the app after the tests')),
        ),
      ).called(1);
    });

    test('a failing uninstall before the session is a warning', () async {
      await command.preExecute(_android, _ios, _device, true);

      verify(
        () => logger.warn(
          any(that: contains('Could not uninstall the app before the tests')),
        ),
      ).called(1);
    });
  });
}
