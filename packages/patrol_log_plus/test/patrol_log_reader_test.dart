// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:convert';
import 'dart:io';

import 'package:dispose_scope/dispose_scope.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_log_plus/patrol_log.dart';
import 'package:patrol_log_plus/patrol_log_reader.dart';
import 'package:test/test.dart';

class _MockStdout extends Mock implements Stdout {}

PatrolLogReader _buildReader({
  List<String>? capturedLogs,
  bool clearTestSteps = false,
  bool hideTestSteps = false,
  bool hideTestLifecycle = true,
  bool showFlutterLogs = false,
}) {
  return PatrolLogReader(
    scope: DisposeScope(),
    listenStdOut: (onData, {onError, onDone, cancelOnError}) =>
        const Stream<String>.empty().listen(onData),
    log: (capturedLogs ?? []).add,
    reportPath: 'test_report.html',
    showFlutterLogs: showFlutterLogs,
    hideTestSteps: hideTestSteps,
    clearTestSteps: clearTestSteps,
    hideTestLifecycle: hideTestLifecycle,
  );
}

String _patrolLogLine(Map<String, dynamic> json) =>
    'PATROL_LOG ${jsonEncode(json)}';

Map<String, dynamic> _testEntryJson({
  required String name,
  required String status,
  String? error,
}) => {
  'type': 'test',
  'name': name,
  'status': status,
  'timestamp': DateTime.now().toIso8601String(),
  'error': error,
};

