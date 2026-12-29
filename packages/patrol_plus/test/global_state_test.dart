// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:patrol_plus/src/global_state.dart'
    show
        currentTestFailureDetails,
        currentTestFullName,
        currentTestSkipReason,
        failureDetails,
        isCurrentTestPassing,
        isCurrentTestSkipped,
        isRunnable,
        lastRunnableEntryName,
        maxFailureDetailsLength,
        recordSkipReason,
        truncateFailureDetails;
import 'package:test_api/src/backend/group.dart';
import 'package:test_api/src/backend/invoker.dart' show LocalTest;
import 'package:test_api/src/backend/metadata.dart';
import 'package:test_api/src/backend/runtime.dart';
import 'package:test_api/src/backend/state.dart';
import 'package:test_api/src/backend/suite.dart';
import 'package:test_api/src/backend/suite_platform.dart';

void main() {
  LocalTest localTest(String name, {bool skip = false}) =>
      LocalTest(name, Metadata(skip: skip), () {});

  test('currentTestFullName cuts a long non-ASCII name to 190 bytes', () async {
    String? fullName;
    final localTest = LocalTest(
      'a_test ${'\uAC00' * 100}',
      Metadata.empty,
      () => fullName = currentTestFullName,
    );
    final group = Group('a_test', [localTest]);

    await localTest
        .load(
          Suite(Group.root([group]), SuitePlatform(Runtime.vm)),
          groups: [group],
        )
        .run();

    expect(fullName, matches(RegExp('^a_test ${'\uAC00' * 58}-[0-9a-f]{8}\$')));
  });

  group('isCurrentTestSkipped', () {
    test('is false for a running test', () {
      expect(isCurrentTestSkipped, isFalse);
      expect(isCurrentTestPassing, isTrue);
    });

    // package:test counts a skip as passing, so isCurrentTestPassing alone
    // reported a test that called markTestSkipped() as a success.
    test('is true once the test calls markTestSkipped()', () {
      markTestSkipped('needs a reachable endpoint');
      expect(isCurrentTestPassing, isTrue);
      expect(isCurrentTestSkipped, isTrue);
    });
  });

  group('currentTestSkipReason', () {
    test('is null when the test has not skipped', () {
      recordSkipReason();
      expect(currentTestSkipReason, isNull);
    });

    test('is the reason the test gave markTestSkipped()', () {
      recordSkipReason();
      markTestSkipped('needs a reachable endpoint');
      expect(currentTestSkipReason, 'needs a reachable endpoint');
    });
  });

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
    // "null" (https://github.com/Bdaya-Dev/patrol/issues/77).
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

    // tearDown reads the details right before it reports the test to the
    // native side, so a throw here would skip that report.
    test('survives an error whose toString() throws', () {
      final details = failureDetails(
        passed: false,
        gathered: null,
        recorded: [
          AsyncError(_ThrowingToString(), stackTrace),
          AsyncError(StateError('second'), stackTrace),
        ],
      );

      expect(details, contains('_ThrowingToString'));
      expect(details, contains('second'));
      expect(details, contains('app_test.dart:12:5'));
    });

    test('is null when a failed test recorded no error at all', () {
      expect(
        failureDetails(passed: false, gathered: null, recorded: const []),
        isNull,
      );
    });
  });

  group('failureDetails() size', () {
    test('cuts details longer than 64 KiB and says how much was left out', () {
      final details = failureDetails(
        passed: false,
        gathered: 'x' * (maxFailureDetailsLength + 10),
        recorded: const [],
      )!;

      expect(details, startsWith('x' * maxFailureDetailsLength));
      expect(details, contains('10 more characters left out'));
      expect(details.length, lessThan(maxFailureDetailsLength + 200));
    });

    test('leaves shorter details alone', () {
      expect(truncateFailureDetails('short', maxLength: 10), 'short');
    });

    // '😀' is two UTF-16 code units. With the cap between them, a plain
    // substring keeps a lone high surrogate, which Swift's JSONDecoder rejects.
    test('does not cut a surrogate pair in half at the cap', () {
      final details = '${'x' * 9}😀tail';
      final cut = truncateFailureDetails(details, maxLength: 10);

      expect(cut, startsWith('${'x' * 9}\n'));
      expect(cut, contains('6 more characters left out'));
      for (var i = 0; i < cut.length; i++) {
        final unit = cut.codeUnitAt(i);
        final isHigh = unit >= 0xD800 && unit <= 0xDBFF;
        final nextIsLow =
            i + 1 < cut.length &&
            cut.codeUnitAt(i + 1) >= 0xDC00 &&
            cut.codeUnitAt(i + 1) <= 0xDFFF;
        expect(isHigh && !nextIsLow, isFalse, reason: 'lone surrogate at $i');
      }
    });

    test('keeps a whole surrogate pair that fits under the cap', () {
      final cut = truncateFailureDetails('${'x' * 8}😀tail', maxLength: 10);
      expect(cut, startsWith('${'x' * 8}😀\n'));
    });
  });

  // PatrolBinding's tearDown sends currentTestFailureDetails(). It must read
  // the finishing test's own recorded errors: a timeout only ever lands
  // there. Runs a real package:test test that times out, which never goes
  // through FlutterError.onError, and reads the details in its tearDown, as
  // the binding does.
  test(
    'currentTestFailureDetails() reads the errors the test recorded',
    () async {
      String? details;
      final timingOut = LocalTest(
        'times out',
        Metadata(timeout: const Timeout(Duration(milliseconds: 100))),
        () async {
          addTearDown(() {
            details = currentTestFailureDetails(passed: false, gathered: null);
          });
          await Completer<void>().future;
        },
      );
      final liveTest = timingOut.load(
        Suite(Group.root([timingOut]), SuitePlatform(Runtime.vm)),
      );

      await liveTest.run();

      expect(liveTest.state.result, Result.error);
      expect(details, contains('Test timed out after 0.1 seconds'));
    },
  );
}

class _ThrowingToString {
  @override
  String toString() => throw StateError('toString() failed');
}
