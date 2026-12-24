import 'dart:convert';
import 'dart:io' show ProcessResult;

import 'package:dispose_scope/dispose_scope.dart';
import 'package:file/memory.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/base/exceptions.dart';
import 'package:patrol_cli_plus/src/crossplatform/app_options.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart';
import 'package:patrol_cli_plus/src/macos/macos_test_backend.dart'
    hide BuildMode;
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';
import 'package:platform/platform.dart';
import 'package:test/test.dart';

import '../src/mocks.dart';

void main() {
  group('MacOSTestBackend.execute', () {
    late MockLogger logger;
    late List<String> warnings;

    setUp(() {
      logger = MockLogger();
      warnings = [];
      final task = MockTask();
      when(() => logger.task(any())).thenReturn(task);
      when(() => logger.warn(any())).thenAnswer((invocation) {
        warnings.add('${invocation.positionalArguments.first}');
      });
    });

    /// Runs `execute` with an xcodebuild that exits 0 and an `.xcresult` for
    /// which xcresulttool answers [results].
    Future<void> execute(ProcessResult results) {
      final fs = MemoryFileSystem.test();
      fs
          .file('build/macos_integ/Build/Products/Runner_macosx15.0.xctestrun')
          .createSync(recursive: true);
      final processManager = MockProcessManager();
      final xcodebuild = MockProcess();
      when(() => xcodebuild.stdout).thenAnswer((_) => const Stream.empty());
      when(() => xcodebuild.stderr).thenAnswer((_) => const Stream.empty());
      when(() => xcodebuild.exitCode).thenAnswer((_) async => 0);
      when(xcodebuild.kill).thenReturn(true);
      when(
        () => processManager.start(
          any(),
          runInShell: any(named: 'runInShell'),
          environment: any(named: 'environment'),
          workingDirectory: any(named: 'workingDirectory'),
        ),
      ).thenAnswer((_) async => xcodebuild);
      when(
        () => processManager.run(any(), runInShell: any(named: 'runInShell')),
      ).thenAnswer((invocation) async {
        final args = (invocation.positionalArguments.first as List)
            .cast<String>();
        return args.contains('-showsdks')
            ? ProcessResult(
                0,
                0,
                jsonEncode([
                  {'platform': 'macosx', 'sdkVersion': '15.0'},
                ]),
                '',
              )
            : results;
      });

      final backend = MacOSTestBackend(
        processManager: processManager,
        platform: FakePlatform(environment: {}),
        fs: fs,
        rootDirectory: fs.currentDirectory,
        parentDisposeScope: DisposeScope(),
        logger: logger,
      );
      return backend.execute(
        MacOSAppOptions(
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
          appServerPort: 8082,
          testServerPort: 8081,
        ),
        const Device(
          name: 'macOS',
          id: 'macos',
          targetPlatform: TargetPlatform.macOS,
          real: true,
        ),
      );
    }

    test('fails with exit code 79 when the .xcresult has no test', () async {
      await expectLater(
        execute(ProcessResult(0, 0, '{"testNodes":[]}', '')),
        throwsA(
          isA<ToolExit>()
              .having((e) => e.message, 'message', contains('ran no test'))
              .having((e) => e.exitCode, 'exitCode', 79),
        ),
      );
    });

    test('passes a run with a test', () async {
      await execute(
        ProcessResult(
          0,
          0,
          '{"testNodes":[{"name":"a","nodeType":"Test Case","result":"Passed"}]}',
          '',
        ),
      );

      expect(warnings, isEmpty);
    });

    test('warns when it cannot read the .xcresult', () async {
      await execute(ProcessResult(0, 64, '', 'unknown command'));

      expect(warnings, [contains('Could not check that any test ran')]);
    });
  });
}
