// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import 'package:args/command_runner.dart';
import 'package:file/memory.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/commands/test.dart';
import 'package:patrol_cli_plus/src/coverage/coverage_tool.dart';
import 'package:patrol_cli_plus/src/crossplatform/app_options.dart';
import 'package:patrol_cli_plus/src/desktop/desktop_test_backend.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart' show BuildMode;
import 'package:patrol_cli_plus/src/pubspec_reader.dart';
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';
import 'package:test/test.dart';

import '../src/mocks.dart';

class _MockDesktopTestBackend extends Mock implements DesktopTestBackend {}

class _MockCoverageTool extends Mock implements CoverageTool {}

void main() {
  test('passes --web-error-expect to the web run', () async {
    final logger = MockLogger();
    final pubspecReader = MockPubspecReader();
    final testFinderFactory = MockTestFinderFactory();
    final testBundler = MockTestBundler();
    final dartDefinesReader = MockDartDefinesReader();
    final webTestBackend = MockWebTestBackend();
    registerFallbackValue(<String>[]);
    registerFallbackValue(
      const WebAppOptions(
        flutter: FlutterAppOptions(
          command: FlutterCommand('flutter'),
          target: 'test_bundle.dart',
          flavor: null,
          buildMode: BuildMode.debug,
          dartDefines: {},
          dartDefineFromFilePaths: [],
          buildName: null,
          buildNumber: null,
        ),
      ),
    );
    registerFallbackValue(Device.bundledForTest('chrome')!);

    when(
      pubspecReader.read,
    ).thenReturn(PatrolPubspecConfig.empty(flutterPackageName: 'test_app'));
    when(() => testFinderFactory.create(any())).thenReturn(MockTestFinder());
    when(
      () => testBundler.getBundledTestFile(any(), web: any(named: 'web')),
    ).thenReturn(MemoryFileSystem().file('test_bundle.dart'));
    when(
      () => dartDefinesReader.fromCli(args: any(named: 'args')),
    ).thenReturn({});
    when(
      () => dartDefinesReader.extractDartDefineConfigJsonMap(any()),
    ).thenReturn({});

    final command = TestCommand(
      deviceFinder: MockDeviceFinder(),
      testFinderFactory: testFinderFactory,
      testBundler: testBundler,
      dartDefinesReader: dartDefinesReader,
      compatibilityChecker: MockCompatibilityChecker(),
      pubspecReader: pubspecReader,
      androidTestBackend: MockAndroidTestBackend(),
      iosTestBackend: MockIOSTestBackend(),
      macOSTestBackend: MockMacOSTestBackend(),
      webTestBackend: webTestBackend,
      desktopTestBackend: _MockDesktopTestBackend(),
      coverageTool: _MockCoverageTool(),
      analytics: MockAnalytics(),
      logger: logger,
    );

    const expected = '[{"test":"(1)","endpoint":"x","status":404}]';
    final runner = CommandRunner<int>('patrol', 'test runner')
      ..argParser.addOption('flutter-command', defaultsTo: 'flutter')
      ..addCommand(command);
    // The backend is a mock, so the run itself fails once it is reached.
    try {
      await runner.run([
        'test',
        '--device',
        'chrome',
        '--web-base-url',
        'https://app.example',
        '--web-error-expect',
        expected,
        '--no-check-compatibility',
      ]);
    } catch (_) {}

    final options =
        verify(
              () => webTestBackend.execute(
                captureAny(),
                any(),
                showFlutterLogs: any(named: 'showFlutterLogs'),
                hideTestSteps: any(named: 'hideTestSteps'),
                clearTestSteps: any(named: 'clearTestSteps'),
                coverageEnabled: any(named: 'coverageEnabled'),
                webIsolation: any(named: 'webIsolation'),
                resultsJsonPath: any(named: 'resultsJsonPath'),
              ),
            ).captured.single
            as WebAppOptions;
    expect(options.errorExpect, expected);
  });
}
