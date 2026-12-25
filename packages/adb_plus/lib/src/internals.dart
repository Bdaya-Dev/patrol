// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:async';
import 'dart:convert';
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
/// [isReady] gets that time limit, so it can stop whatever it started when the
/// limit passes.
Future<void> waitUntilReady(
  String what,
  Future<bool> Function(Duration limit) isReady, {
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
        await isReady(limit).timeout(limit, onTimeout: () => false);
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

/// Starts a process, like [io.Process.start].
typedef ProcessStarter =
    Future<io.Process> Function(String executable, List<String> arguments);

/// This class makes it easy to swap out the implementation of the some ADB
/// commands.
class AdbInternals {
  /// Creates a new [AdbInternals] instance.
  const AdbInternals({
    this.readyTimeout = const Duration(minutes: 2),
    this.attemptTimeout = _attemptTimeout,
    this.commandTimeout = const Duration(minutes: 2),
    this.installTimeout = const Duration(minutes: 10),
    this.startProcess = io.Process.start,
  });

  /// How long to wait for the ADB server or a device service before throwing
  /// [AdbTimeout].
  final Duration readyTimeout;

  /// How long one readiness check may take before it is stopped and retried.
  final Duration attemptTimeout;

  /// How long a command run with [run] may take before it is stopped.
  final Duration commandTimeout;

  /// How long `adb install` may take before it is stopped. It covers copying
  /// the APK to the device and installing it: Android's ddmlib allows 4 minutes
  /// for the install alone, and the rest is for copying a large APK over a slow
  /// connection.
  final Duration installTimeout;

  /// Starts the `adb` processes of the device service checks and of [run].
  final ProcessStarter startProcess;

  /// Runs `adb` with [arguments] and returns its result. Kills it and throws
  /// [AdbTimeout] if it hasn't exited within [timeout], by default
  /// [commandTimeout]. `adb` is started directly, without a shell, so the kill
  /// reaches it.
  ///
  /// With [diagnose], the [AdbTimeout] also says whether `adb` had exited and
  /// what `adb devices -l` reported.
  Future<io.ProcessResult> run(
    List<String> arguments, {
    Duration? timeout,
    bool diagnose = false,
  }) async {
    final limit = timeout ?? commandTimeout;
    final process = await startProcess('adb', arguments);
    // Malformed bytes are replaced rather than thrown: after a timeout these
    // futures are never awaited.
    const decoder = Utf8Decoder(allowMalformed: true);
    final stdout = process.stdout.transform(decoder).join();
    final stderr = process.stderr.transform(decoder).join();
    // One limit covers the exit and the output, because a child of `adb` can
    // hold the pipes open after `adb` itself has exited.
    int? exited;
    final exit = process.exitCode.then((code) => exited = code);
    final finished = (exit, stdout, stderr).wait;
    var timedOut = false;
    int? exitedInTime;
    final (exitCode, out, err) = await finished.timeout(
      limit,
      onTimeout: () {
        timedOut = true;
        // Read before the kill, which makes a running `adb` exit.
        exitedInTime = exited;
        process.kill();
        return (-1, '', '');
      },
    );
    if (timedOut) {
      throw AdbTimeout(
        message:
            '`${['adb', ...arguments].join(' ')}` did not finish within '
            '${limit.inSeconds} s'
            '${diagnose ? await _diagnostics(exitedInTime) : ''}',
      );
    }
    return io.ProcessResult(process.pid, exitCode, out, err);
  }

  Future<String> _diagnostics(int? exitCode) async {
    final state = exitCode == null
        ? 'adb was still running'
        : 'adb had exited with code $exitCode but its output stayed open';
    String devices;
    try {
      final result = await run(['devices', '-l'], timeout: attemptTimeout);
      devices = '${result.stdOut}${result.stdErr}'.trim();
    } on Exception catch (err) {
      devices = 'failed: $err';
    }
    return ' ($state). `adb devices -l`:\n$devices';
  }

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
    // Only finds out whether `adb` can be started at all.
    try {
      await run([], timeout: attemptTimeout);
    } on io.ProcessException catch (err) {
      throw AdbExecutableNotFound(message: err.message);
    }
    await waitUntilReady(
      'The ADB server',
      (limit) async {
        try {
          final result = await run(['start-server'], timeout: limit);
          return !result.stdErr.contains(AdbDaemonNotRunning.trigger);
        } on AdbTimeout {
          // Killed; the next attempt starts a new one.
          return false;
        }
      },
      timeout: readyTimeout,
      attemptTimeout: attemptTimeout,
    );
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
        (limit) => _checkService(name, device: device, limit: limit),
        timeout: readyTimeout,
        attemptTimeout: attemptTimeout,
      );

  /// Runs `adb shell service check <name>` and kills it if it hasn't exited
  /// within [limit]. A hung check left running would outlive the CLI, and a
  /// long wait starts a new one every [attemptTimeout]. `adb` is started
  /// directly, without a shell, so the kill reaches it.
  Future<bool> _checkService(
    String name, {
    required String? device,
    required Duration limit,
  }) async {
    final process = await startProcess('adb', [
      if (device != null) ...['-s', device],
      'shell',
      'service',
      'check',
      name,
    ]);
    // Malformed bytes are replaced rather than thrown: on a check that times
    // out this future is never awaited, and a FormatException from it would
    // be an uncaught error that ends the CLI.
    final stdout = process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .join();
    unawaited(process.stderr.drain<void>());
    var timedOut = false;
    await process.exitCode.timeout(
      limit,
      onTimeout: () {
        timedOut = true;
        process.kill();
        return -1;
      },
    );
    if (timedOut) {
      stdout.ignore();
      return false;
    }
    return isServiceFound(await stdout, name);
  }
}

/// Whether [output] of `service check <name>` reports [name] as registered.
/// It prints `Service <name>: found` or `Service <name>: not found`.
bool isServiceFound(String output, String name) =>
    output.contains('Service $name: found');
