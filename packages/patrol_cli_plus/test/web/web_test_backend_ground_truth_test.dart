// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dispose_scope/dispose_scope.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/crossplatform/app_options.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart';
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';
import 'package:patrol_cli_plus/src/web/web_test_backend.dart';
import 'package:patrol_log_plus/patrol_log.dart';
import 'package:test/test.dart';

import '../src/mocks.dart';

// #61: `patrol test` on web decides pass/fail from Playwright's own counts
// (the internal JSON reporter), not from PATROL_LOG alone, which misses
// failures that happen outside the Dart test body.

PlaywrightRunResult _result({
  int expected = 0,
  int unexpected = 0,
  int flaky = 0,
  int skipped = 0,
}) => PlaywrightRunResult(
  expected: expected,
  unexpected: unexpected,
  flaky: flaky,
  skipped: skipped,
);

const _webDevice = Device(
  name: 'Chrome',
  id: 'chrome',
  targetPlatform: TargetPlatform.web,
  real: false,
);

const _options = WebAppOptions(
  flutter: FlutterAppOptions(
    command: FlutterCommand('flutter'),
    target: 'patrol_test/app_test.dart',
    buildMode: BuildMode.debug,
    flavor: null,
    buildName: null,
    buildNumber: null,
    dartDefines: {},
    dartDefineFromFilePaths: [],
  ),
);

Map<String, Object?> _spec(
  String title,
  String status,
  List<String> errorPerAttempt,
) => {
  'title': title,
  'tests': [
    {
      'status': status,
      'results': [
        for (final message in errorPerAttempt)
          {
            'errors': [
              {'message': message},
            ],
          },
      ],
    },
  ],
};

/// A fixture timeout, as Playwright's json reporter writes it. The Dart test
/// body never starts, so PATROL_LOG has no entry for it.
final _failedSuite = {
  'specs': [
    _spec('qa.a_test a passes', 'unexpected', [
      '\x1b[31mTest timeout of 60000ms exceeded while setting up "page".\x1b[39m',
    ]),
  ],
};

