import 'dart:convert';
import 'dart:io' show ProcessResult;

import 'package:dispose_scope/dispose_scope.dart';
import 'package:file/memory.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/crossplatform/app_options.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart';
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';
import 'package:platform/platform.dart';
import 'package:test/test.dart';

import '../src/mocks.dart';

/// A device log line as `idevicesyslog` or `log stream` prints it.
String _logLine(String name, String status) =>
    'Runner: flutter: PATROL_LOG '
    '${jsonEncode({'timestamp': '2026-01-01T00:00:00.000', 'type': 'test', 'name': name, 'status': status})}';

Map<String, dynamic> _testCase(String name, String result) => {
  'name': name,
  'nodeIdentifier': 'RunnerUITests/$name',
  'nodeType': 'Test Case',
  'result': result,
};

/// The shape of `xcresulttool get test-results tests`.
String _results(List<Map<String, dynamic>> cases) => jsonEncode({
  'testNodes': [
    {
      'name': 'Runner',
      'nodeType': 'Test Plan',
      'children': [
        {
          'name': 'RunnerUITests',
          'nodeType': 'UI test bundle',
          'children': [
            {
              'name': 'RunnerUITests',
              'nodeType': 'Test Suite',
              'children': cases,
            },
          ],
        },
      ],
    },
  ],
});

