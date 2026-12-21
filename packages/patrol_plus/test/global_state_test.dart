// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:patrol_plus/src/global_state.dart'
    show failureDetails, isRunnable, lastRunnableEntryName;
import 'package:test_api/src/backend/group.dart';
import 'package:test_api/src/backend/invoker.dart' show LocalTest;
import 'package:test_api/src/backend/metadata.dart';

void main() {
  LocalTest localTest(String name, {bool skip = false}) =>
      LocalTest(name, Metadata(skip: skip), () {});

  group('lastRunnableEntryName()', () {
    test('passes over skipped tests at the end', () {
      final group = Group('example_test', [
        localTest('example_test first'),
        localTest('example_test second'),
        localTest('example_test third', skip: true),
      ]);

      expect(lastRunnableEntryName(group), 'second');
    });

    test('passes over a skipped group at the end', () {
      final group = Group('example_test', [
        localTest('example_test first'),
        Group('example_test skipped', [
          localTest('example_test skipped only'),
        ], metadata: Metadata(skip: true)),
      ]);

      expect(lastRunnableEntryName(group), 'first');
    });

    test('passes over a group whose tests are all skipped', () {
      final group = Group('example_test', [
        Group('example_test alpha', [localTest('example_test alpha one')]),
        Group('example_test bravo', [
          localTest('example_test bravo one', skip: true),
        ]),
      ]);

      expect(lastRunnableEntryName(group), 'alpha');
    });

    test('is null when every test is skipped', () {
      final group = Group('example_test', [
        localTest('example_test first', skip: true),
      ]);

      expect(lastRunnableEntryName(group), isNull);
    });
  });

  test('isRunnable() leaves the test explorer out', () {
    expect(isRunnable(localTest('patrol_test_explorer')), isFalse);
  });

  group('failureDetails()', () {
    final stackTrace = StackTrace.fromString(
      '#0      main.<anonymous closure> (file:///app_test.dart:12:5)',
    );

    test('is null for a passing test', () {
      expect(
        failureDetails(
          passed: true,
          gathered: 'ignored',
          recorded: [AsyncError(StateError('ignored'), stackTrace)],
        ),
        isNull,
      );
    });

    test('keeps what the FlutterError.onError override gathered', () {
      expect(
        failureDetails(
          passed: false,
          gathered: 'Expected: <2>\n  Actual: <1>',
          recorded: [AsyncError(StateError('other'), stackTrace)],
        ),
        'Expected: <2>\n  Actual: <1>',
      );
    });

    // A timeout, a failing setUp or an error reported after the test body
    // completed never reaches FlutterError.onError, so nothing was gathered.
    // The native runner then reported only "Dart test failed: <name>" and
    // "null" (https://github.com/Bdaya-Dev/patrol/issues/<TBD>).
    test('falls back to the errors the test recorded, with stack traces', () {
      final details = failureDetails(
        passed: false,
        gathered: null,
        recorded: [
          AsyncError(
            TimeoutException('Test timed out after 5 seconds.'),
            stackTrace,
          ),
        ],
      );

      expect(details, contains('Test timed out after 5 seconds.'));
      expect(details, contains('app_test.dart:12:5'));
    });

    test('lists every recorded error when there are several', () {
      final details = failureDetails(
        passed: false,
        gathered: '',
        recorded: [
          AsyncError(StateError('first'), stackTrace),
          AsyncError(StateError('second'), stackTrace),
        ],
      );

      expect(details, contains('first'));
      expect(details, contains('second'));
    });

    test('is null when a failed test recorded no error at all', () {
      expect(
        failureDetails(passed: false, gathered: null, recorded: const []),
        isNull,
      );
    });
  });
}