void main() {
  group('decidePlaywrightRun with Playwright results', () {
    PlaywrightRunVerdict decide(PlaywrightRunResult result, {int exit = 0}) =>
        decidePlaywrightRun(
          realResult: result,
          exitCode: exit,
          patrolLogFailedCount: 0,
          smokeMode: false,
        );

    test('passes when every test passed and Playwright exited 0', () {
      final verdict = decide(_result(expected: 3));
      expect(verdict.failure, isNull);
      expect(verdict.printPatrolLogSummary, isFalse);
    });

    test('passes with a flaky test that passed on retry', () {
      expect(decide(_result(expected: 2, flaky: 1)).failure, isNull);
    });

    test('passes when some tests are skipped and the exit code is 0', () {
      expect(decide(_result(expected: 2, skipped: 1)).failure, isNull);
    });

    // The #61 case: PATROL_LOG logged success, a fixture teardown threw.
    test('fails on an unexpected result even when Playwright exited 0', () {
      expect(decide(_result(unexpected: 1)).failure, '1 test(s) failed.');
    });

    test('fails on a timed-out test, which Playwright counts as '
        'unexpected', () {
      expect(
        decide(_result(expected: 1, unexpected: 1), exit: 1).failure,
        '1 test(s) failed.',
      );
    });

    // Playwright counts interrupted and never-run tests as skipped; only the
    // exit code tells them apart from real skips.
    test('fails when tests did not run and Playwright exited non-zero', () {
      final failure = decide(_result(expected: 1, skipped: 4), exit: 1).failure;
      expect(failure, contains('exited with code 1'));
      expect(failure, contains('4 test(s) did not run'));
    });

    test('fails when no test ran at all', () {
      expect(decide(_result()).failure, contains('No tests ran'));
    });

    test('fails on a non-zero exit code with no failed or skipped test', () {
      expect(
        decide(_result(expected: 2), exit: 130).failure,
        'Playwright process exited unexpectedly with code 130',
      );
    });
  });

  group('decidePlaywrightRun without Playwright results', () {
    test('fails on PATROL_LOG failures', () {
      final verdict = decidePlaywrightRun(
        realResult: null,
        exitCode: 0,
        patrolLogFailedCount: 2,
        smokeMode: false,
      );
      expect(verdict.failure, 'Some tests failed.');
      expect(verdict.printPatrolLogSummary, isTrue);
    });

    test('fails on a non-zero exit code', () {
      expect(
        decidePlaywrightRun(
          realResult: null,
          exitCode: 1,
          patrolLogFailedCount: 0,
          smokeMode: false,
        ).failure,
        'Playwright process exited unexpectedly with code 1',
      );
    });

    test('passes on exit code 0 with no PATROL_LOG failure', () {
      expect(
        decidePlaywrightRun(
          realResult: null,
          exitCode: 0,
          patrolLogFailedCount: 0,
          smokeMode: false,
        ).failure,
        isNull,
      );
    });

    test('does not print the PATROL_LOG summary in smoke mode', () {
      final verdict = decidePlaywrightRun(
        realResult: null,
        exitCode: 1,
        patrolLogFailedCount: 0,
        smokeMode: true,
      );
      expect(verdict.printPatrolLogSummary, isFalse);
      expect(verdict.failure, isNotNull);
    });
  });

  test('smoke mode uses Playwright results like any other run', () {
    expect(
      decidePlaywrightRun(
        realResult: _result(unexpected: 1),
        exitCode: 0,
        patrolLogFailedCount: 0,
        smokeMode: true,
      ).failure,
      '1 test(s) failed.',
    );
  });

  group('readPlaywrightRunResult', () {
    late Directory dir;

    setUp(() => dir = Directory.systemTemp.createTempSync('patrol_results_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('is null when the file is missing', () {
      expect(readPlaywrightRunResult('${dir.path}/missing.json'), isNull);
    });

    test('is null when the file is malformed', () {
      final file = File('${dir.path}/results.json')..writeAsStringSync('{');
      expect(readPlaywrightRunResult(file.path), isNull);
    });

    test('is null when the path is a directory', () {
      expect(readPlaywrightRunResult(dir.path), isNull);
    });

    test('parses the stats block', () {
      final file = File('${dir.path}/results.json')
        ..writeAsStringSync('{"stats":{"expected":2,"unexpected":1}}');
      expect(readPlaywrightRunResult(file.path)?.failed, 1);
    });
  });

  group('formatPlaywrightRunSummary', () {
    test('keeps the report and duration lines', () {
      final summary = formatPlaywrightRunSummary(
        _result(expected: 3, unexpected: 1, skipped: 1),
        exitCode: 0,
        reportPath: '/ci/playwright report',
        duration: const Duration(minutes: 2, seconds: 5),
      );
      expect(summary, contains('Total: 5'));
      expect(summary, contains('Successful: 3'));
      expect(summary, contains('Failed: 1'));
      expect(summary, contains('Skipped: 1'));
      expect(summary, contains('Report: /ci/playwright%20report'));
      expect(summary, contains('Duration: 2m 5s'));
    });

    test('says "not run" when Playwright exited non-zero', () {
      final summary = formatPlaywrightRunSummary(
        _result(expected: 1, skipped: 4),
        exitCode: 1,
        reportPath: '/r',
        duration: Duration.zero,
      );
      expect(summary, contains('Skipped or not run: 4'));
    });
  });

  group('tests that never finished', () {
    test('are counted apart from the skipped ones and named', () {
      final summary = formatPlaywrightRunSummary(
        const PlaywrightRunResult(
          expected: 1,
          unexpected: 0,
          flaky: 0,
          skipped: 2,
          tests: [
            (name: 'app done', status: TestResultStatus.passed),
            (name: 'app skipped', status: TestResultStatus.skipped),
            (name: 'app cut off', status: TestResultStatus.unfinished),
          ],
        ),
        exitCode: 1,
        reportPath: '/r',
        duration: Duration.zero,
      );
      expect(summary, contains('Total: 3\n'));
      expect(summary, contains('Skipped: 1\n'));
      expect(summary, contains('Incomplete: 1\n  - app cut off\n'));
      expect(summary, isNot(contains('not run')));
    });

    test('fail the run without a report, also with exit code 0', () {
      final verdict = decidePlaywrightRun(
        realResult: null,
        exitCode: 0,
        patrolLogFailedCount: 0,
        patrolLogUnfinishedCount: 2,
        smokeMode: false,
      );
      expect(verdict.failure, '2 test(s) started and never finished.');
    });

    test('are named over a bare exit code without a report', () {
      final verdict = decidePlaywrightRun(
        realResult: null,
        exitCode: 1,
        patrolLogFailedCount: 0,
        patrolLogUnfinishedCount: 1,
        smokeMode: false,
      );
      expect(
        verdict.failure,
        '1 test(s) started and never finished. '
        'Playwright process exited with code 1.',
      );
    });
  });

  group('playwrightFailureMessages', () {
    List<String> messages(Map<String, Object?> report) =>
        playwrightFailureMessages(jsonEncode(report));

    test('names the failed test and strips terminal colours', () {
      expect(
        messages({
          'suites': [_failedSuite],
        }),
        [
          '''
qa.a_test a passes
  Test timeout of 60000ms exceeded while setting up "page".''',
        ],
      );
    });

    test('finds tests in nested suites and ignores the ones that passed', () {
      final found = messages({
        'suites': [
          {
            'suites': [
              _failedSuite,
              {
                'specs': [
                  _spec('flaky', 'flaky', ['first attempt']),
                  _spec('skipped', 'skipped', []),
                ],
              },
            ],
          },
        ],
      });
      expect(found, hasLength(1));
      expect(found.single, startsWith('qa.a_test a passes'));
    });

    test('reports errors raised outside any test', () {
      expect(
        messages({
          'errors': [
            {'message': 'TimeoutError: page.waitForFunction'},
          ],
        }),
        ['TimeoutError: page.waitForFunction'],
      );
    });

    test('prints the same error once when a retry repeats it', () {
      final found = messages({
        'suites': [
          {
            'specs': [
              _spec('t', 'unexpected', ['boom', 'boom']),
            ],
          },
        ],
      });
      expect(found, ['t\n  boom']);
    });

    test('says so when Playwright recorded no message', () {
      final found = messages({
        'suites': [
          {
            'specs': [_spec('t', 'unexpected', [])],
          },
        ],
      });
      expect(found.single, contains('no error message'));
    });

    test('cuts a long message and says how much was cut', () {
      final long = List.generate(50, (i) => 'line $i').join('\n');
      final found = messages({
        'errors': [
          {'message': long},
        ],
      }).single;
      expect(found, contains('line 19'));
      expect(found, isNot(contains('line 20')));
      expect(found, contains('30 more line(s)'));
    });

    test('is empty for a malformed report', () {
      expect(playwrightFailureMessages('not json'), isEmpty);
      expect(playwrightFailureMessages('{"suites":3,"errors":[4]}'), isEmpty);
    });
  });

  group('WebTestBackend.execute uses the Playwright results', () {
    setUpAll(() => registerFallbackValue(ProcessSignal.sigterm));

    late Directory projectDir;
    late MockProcessManager processManager;
    late MockLogger logger;
    late Completer<int> playwrightExitCode;
    late WebTestBackend backend;

    setUp(() {
      projectDir = Directory.systemTemp.createTempSync('patrol_web_61_');
      for (final file in [
        'package.json',
        'playwright.config.ts',
        'tests/test.spec.ts',
        'tests/develop.ts',
        'tests/smokeTest.spec.ts',
      ]) {
        File(
          '${projectDir.path}/patrol/web_runner/$file',
        ).createSync(recursive: true);
      }
      File('${projectDir.path}/.dart_tool/package_config.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          jsonEncode({
            'configVersion': 2,
            'packages': [
              {
                'name': 'patrol_plus',
                'rootUri': Directory(
                  '${projectDir.path}/patrol',
                ).uri.toString(),
                'packageUri': 'lib/',
              },
            ],
          }),
        );

      processManager = MockProcessManager();
      logger = MockLogger();
      when(() => logger.info(any())).thenReturn(null);
      when(() => logger.detail(any())).thenReturn(null);
      when(() => logger.warn(any())).thenReturn(null);

      when(
        () => processManager.start(any(that: contains('web-server'))),
      ).thenAnswer(
        (_) async => _process(
          Completer<int>(),
          stdout: 'lib/main.dart is being served at http://localhost:8080\n',
        ),
      );
      when(
        () => processManager.run(
          any(),
          workingDirectory: any(named: 'workingDirectory'),
          runInShell: any(named: 'runInShell'),
        ),
      ).thenAnswer((_) async => ProcessResult(0, 0, '', ''));

      playwrightExitCode = Completer<int>();
      backend = _ReadyWebTestBackend(
        processManager: processManager,
        parentDisposeScope: DisposeScope(),
        logger: logger,
      );
    });

    tearDown(() => projectDir.deleteSync(recursive: true));

    void playwrightWritesResults(
      String stats, {
      required int exitCode,
      String extra = '',
    }) {
      when(
        () => processManager.start(
          any(that: contains('playwright')),
          workingDirectory: any(named: 'workingDirectory'),
          environment: any(named: 'environment'),
          runInShell: any(named: 'runInShell'),
        ),
      ).thenAnswer((invocation) async {
        final env =
            invocation.namedArguments[#environment] as Map<String, String>;
        File('${env['PATROL_TEST_REPORT_DIR']}/$internalResultsFilename')
          ..createSync(recursive: true)
          ..writeAsStringSync('{"stats":$stats$extra}');
        scheduleMicrotask(() => playwrightExitCode.complete(exitCode));
        return _process(playwrightExitCode);
      });
    }

    Future<void> execute() => IOOverrides.runZoned(
      () => backend.execute(_options, _webDevice),
      getCurrentDirectory: () => projectDir,
    );

    // PATROL_LOG saw no failure and Playwright exited 0, yet Playwright
    // counted an unexpected result. Without the results file the run passed.
    test('fails a run Playwright marked failed despite exit code 0', () async {
      playwrightWritesResults('{"expected":0,"unexpected":1}', exitCode: 0);

      await expectLater(execute(), throwsA('1 test(s) failed.'));
      verify(() => logger.info(any(that: contains('Failed: 1')))).called(1);
    });

    test('prints why a test failed when Dart never logged it', () async {
      playwrightWritesResults(
        '{"expected":0,"unexpected":1}',
        exitCode: 1,
        extra: ',"suites":${jsonEncode([_failedSuite])}',
      );

      await expectLater(execute(), throwsA('1 test(s) failed.'));
      verify(
        () => logger.err(any(that: contains('while setting up "page"'))),
      ).called(1);
    });

    test('still ends when the report disappears after the summary', () async {
      playwrightWritesResults(
        '{"expected":0,"unexpected":1}',
        exitCode: 1,
        extra: ',"suites":${jsonEncode([_failedSuite])}',
      );
      when(() => logger.info(any(that: contains('Failed: 1')))).thenAnswer((_) {
        for (final file in projectDir.listSync(recursive: true)) {
          if (file.path.endsWith(internalResultsFilename)) {
            file.deleteSync();
          }
        }
      });

      await expectLater(
        execute().timeout(const Duration(seconds: 10)),
        throwsA('1 test(s) failed.'),
      );
    });

    test('prints why no test ran', () async {
      playwrightWritesResults(
        '{"expected":0,"unexpected":0}',
        exitCode: 1,
        extra: ',"errors":[{"message":"Patrol discovered 0 tests"}]',
      );

      await expectLater(execute(), throwsA(startsWith('No tests ran')));
      verify(
        () => logger.err(any(that: contains('Patrol discovered 0 tests'))),
      ).called(1);
    });

    test('passes a run Playwright marked passed', () async {
      playwrightWritesResults('{"expected":2,"unexpected":0}', exitCode: 0);

      await execute();
      verify(() => logger.info(any(that: contains('Successful: 2')))).called(1);
    });
  });
}

MockProcess _process(Completer<int> exitCode, {String? stdout}) {
  final process = MockProcess();
  when(() => process.stdout).thenAnswer(
    (_) => stdout == null
        ? const Stream.empty()
        : Stream<List<int>>.value(utf8.encode(stdout)),
  );
  when(() => process.stderr).thenAnswer((_) => const Stream.empty());
  when(() => process.exitCode).thenAnswer((_) => exitCode.future);
  when(() => process.kill(any())).thenAnswer((invocation) {
    final signal = invocation.positionalArguments.first as ProcessSignal;
    if (!exitCode.isCompleted) {
      exitCode.complete(-signal.signalNumber);
    }
    return true;
  });
  return process;
}

class _ReadyWebTestBackend extends WebTestBackend {
  _ReadyWebTestBackend({
    required super.processManager,
    required super.parentDisposeScope,
    required super.logger,
  });

  @override
  Future<bool> verifyServerReady(String url, {String? tlsCertPath}) =>
      Future.value(true);
}
