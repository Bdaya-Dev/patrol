import 'package:args/command_runner.dart';
import 'package:file/memory.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/base/exceptions.dart';
import 'package:patrol_cli_plus/src/commands/test_without_building.dart';
import 'package:patrol_cli_plus/src/crossplatform/app_options.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart';
import 'package:patrol_cli_plus/src/pubspec_reader.dart';
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';
import 'package:test/test.dart';

import '../src/mocks.dart';

const _device = Device(
  name: 'iPhone',
  id: 'udid',
  targetPlatform: TargetPlatform.iOS,
  real: true,
);

void main() {
  setUpAll(() {
    registerFallbackValue(const FlutterCommand('flutter'));
    registerFallbackValue(_device);
    registerFallbackValue(
      IOSAppOptions(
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
        scheme: 'Runner',
        configuration: 'Debug',
        simulator: false,
        osVersion: 'latest',
        appServerPort: 8082,
        testServerPort: 8081,
      ),
    );
  });

  group('TestWithoutBuildingCommand on iOS', () {
    Future<int?> runWith(Exception error) {
      final deviceFinder = MockDeviceFinder();
      final testBundler = MockTestBundler();
      final pubspecReader = MockPubspecReader();
      final backend = MockIOSTestBackend();
      when(
        () => deviceFinder.find(
          any(),
          flutterCommand: any(named: 'flutterCommand'),
        ),
      ).thenAnswer((_) async => [_device]);
      when(
        () => testBundler.getBundledTestFile(any()),
      ).thenReturn(MemoryFileSystem.test().file('test_bundle.dart'));
      when(
        pubspecReader.read,
      ).thenReturn(PatrolPubspecConfig.empty(flutterPackageName: 'app'));
      when(
        () => backend.execute(
          any(),
          any(),
          showFlutterLogs: any(named: 'showFlutterLogs'),
          hideTestSteps: any(named: 'hideTestSteps'),
          clearTestSteps: any(named: 'clearTestSteps'),
          onlyTests: any(named: 'onlyTests'),
        ),
      ).thenAnswer((_) => Future<void>.error(error));

      final runner = CommandRunner<int>('patrol', 'test')
        ..argParser.addOption('flutter-command', defaultsTo: 'flutter')
        ..addCommand(
          TestWithoutBuildingCommand(
            deviceFinder: deviceFinder,
            testBundler: testBundler,
            pubspecReader: pubspecReader,
            androidTestBackend: MockAndroidTestBackend(),
            iosTestBackend: backend,
            analytics: MockAnalytics(),
            logger: MockLogger(),
          ),
        );
      return runner.run(['test-without-building', '--device', 'iPhone']);
    }

    test('exits 79 when no test ran, like package:test', () async {
      expect(await runWith(const ToolExit('ran no test', exitCode: 79)), 79);
    });

    test('exits 1 for any other failure', () async {
      expect(await runWith(const ToolExit('xcodebuild failed')), 1);
    });
  });
}
