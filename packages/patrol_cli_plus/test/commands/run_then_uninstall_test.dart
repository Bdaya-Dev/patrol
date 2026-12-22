// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import 'package:adb_plus/adb.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/commands/test.dart';
import 'package:patrol_cli_plus/src/commands/uninstall_after_run.dart';
import 'package:test/test.dart';

import '../src/mocks.dart';

void main() {
  group('runThenUninstall', () {
    late MockLogger logger;

    setUp(() {
      logger = MockLogger();
    });

    Future<void> uninstallTimesOut() async => throw const AdbTimeout(
      message: 'The package service on emulator-5554 was not ready after 120 s',
    );

    test('keeps a green result when the uninstall fails', () async {
      final passed = await runThenUninstall(
        () async {},
        uninstall: uninstallTimesOut,
        logger: logger,
        failureMessage: 'tests failed',
      );

      expect(passed, isTrue);
      verify(
        () => logger.warn(
          any(that: contains('Could not uninstall the app after the tests')),
        ),
      ).called(1);
      verifyNever(() => logger.err(any()));
    });

    test('keeps a red result when the uninstall fails', () async {
      final passed = await runThenUninstall(
        () async => throw Exception('test failed'),
        uninstall: uninstallTimesOut,
        logger: logger,
        failureMessage: 'tests failed',
      );

      expect(passed, isFalse);
      verify(() => logger.err('tests failed')).called(1);
    });

    test('uninstalls after the tests, also when they fail', () async {
      final calls = <String>[];

      final passed = await runThenUninstall(
        () {
          calls.add('test');
          return Future.error(Exception('test failed'));
        },
        uninstall: () async => calls.add('uninstall'),
        logger: logger,
        failureMessage: 'tests failed',
      );

      expect(passed, isFalse);
      expect(calls, ['test', 'uninstall']);
      verifyNever(() => logger.warn(any()));
    });

    test('passes without an uninstall step', () async {
      final passed = await runThenUninstall(
        () async {},
        uninstall: null,
        logger: logger,
        failureMessage: 'tests failed',
      );

      expect(passed, isTrue);
    });
  });

  group('uninstallAfterRun', () {
    test('keeps the error of a failed run', () async {
      // `patrol develop` rethrows the run's error and uninstalls in a
      // `finally`; an error thrown there would replace the run's error.
      final logger = MockLogger();

      await expectLater(() async {
        try {
          throw StateError('the test failed');
        } finally {
          await uninstallAfterRun(
            () async =>
                throw const AdbTimeout(message: 'not ready after 120 s'),
            logger: logger,
          );
        }
      }(), throwsA(isA<StateError>()));
      verify(() => logger.warn(any(that: contains('not ready')))).called(1);
    });
  });
}
