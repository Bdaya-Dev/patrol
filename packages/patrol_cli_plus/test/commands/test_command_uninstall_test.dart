// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import 'package:adb_plus/adb.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/commands/test.dart';
import 'package:patrol_cli_plus/src/coverage/coverage_tool.dart';
import 'package:patrol_cli_plus/src/crossplatform/app_options.dart';
import 'package:patrol_cli_plus/src/crossplatform/video_recording_config.dart';
import 'package:patrol_cli_plus/src/desktop/desktop_test_backend.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart' show BuildMode;
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';
import 'package:test/test.dart';

import '../src/mocks.dart';

class _MockDesktopTestBackend extends Mock implements DesktopTestBackend {}

class _MockCoverageTool extends Mock implements CoverageTool {}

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

const _device = Device(
  name: 'sdk gphone64 x86 64',
  id: 'emulator-5554',
  targetPlatform: TargetPlatform.android,
  real: false,
);

void main() {
  group('TestCommand.execute', () {
    late MockAndroidTestBackend androidTestBackend;
    late MockLogger logger;
    late TestCommand command;

    setUpAll(() {
      registerFallbackValue(_android);
      registerFallbackValue(_device);
    });

    setUp(() {
      androidTestBackend = MockAndroidTestBackend();
      logger = MockLogger();
      command = TestCommand(
        deviceFinder: MockDeviceFinder(),
        testFinderFactory: MockTestFinderFactory(),
        testBundler: MockTestBundler(),
        dartDefinesReader: MockDartDefinesReader(),
        compatibilityChecker: MockCompatibilityChecker(),
        pubspecReader: MockPubspecReader(),
        androidTestBackend: androidTestBackend,
        iosTestBackend: MockIOSTestBackend(),
        macOSTestBackend: MockMacOSTestBackend(),
        webTestBackend: MockWebTestBackend(),
        desktopTestBackend: _MockDesktopTestBackend(),
        coverageTool: _MockCoverageTool(),
        analytics: MockAnalytics(),
        logger: logger,
      );

      when(
        () => androidTestBackend.execute(
          any(),
          any(),
          flavor: any(named: 'flavor'),
          interruptible: any(named: 'interruptible'),
          showFlutterLogs: any(named: 'showFlutterLogs'),
          hideTestSteps: any(named: 'hideTestSteps'),
          clearTestSteps: any(named: 'clearTestSteps'),
          videoConfig: any(named: 'videoConfig'),
          pullScreenshots: any(named: 'pullScreenshots'),
          screenshotsOutputDir: any(named: 'screenshotsOutputDir'),
        ),
      ).thenAnswer((_) async {});
      when(() => androidTestBackend.uninstall(any(), any())).thenThrow(
        const AdbTimeout(
          message:
              'The package service on emulator-5554 was not ready after 120 s',
        ),
      );
    });

    Future<bool> execute() => command.execute(
      _flutter,
      _android,
      IOSAppOptions(
        flutter: _flutter,
        scheme: 'Runner',
        configuration: 'Debug',
        simulator: true,
        osVersion: 'latest',
        appServerPort: 8080,
        testServerPort: 8081,
      ),
      MacOSAppOptions(
        flutter: _flutter,
        scheme: 'Runner',
        configuration: 'Debug',
        appServerPort: 8080,
        testServerPort: 8081,
      ),
      const DesktopAppOptions(
        flutter: _flutter,
        platform: TargetPlatform.linux,
        appServerPort: 8080,
      ),
      const WebAppOptions(flutter: _flutter),
      uninstall: true,
      device: _device,
      coverageEnabled: false,
      showFlutterLogs: false,
      hideTestSteps: false,
      clearTestSteps: true,
      screenshotsOutputDir: 'patrol_test/screenshots',
      videoConfig: const VideoRecordingConfig(
        enabled: false,
        outputDirectory: 'patrol_test/videos',
      ),
      webIsolation: 'context',
    );

    test('a green Android run stays green when the uninstall fails', () async {
      expect(await execute(), isTrue);

      verify(
        () => androidTestBackend.uninstall('com.example.app', _device),
      ).called(1);
      verify(
        () => logger.warn(
          any(that: contains('Could not uninstall the app after the tests')),
        ),
      ).called(1);
    });

    // This failure used to be swallowed without a word.
    test('a failing uninstall before the tests is a warning', () async {
      await command.preExecute(
        _android,
        IOSAppOptions(
          flutter: _flutter,
          scheme: 'Runner',
          configuration: 'Debug',
          simulator: true,
          osVersion: 'latest',
          appServerPort: 8080,
          testServerPort: 8081,
        ),
        MacOSAppOptions(
          flutter: _flutter,
          scheme: 'Runner',
          configuration: 'Debug',
          appServerPort: 8080,
          testServerPort: 8081,
        ),
        _device,
        true,
      );

      verify(
        () => logger.warn(
          any(that: contains('Could not uninstall the app before the tests')),
        ),
      ).called(1);
    });

    test('a device with nothing to uninstall stays quiet', () async {
      await command.preExecute(
        _android,
        IOSAppOptions(
          flutter: _flutter,
          scheme: 'Runner',
          configuration: 'Debug',
          simulator: true,
          osVersion: 'latest',
          appServerPort: 8080,
          testServerPort: 8081,
        ),
        MacOSAppOptions(
          flutter: _flutter,
          scheme: 'Runner',
          configuration: 'Debug',
          appServerPort: 8080,
          testServerPort: 8081,
        ),
        const Device(
          name: 'macOS',
          id: 'macos',
          targetPlatform: TargetPlatform.macOS,
          real: true,
        ),
        true,
      );

      verifyNever(() => logger.warn(any()));
    });
  });
}
