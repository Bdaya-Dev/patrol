// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:io' as io;

import 'package:adb_plus/src/exceptions.dart';
import 'package:adb_plus/src/extensions.dart';

const _interval = Duration(milliseconds: 100);
const _attemptTimeout = Duration(seconds: 10);

/// Calls [isReady], pausing [interval] between calls, until it returns true.
/// Throws [AdbTimeout] naming [what] once [timeout] has passed, including while
/// a call is still pending.
///
/// A call that hasn't answered after [attemptTimeout] counts as "not ready" and
/// the next call starts, so one hung `adb` call can't use up all of [timeout].
Future<void> waitUntilReady(
  String what,
  Future<bool> Function() isReady, {
  required Duration timeout,
  Duration interval = _interval,
  Duration attemptTimeout = _attemptTimeout,
}) async {
  final stopwatch = Stopwatch()..start();
  while (true) {
    final remaining = timeout - stopwatch.elapsed;
    final limit = remaining < attemptTimeout ? remaining : attemptTimeout;
    final ready =
        remaining > Duration.zero &&
        await isReady().timeout(limit, onTimeout: () => false);
    if (ready) {
      return;
    }
    if (stopwatch.elapsed >= timeout) {
      throw AdbTimeout(
        message: '$what was not ready after ${timeout.inSeconds} s',
      );
    }
    await Future<void>.delayed(interval);
  }
}

/// This class makes it easy to swap out the implementation of the some ADB
/// commands.
class AdbInternals {
  /// Creates a new [AdbInternals] instance.
  const AdbInternals({this.readyTimeout = const Duration(minutes: 2)});

  /// How long to wait for the ADB server or a device service before throwing
  /// [AdbTimeout].
  final Duration readyTimeout;

  /// Calls `adb devices` and returns its stdout.
  Future<String> devices() async {
    final result = await io.Process.run('adb', ['devices'], runInShell: true);

    if (result.stdErr.isNotEmpty) {
      if (result.stdErr.contains(AdbDaemonNotRunning.trigger)) {
        throw AdbDaemonNotRunning(message: result.stdErr);
      }

      throw Exception(result.stdErr);
    }

    return result.stdOut;
  }

  /// Ensures that the ADB server is running.
  Future<void> ensureServerRunning() async {
    try {
      await io.Process.run('adb', []);
    } on io.ProcessException catch (err) {
      throw AdbExecutableNotFound(message: err.message);
    }
    await waitUntilReady('The ADB server', () async {
      final result = await io.Process.run('adb', [
        'start-server',
      ], runInShell: true);
      return !result.stdErr.contains(AdbDaemonNotRunning.trigger);
    }, timeout: readyTimeout);
  }

  /// Ensures that the `activity` service is running on the device.
  Future<void> ensureActivityServiceRunning({required String? device}) =>
      _waitForService('activity', device: device);

  /// Ensures that the `package` service is running on the device.
  Future<void> ensurePackageServiceRunning({required String? device}) =>
      _waitForService('package', device: device);

  // `service check <name>` asks servicemanager about that one service.
  // `service list` also calls into every registered service to read its
  // interface name, so a single service that doesn't answer hangs it.
  Future<void> _waitForService(String name, {required String? device}) =>
      waitUntilReady(
        'The $name service on ${device ?? 'the device'}',
        () async {
          final result = await io.Process.run('adb', [
            if (device != null) ...['-s', device],
            'shell',
            'service',
            'check',
            name,
          ], runInShell: true);
          return isServiceFound(result.stdOut, name);
        },
        timeout: readyTimeout,
      );
}

/// Whether [output] of `service check <name>` reports [name] as registered.
/// It prints `Service <name>: found` or `Service <name>: not found`.
bool isServiceFound(String output, String name) =>
    output.contains('Service $name: found');