void main() {
  group('IOSTestBackend.execute summary', () {
    late MemoryFileSystem fs;
    late MockProcessManager processManager;
    late MockLogger logger;
    late List<String> printed;
    late List<String> warnings;

    setUp(() {
      fs = MemoryFileSystem.test();
      fs
          .file('build/ios_integ/Build/Products/Runner_iphoneos18.0.xctestrun')
          .createSync(recursive: true);
      processManager = MockProcessManager();
      logger = MockLogger();
      printed = [];
      warnings = [];
      final task = MockTask();
      when(() => logger.task(any())).thenReturn(task);
      when(() => logger.info(any())).thenAnswer((invocation) {
        printed.add('${invocation.positionalArguments.first}');
      });
      when(() => logger.warn(any())).thenAnswer((invocation) {
        warnings.add('${invocation.positionalArguments.first}');
      });
    });

    /// Runs `execute` against a device log that carries [logLines] and an
    /// `.xcresult` for which xcresulttool answers [results].
    Future<String> run({
      required List<String> logLines,
      required ProcessResult results,
      String? resultsJsonPath,
    }) async {
      final logProcess = MockProcess();
      when(() => logProcess.stdout).thenAnswer(
        (_) => Stream.value(utf8.encode(logLines.map((l) => '$l\n').join())),
      );
      when(() => logProcess.stderr).thenAnswer((_) => const Stream.empty());
      when(logProcess.kill).thenReturn(true);

      final xcodebuild = MockProcess();
      when(() => xcodebuild.stdout).thenAnswer((_) => const Stream.empty());
      when(() => xcodebuild.stderr).thenAnswer((_) => const Stream.empty());
      when(() => xcodebuild.exitCode).thenAnswer(
        (_) => Future.delayed(const Duration(milliseconds: 50), () => 0),
      );
      when(xcodebuild.kill).thenReturn(true);

      // One stub for both starts: the log stream and xcodebuild.
      when(
        () => processManager.start(
          any(),
          runInShell: any(named: 'runInShell'),
          environment: any(named: 'environment'),
          workingDirectory: any(named: 'workingDirectory'),
        ),
      ).thenAnswer((invocation) async {
        final args = (invocation.positionalArguments.first as List)
            .cast<String>();
        final bundle = args.indexOf('-resultBundlePath');
        if (bundle == -1) {
          return logProcess;
        }
        fs.directory(args[bundle + 1]).createSync(recursive: true);
        return xcodebuild;
      });
      when(
        () => processManager.run(any(), runInShell: any(named: 'runInShell')),
      ).thenAnswer((invocation) async {
        final args = (invocation.positionalArguments.first as List)
            .cast<String>();
        if (args.contains('-showsdks')) {
          return ProcessResult(
            0,
            0,
            jsonEncode([
              {'platform': 'iphonesimulator', 'sdkVersion': '18.0'},
            ]),
            '',
          );
        }
        if (args.contains('test-results')) {
          return results;
        }
        fail('unexpected command: $args');
      });

      final backend = IOSTestBackend(
        processManager: processManager,
        platform: FakePlatform(environment: {}),
        fs: fs,
        rootDirectory: fs.currentDirectory,
        parentDisposeScope: DisposeScope(),
        logger: logger,
      );
      await backend.execute(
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
        const Device(
          name: 'iPhone',
          id: 'udid',
          targetPlatform: TargetPlatform.iOS,
          real: true,
        ),
        showFlutterLogs: false,
        hideTestSteps: true,
        clearTestSteps: false,
        resultsJsonPath: resultsJsonPath,
      );

      return printed.singleWhere((m) => m.contains('Test summary:'));
    }

    // The device log drops lines: here the first test lost its opening entry,
    // the second its closing entry.
    final lossyLog = [
      _logLine('app_test first', 'success'),
      _logLine('app_test second', 'start'),
      _logLine('app_test third', 'start'),
      _logLine('app_test third', 'success'),
    ];

    test('counts the tests from the .xcresult, not the device log', () async {
      final summary = await run(
        logLines: lossyLog,
        results: ProcessResult(
          0,
          0,
          _results([
            _testCase('app_test first', 'Passed'),
            _testCase('app_test second', 'Passed'),
            _testCase('app_test third', 'Passed'),
          ]),
          '',
        ),
      );

      expect(summary, contains('Total: 3\n'));
      expect(summary, contains('Successful: 3\n'));
      expect(summary, contains('Failed: 0\n'));
      expect(summary, contains('Skipped: 0\n'));
      expect(warnings, isEmpty);
    });

    test('names failures and tests with no result', () async {
      final summary = await run(
        logLines: lossyLog,
        results: ProcessResult(
          0,
          0,
          _results([
            _testCase('app_test first', 'Failed'),
            _testCase('app_test second', 'unknown'),
            _testCase('app_test third', 'Skipped'),
            _testCase('app_test fourth', 'Expected Failure'),
          ]),
          '',
        ),
      );

      expect(summary, contains('Total: 4\n'));
      expect(summary, contains('Successful: 1\n'));
      expect(summary, contains('Failed: 1\n  - first '));
      expect(summary, contains('Skipped: 1\n'));
      expect(summary, contains('Incomplete: 1\n  - second '));
    });

    test('names tests of the runtime runner by their Dart names', () async {
      // That runner's XCTest selectors encode spaces as `+`, and `+` itself.
      final summary = await run(
        logLines: lossyLog,
        results: ProcessResult(
          0,
          0,
          _results([
            _testCase('example_test+signs+in', 'Failed'),
            _testCase('example_test+adds+1__PLUS__1', 'unknown'),
          ]),
          '',
        ),
      );

      expect(summary, contains('  - signs in '));
      expect(summary, contains('/example_test.dart)'));
      expect(summary, contains('  - adds 1+1 '));
    });

    /// The `--results-json` file of a run, its tests as name -> status.
    Map<String, dynamic> resultsFile() {
      final json =
          jsonDecode(fs.file('results.json').readAsStringSync())
              as Map<String, dynamic>;
      return {
        ...json,
        'tests': {
          for (final t in json['tests'] as List)
            (t as Map)['name']: t['status'],
        },
      };
    }

    test('writes --results-json from the .xcresult too', () async {
      await run(
        logLines: lossyLog,
        results: ProcessResult(
          0,
          0,
          _results([
            _testCase('app_test first', 'Passed'),
            _testCase('app_test second', 'Failed'),
            _testCase('app_test third', 'Skipped'),
            _testCase('app_test fourth', 'unknown'),
          ]),
          '',
        ),
        resultsJsonPath: 'results.json',
      );

      expect(resultsFile(), {
        'schema': 'patrol.test_results/1',
        'total': 4,
        'passed': 1,
        'failed': 1,
        'skipped': 1,
        'unfinished': 1,
        'source': 'xcresult',
        'tests': {
          'app_test first': 'passed',
          'app_test second': 'failed',
          'app_test third': 'skipped',
          'app_test fourth': 'unfinished',
        },
      });
    });

    test(
      'writes --results-json from the device log without a bundle',
      () async {
        await run(
          logLines: lossyLog,
          results: ProcessResult(0, 64, '', 'unknown command'),
          resultsJsonPath: 'results.json',
        );

        expect(resultsFile()['source'], 'device-log');
        expect(warnings, contains(contains('counted from the device log')));
        expect(resultsFile()['tests'], {
          'app_test second': 'unfinished',
          'app_test third': 'passed',
        });
      },
    );

    for (final (description, results) in [
      ('xcresulttool fails', ProcessResult(0, 64, '', 'unknown command')),
      ('xcresulttool prints no JSON', ProcessResult(0, 0, 'nope', '')),
      ('the .xcresult has no test case', ProcessResult(0, 0, _results([]), '')),
    ]) {
      test(
        'falls back to the device log and says so when $description',
        () async {
          final summary = await run(logLines: lossyLog, results: results);

          expect(summary, contains('Total: 2\n'));
          expect(summary, contains('Successful: 1\n'));
          expect(warnings, contains(contains('counted from the device log')));
        },
      );
    }
  });
}