void main() {
  group('PatrolLogReader', () {
    group('parseEntry', () {
      test('parses TestEntry with start status', () {
        final entry = PatrolLogReader.parseEntry(
          '{"type":"test","name":"my test","status":"start","timestamp":"2024-01-01T00:00:00.000Z","error":null}',
        );
        expect(entry, isA<TestEntry>());
        final testEntry = entry as TestEntry;
        expect(testEntry.name, 'my test');
        expect(testEntry.status, TestEntryStatus.start);
      });

      test('parses TestEntry with success status', () {
        final entry = PatrolLogReader.parseEntry(
          '{"type":"test","name":"my test","status":"success","timestamp":"2024-01-01T00:00:00.000Z","error":null}',
        );
        final testEntry = entry as TestEntry;
        expect(testEntry.status, TestEntryStatus.success);
      });

      test('parses TestEntry with failure status and error', () {
        final entry = PatrolLogReader.parseEntry(
          '{"type":"test","name":"my test","status":"failure","timestamp":"2024-01-01T00:00:00.000Z","error":"Something went wrong"}',
        );
        final testEntry = entry as TestEntry;
        expect(testEntry.status, TestEntryStatus.failure);
        expect(testEntry.error, 'Something went wrong');
      });

      test('parses TestEntry with skip status', () {
        final entry = PatrolLogReader.parseEntry(
          '{"type":"test","name":"my test","status":"skip","timestamp":"2024-01-01T00:00:00.000Z","error":null}',
        );
        final testEntry = entry as TestEntry;
        expect(testEntry.status, TestEntryStatus.skip);
      });

      test('parses StepEntry', () {
        final entry = PatrolLogReader.parseEntry(
          '{"type":"step","action":"tap","status":"start","timestamp":"2024-01-01T00:00:00.000Z","data":null}',
        );
        expect(entry, isA<StepEntry>());
      });

      test('parses LogEntry', () {
        final entry = PatrolLogReader.parseEntry(
          '{"type":"log","message":"hello","timestamp":"2024-01-01T00:00:00.000Z"}',
        );
        expect(entry, isA<LogEntry>());
        expect((entry as LogEntry).message, 'hello');
      });

      test('throws on unknown entry type', () {
        expect(
          () => PatrolLogReader.parseEntry(
            '{"type":"unknown","timestamp":"2024-01-01T00:00:00.000Z"}',
          ),
          throwsA(isA<ArgumentError>()),
        );
      });
    });

    group('_normalizeTestName (via test matching)', () {
      late PatrolLogReader reader;

      setUp(() async {
        reader = _buildReader();
        await reader.readEntries();
      });

      tearDown(() => reader.close());

      test('matches start and finish entries with the same name', () async {
        reader
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'my test', status: 'start')),
          )
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'my test', status: 'success')),
          );

        await pumpEventQueue();

        expect(reader.totalTests, 1);
        expect(reader.successfulTests, 1);
      });

      test(
        'matches web-prefixed finish entry to non-prefixed start entry',
        () async {
          reader
            ..parse(
              _patrolLogLine(_testEntryJson(name: 'my test', status: 'start')),
            )
            ..parse(
              _patrolLogLine(
                _testEntryJson(
                  name: 'web.some_test my test',
                  status: 'success',
                ),
              ),
            );

          await pumpEventQueue();

          expect(reader.totalTests, 1);
          expect(reader.successfulTests, 1);
          expect(reader.failedTestsCount, 0);
        },
      );

      test(
        'matches web-prefixed failed finish entry to non-prefixed start entry',
        () async {
          reader
            ..parse(
              _patrolLogLine(_testEntryJson(name: 'my test', status: 'start')),
            )
            ..parse(
              _patrolLogLine(
                _testEntryJson(
                  name: 'web.some_test my test',
                  status: 'failure',
                  error: 'Test failed',
                ),
              ),
            );

          await pumpEventQueue();

          expect(reader.totalTests, 1);
          expect(reader.failedTestsCount, 1);
        },
      );

      test('does not strip prefix when first token has no dot', () async {
        // 'myprefix test' — first token 'myprefix' has no dot, so it is not treated as a web prefix
        reader
          ..parse(
            _patrolLogLine(
              _testEntryJson(name: 'myprefix test', status: 'start'),
            ),
          )
          ..parse(
            _patrolLogLine(
              _testEntryJson(name: 'myprefix test', status: 'success'),
            ),
          );

        await pumpEventQueue();

        expect(reader.totalTests, 1);
        expect(reader.successfulTests, 1);
      });

      test('handles test name with no spaces (single token)', () async {
        reader
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'mytestname', status: 'start')),
          )
          ..parse(
            _patrolLogLine(
              _testEntryJson(name: 'mytestname', status: 'success'),
            ),
          );

        await pumpEventQueue();

        expect(reader.totalTests, 1);
        expect(reader.successfulTests, 1);
      });

      test('matches multiple tests with the same name in FIFO order', () async {
        reader
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'my test', status: 'start')),
          )
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'my test', status: 'start')),
          )
          ..parse(
            _patrolLogLine(
              _testEntryJson(name: 'web.shard1 my test', status: 'success'),
            ),
          )
          ..parse(
            _patrolLogLine(
              _testEntryJson(
                name: 'web.shard2 my test',
                status: 'failure',
                error: 'Error',
              ),
            ),
          );

        await pumpEventQueue();

        expect(reader.totalTests, 2);
        expect(reader.successfulTests, 1);
        expect(reader.failedTestsCount, 1);
      });

      test('strips only the first token when prefix contains a dot', () async {
        // 'web.file test name with spaces' should normalize to 'test name with spaces'
        reader
          ..parse(
            _patrolLogLine(
              _testEntryJson(name: 'test name with spaces', status: 'start'),
            ),
          )
          ..parse(
            _patrolLogLine(
              _testEntryJson(
                name: 'web.file test name with spaces',
                status: 'success',
              ),
            ),
          );

        await pumpEventQueue();

        expect(reader.totalTests, 1);
        expect(reader.successfulTests, 1);
      });

      // On mobile (iOS/Android), finish entries use currentTestFullName which
      // starts with the test file path in dotted notation, e.g.
      // "patrol_test.app_test my test".
      test(
        'matches mobile finish entry with patrol_test.file prefix',
        () async {
          reader
            ..parse(
              _patrolLogLine(
                _testEntryJson(name: 'increase counter', status: 'start'),
              ),
            )
            ..parse(
              _patrolLogLine(
                _testEntryJson(
                  name: 'patrol_test.app_test increase counter',
                  status: 'success',
                ),
              ),
            );

          await pumpEventQueue();

          expect(reader.totalTests, 1);
          expect(reader.successfulTests, 1);
        },
      );

      test(
        'matches mobile finish with deeply nested dotted path prefix',
        () async {
          // Path like patrol_test/features/auth_test.dart becomes
          // "patrol_test.features.auth_test" as the first token.
          reader
            ..parse(
              _patrolLogLine(
                _testEntryJson(name: 'should login', status: 'start'),
              ),
            )
            ..parse(
              _patrolLogLine(
                _testEntryJson(
                  name: 'patrol_test.features.auth_test should login',
                  status: 'success',
                ),
              ),
            );

          await pumpEventQueue();

          expect(reader.totalTests, 1);
          expect(reader.successfulTests, 1);
        },
      );

      test('correctly tracks multiple distinct sequential tests', () async {
        reader
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'first test', status: 'start')),
          )
          ..parse(
            _patrolLogLine(
              _testEntryJson(
                name: 'patrol_test.app_test first test',
                status: 'success',
              ),
            ),
          )
          ..parse(
            _patrolLogLine(
              _testEntryJson(name: 'second test', status: 'start'),
            ),
          )
          ..parse(
            _patrolLogLine(
              _testEntryJson(
                name: 'patrol_test.app_test second test',
                status: 'failure',
                error: 'Something went wrong',
              ),
            ),
          );

        await pumpEventQueue();

        expect(reader.totalTests, 2);
        expect(reader.successfulTests, 1);
        expect(reader.failedTestsCount, 1);
      });

      test('does not strip dots that appear mid-description', () async {
        // "version 1.0 test" — first token "version" has no dot, so the whole
        // name is kept intact and the web prefix can still be stripped correctly.
        reader
          ..parse(
            _patrolLogLine(
              _testEntryJson(name: 'version 1.0 test', status: 'start'),
            ),
          )
          ..parse(
            _patrolLogLine(
              _testEntryJson(
                name: 'web.app_test version 1.0 test',
                status: 'success',
              ),
            ),
          );

        await pumpEventQueue();

        expect(reader.totalTests, 1);
        expect(reader.successfulTests, 1);
      });

      test('finish entry for test in group matches its start entry', () async {
        // Both start and finish entries now use currentTestFullName which
        // includes the group name, so after normalization they match.
        reader
          ..parse(
            _patrolLogLine(
              _testEntryJson(name: 'HomeScreen my test', status: 'start'),
            ),
          )
          ..parse(
            _patrolLogLine(
              _testEntryJson(
                name: 'patrol_test.app_test HomeScreen my test',
                status: 'success',
              ),
            ),
          );

        await pumpEventQueue();

        expect(reader.totalTests, 1);
        expect(reader.successfulTests, 1);
      });
    });

    group('skip entries', () {
      late PatrolLogReader reader;
      late List<String> logs;

      setUp(() async {
        logs = [];
        reader = _buildReader(capturedLogs: logs, hideTestLifecycle: false);
        await reader.readEntries();
      });

      tearDown(() => reader.close());

      // A test that calls markTestSkipped() has already logged `start`, so its
      // `skip` closes that entry rather than counting as another test.
      test('a skip closes the started test of the same name', () async {
        reader
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'test a', status: 'start')),
          )
          ..parse(
            _patrolLogLine(
              _testEntryJson(
                name: 'patrol_test.app_test test a',
                status: 'skip',
              ),
            ),
          )
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'test b', status: 'start')),
          )
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'test b', status: 'success')),
          );

        await pumpEventQueue();

        expect(reader.totalTests, 2);
        expect(reader.successfulTests, 1);
        expect(reader.skippedTests, 1);
        expect(reader.failedTestsCount, 0);
      });

      // A statically skipped test never starts: its `skip` is the whole test.
      test('a skip with no started test still counts as one test', () async {
        reader.parse(
          _patrolLogLine(_testEntryJson(name: 'test c', status: 'skip')),
        );

        await pumpEventQueue();

        expect(reader.totalTests, 1);
        expect(reader.skippedTests, 1);
      });

      test('a skip after a start prints one skip line, with its duration, '
          'and no second test', () async {
        reader
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'test a', status: 'start')),
          )
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'test a', status: 'skip')),
          );

        await pumpEventQueue();

        expect(reader.totalTests, 1);
        expect(logs.where((l) => l.contains('test a')), hasLength(2));
        expect(logs.last, contains(TestEntryStatus.skip.name));
        // Only a closing line carries the test's duration.
        expect(logs.last, matches(RegExp(r'\(\d+s\)')));
      });

      // A test that skips itself again under the same reader (patrol develop
      // reruns it): each skip closes its own start.
      test(
        'start, skip, start, skip of one test is two skipped runs',
        () async {
          for (var i = 0; i < 2; i++) {
            reader
              ..parse(
                _patrolLogLine(_testEntryJson(name: 't a', status: 'start')),
              )
              ..parse(
                _patrolLogLine(_testEntryJson(name: 't a', status: 'skip')),
              );
          }

          await pumpEventQueue();

          expect(reader.totalTests, 2);
          expect(reader.skippedTests, 2);
        },
      );

      // The native side reports a statically skipped test more than once.
      test('a repeated skip with no start still counts once', () async {
        reader
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'test c', status: 'skip')),
          )
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'test c', status: 'skip')),
          );

        await pumpEventQueue();

        expect(reader.totalTests, 1);
        expect(reader.skippedTests, 1);
      });
    });

    group('toResultsJson', () {
      late PatrolLogReader reader;

      setUp(() async {
        reader = _buildReader();
        await reader.readEntries();
      });

      tearDown(() => reader.close());

      // What `patrol test --results-json` writes, so CI can read a run's
      // outcome without parsing the printed summary.
      test('lists each test with its outcome and the totals', () async {
        reader
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'test a', status: 'start')),
          )
          ..parse(
            _patrolLogLine(
              _testEntryJson(
                name: 'patrol_test.app_test test a',
                status: 'skip',
              ),
            ),
          )
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'test b', status: 'start')),
          )
          ..parse(
            _patrolLogLine(
              _testEntryJson(
                name: 'patrol_test.app_test test b',
                status: 'success',
              ),
            ),
          )
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'test c', status: 'start')),
          )
          ..parse(
            _patrolLogLine(
              _testEntryJson(
                name: 'patrol_test.app_test test c',
                status: 'failure',
                error: 'boom',
              ),
            ),
          )
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'test d', status: 'start')),
          );

        await pumpEventQueue();

        expect(reader.toResultsJson(), {
          'schema': 'patrol.test_results/1',
          'total': 4,
          'passed': 1,
          'failed': 1,
          'skipped': 1,
          'unfinished': 1,
          'tests': [
            {'name': 'patrol_test.app_test test a', 'status': 'skipped'},
            {'name': 'patrol_test.app_test test b', 'status': 'passed'},
            {'name': 'patrol_test.app_test test c', 'status': 'failed'},
            {'name': 'test d', 'status': 'unfinished'},
          ],
        });
      });
    });

    group('summary', () {
      test(
        'counts and names the tests that started and never finished',
        () async {
          final reader = _buildReader()
            ..listen()
            ..parse(
              _patrolLogLine(_testEntryJson(name: 'test a', status: 'start')),
            )
            ..parse(
              _patrolLogLine(_testEntryJson(name: 'test a', status: 'success')),
            )
            ..parse(
              _patrolLogLine(_testEntryJson(name: 'test b', status: 'start')),
            );

          await pumpEventQueue();

          expect(reader.unfinishedTestsCount, 1);
          expect(reader.summary, contains('Total: 2\n'));
          expect(reader.summary, contains('Incomplete: 1\n  - test b\n'));
        },
      );

      test('has no Incomplete line when every test finished', () async {
        final reader = _buildReader()
          ..listen()
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'test a', status: 'start')),
          )
          ..parse(
            _patrolLogLine(_testEntryJson(name: 'test a', status: 'success')),
          );

        await pumpEventQueue();

        expect(reader.summary, isNot(contains('Incomplete')));
      });
    });

    group('parse (showFlutterLogs verbose mode)', () {
      // Regression test for the F-A auth-prelude root cause: a raw
      // Node/Playwright exception thrown out of the Playwright test fixture
      // (never routed through page.on('console'), which is the only thing
      // that prefixes browser text with "Playwright:") used to be silently
      // dropped by the `_ => null` fallback even with --show-flutter-logs
      // set, leaving CI logs with no indication of the real failure cause.
      test('passes through an unmatched raw line instead of dropping it', () {
        final captured = <String>[];
        _buildReader(
          capturedLogs: captured,
          showFlutterLogs: true,
        ).parse('TimeoutError: locator.click: Timeout 30000ms exceeded');

        expect(
          captured,
          contains('TimeoutError: locator.click: Timeout 30000ms exceeded'),
        );
      });

      test(
        'still drops unmatched lines when showFlutterLogs is false (default, unchanged)',
        () {
          final captured = <String>[];
          _buildReader(
            capturedLogs: captured,
          ).parse('TimeoutError: locator.click: Timeout 30000ms exceeded');

          expect(captured, isEmpty);
        },
      );

      test(
        'still routes known-prefixed lines to their own parser, not the passthrough',
        () {
          final captured = <String>[];
          _buildReader(
            capturedLogs: captured,
            showFlutterLogs: true,
          ).parse('Playwright: hello from the browser console');

          expect(captured, ['hello from the browser console']);
        },
      );
    });

    group('_clearLines', () {
      Future<String> runWithCapturedStdout(Future<void> Function() body) async {
        final mockStdout = _MockStdout();
        final captured = StringBuffer();
        when(() => mockStdout.write(any())).thenAnswer((invocation) {
          captured.write(invocation.positionalArguments.first);
        });
        await IOOverrides.runZoned(body, stdout: () => mockStdout);
        return captured.toString();
      }

      test(
        'does not write ANSI clear sequences when hideTestLifecycle is true',
        () async {
          // Regression test for: _clearLines was called with +1 for the
          // test-start line even when hideTestLifecycle: true meant it was
          // never printed, causing unrelated output (e.g. warnings) to be
          // erased.
          final output = await runWithCapturedStdout(() async {
            final reader = _buildReader(
              clearTestSteps: true,
              hideTestSteps: true,
            );
            await reader.readEntries();
            reader
              ..parse(
                _patrolLogLine(
                  _testEntryJson(name: 'my test', status: 'start'),
                ),
              )
              ..parse(
                _patrolLogLine(
                  _testEntryJson(name: 'my test', status: 'success'),
                ),
              );
            await pumpEventQueue();
            reader.close();
          });

          expect(output, isNot(contains('\x1B[A\x1B[K')));
        },
      );

      test(
        'writes ANSI clear sequence for the start line when hideTestLifecycle is false',
        () async {
          // Verify the normal (non-sharded) clearing path still works: one
          // clear for the test-start line on successful completion.
          final output = await runWithCapturedStdout(() async {
            final reader = _buildReader(
              clearTestSteps: true,
              hideTestLifecycle: false,
            );
            await reader.readEntries();
            reader
              ..parse(
                _patrolLogLine(
                  _testEntryJson(name: 'my test', status: 'start'),
                ),
              )
              ..parse(
                _patrolLogLine(
                  _testEntryJson(name: 'my test', status: 'success'),
                ),
              );
            await pumpEventQueue();
            reader.close();
          });

          expect(output, contains('\x1B[A\x1B[K'));
        },
      );
    });
  });
}
