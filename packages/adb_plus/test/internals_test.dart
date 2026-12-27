// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;

import 'package:adb_plus/adb.dart';
import 'package:adb_plus/src/internals.dart';
import 'package:test/test.dart';

void main() {
  group('waitUntilReady', () {
    test('returns once the check passes', () async {
      var checks = 0;

      await waitUntilReady(
        'The service',
        (_) async => ++checks == 3,
        timeout: const Duration(seconds: 5),
        interval: Duration.zero,
      );

      expect(checks, 3);
    });

    test('gives up with AdbTimeout when the check never passes', () async {
      await expectLater(
        waitUntilReady(
          'The package service on emulator-5554',
          (_) async => false,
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
        (_) => ++checks == 1 ? Completer<bool>().future : Future.value(true),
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
          (_) => Completer<bool>().future,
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

  group('ensurePackageServiceRunning', () {
    test('kills every check that does not answer in time', () async {
      final started = <_FakeProcess>[];
      final internals = AdbInternals(
        readyTimeout: const Duration(milliseconds: 300),
        attemptTimeout: const Duration(milliseconds: 50),
        startProcess: (executable, arguments, {environment}) async {
          expect(executable, 'adb');
          expect(arguments, [
            '-s',
            'emulator-5554',
            'shell',
            'service',
            'check',
            'package',
          ]);
          final process = _FakeProcess();
          started.add(process);
          return process;
        },
      );

      await expectLater(
        internals.ensurePackageServiceRunning(device: 'emulator-5554'),
        throwsA(isA<AdbTimeout>()),
      );
      // Let the last check's own timeout fire.
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(started.length, greaterThan(1));
      expect(started.where((p) => !p.killed), isEmpty);
    });

    test('returns once a check reports the service', () async {
      var calls = 0;
      final internals = AdbInternals(
        attemptTimeout: const Duration(milliseconds: 50),
        startProcess: (executable, arguments, {environment}) async {
          calls++;
          return calls == 1
              ? _FakeProcess()
              : _FakeProcess.exited('Service package: found\n');
        },
      );

      await internals.ensurePackageServiceRunning(device: null);

      expect(calls, 2);
    });

    // A killed check's output is never read. Bytes that are not UTF-8 must
    // not turn into an uncaught FormatException that ends the CLI.
    test(
      'a hung check printing invalid UTF-8 raises no uncaught error',
      () async {
        final uncaught = <Object>[];
        final internals = AdbInternals(
          readyTimeout: const Duration(milliseconds: 200),
          attemptTimeout: const Duration(milliseconds: 50),
          startProcess: (executable, arguments, {environment}) async =>
              _FakeProcess(output: const [0xFF, 0xFE]),
        );

        Object? thrown;
        await runZonedGuarded(() async {
          try {
            await internals.ensurePackageServiceRunning(device: null);
          } catch (err) {
            thrown = err;
          }
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }, (err, _) => uncaught.add(err));

        expect(thrown, isA<AdbTimeout>());
        expect(uncaught, isEmpty);
      },
    );

    test(
      'a check that reports the service before a bad byte is ready',
      () async {
        final internals = AdbInternals(
          startProcess: (executable, arguments, {environment}) async =>
              _FakeProcess.exitedWithBytes([
                ...utf8.encode('Service package: found'),
                0xFF,
                0x0A,
              ]),
        );

        await internals.ensurePackageServiceRunning(device: null);
      },
    );
  });
}

/// A process that never exits until it is killed, or one that has already
/// exited with the given output.
class _FakeProcess implements io.Process {
  _FakeProcess({List<int>? output}) {
    if (output != null) {
      _stdout.add(output);
    }
  }

  _FakeProcess.exited(String output)
    : this.exitedWithBytes(utf8.encode(output));

  _FakeProcess.exitedWithBytes(List<int> output) {
    _stdout
      ..add(output)
      ..close();
    _stderr.close();
    _exitCode.complete(0);
  }

  final _stdout = StreamController<List<int>>();
  final _stderr = StreamController<List<int>>();
  final _exitCode = Completer<int>();
  bool killed = false;

  @override
  Stream<List<int>> get stdout => _stdout.stream;

  @override
  Stream<List<int>> get stderr => _stderr.stream;

  @override
  Future<int> get exitCode => _exitCode.future;

  @override
  bool kill([io.ProcessSignal signal = io.ProcessSignal.sigterm]) {
    killed = true;
    if (!_exitCode.isCompleted) {
      _stdout.close();
      _stderr.close();
      _exitCode.complete(-15);
    }
    return true;
  }

  @override
  int get pid => 0;

  @override
  io.IOSink get stdin => throw UnimplementedError();
}
