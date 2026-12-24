import 'dart:async';
import 'dart:io' as io;

import 'package:adb_plus/adb.dart';
import 'package:adb_plus/src/internals.dart';
import 'package:test/test.dart';

/// Skips the server and service checks, so only `adb uninstall` is left.
class _ReadyDevice extends AdbInternals {
  const _ReadyDevice({required super.startProcess})
    : super(commandTimeout: const Duration(milliseconds: 50));

  @override
  Duration get installTimeout => const Duration(milliseconds: 50);

  @override
  Future<void> ensureServerRunning() async {}

  @override
  Future<void> ensurePackageServiceRunning({required String? device}) async {}

  @override
  Future<void> ensureActivityServiceRunning({required String? device}) async {}
}

/// A process that never exits until it is killed.
class _HungProcess implements io.Process {
  final _exitCode = Completer<int>();
  bool killed = false;

  @override
  Future<int> get exitCode => _exitCode.future;

  @override
  Stream<List<int>> get stdout => const Stream.empty();

  @override
  Stream<List<int>> get stderr => const Stream.empty();

  @override
  bool kill([io.ProcessSignal signal = io.ProcessSignal.sigterm]) {
    killed = true;
    _exitCode.complete(-1);
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('uninstall kills an adb that never answers', () async {
    final process = _HungProcess();
    final adb = Adb(
      adbInternals: _ReadyDevice(startProcess: (_, _) async => process),
    );

    await expectLater(
      adb.uninstall('com.example.app', device: 'no-such-device'),
      throwsA(
        isA<AdbTimeout>().having(
          (e) => e.message,
          'message',
          contains('uninstall com.example.app'),
        ),
      ),
    );
    expect(process.killed, isTrue);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('install kills an adb that never answers', () async {
    final process = _HungProcess();
    final adb = Adb(
      adbInternals: _ReadyDevice(startProcess: (_, _) async => process),
    );

    await expectLater(
      adb.install('app.apk', device: 'no-such-device'),
      throwsA(
        isA<AdbTimeout>().having(
          (e) => e.message,
          'message',
          contains('install app.apk'),
        ),
      ),
    );
    expect(process.killed, isTrue);
  }, timeout: const Timeout(Duration(seconds: 30)));
}
