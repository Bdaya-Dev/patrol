// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:async';

import 'package:adb_plus/adb.dart';
import 'package:adb_plus/src/internals.dart';
import 'package:test/test.dart';

void main() {
  group('waitUntilReady', () {
    test('returns once the check passes', () async {
      var checks = 0;

      await waitUntilReady(
        'The service',
        () async => ++checks == 3,
        timeout: const Duration(seconds: 5),
        interval: Duration.zero,
      );

      expect(checks, 3);
    });

    test('gives up with AdbTimeout when the check never passes', () async {
      await expectLater(
        waitUntilReady(
          'The package service on emulator-5554',
          () async => false,
          timeout: const Duration(milliseconds: 50),
          interval: const Duration(milliseconds: 10),
        ),
        throwsA(
          isA<AdbTimeout>().having(
            (e) => e.message,
            'message',
            contains('The package service on emulator-5554'),
          ),
        ),
      );
    });

    test('starts a new check when one never answers', () async {
      // `adb shell service list` hung once on an API 35 emulator and used up
      // the whole timeout; the next call would have answered.
      var checks = 0;

      await waitUntilReady(
        'The package service',
        () => ++checks == 1 ? Completer<bool>().future : Future.value(true),
        timeout: const Duration(seconds: 2),
        interval: Duration.zero,
        attemptTimeout: const Duration(milliseconds: 20),
      );

      expect(checks, 2);
    });

    test('gives up while a check is still pending', () async {
      await expectLater(
        waitUntilReady(
          'The package service',
          () => Completer<bool>().future,
          timeout: const Duration(milliseconds: 50),
        ),
        throwsA(isA<AdbTimeout>()),
      );
    });
  });

  group('isServiceFound', () {
    test('is true for a registered service', () {
      expect(isServiceFound('Service package: found\n', 'package'), isTrue);
    });

    test('is false for a missing service', () {
      expect(
        isServiceFound('Service package: not found\n', 'package'),
        isFalse,
      );
    });

    test('is false for another service or an adb error', () {
      expect(isServiceFound('Service activity: found\n', 'package'), isFalse);
      expect(
        isServiceFound("error: device 'emulator-5554' not found", 'package'),
        isFalse,
      );
    });
  });
}
