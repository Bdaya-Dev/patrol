// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;

import 'package:adb_plus/src/exceptions.dart';
import 'package:adb_plus/src/extensions.dart';

const _interval = Duration(milliseconds: 100);
const _scanInterval = Duration(milliseconds: 50);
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
    Future<io.Process> Function(
      String executable,
      List<String> arguments, {
      Map<String, String>? environment,
    });

/// Lists the running processes that have [marker] in their environment, without
/// the adb server, or returns null if this system can't tell.
typedef MarkedProcessFinder = Future<List<int>?> Function(String marker);

/// Runs a tool to completion, like [io.Process.run].
typedef ToolRunner =
    Future<io.ProcessResult> Function(
      String executable,
      List<String> arguments,
    );

void _warnOnStderr(String message) => io.stderr.writeln('Warning: $message');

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
    this.runTool = io.Process.run,
    this.findMarked = _findMarkedInProc,
    this.warn = _warnOnStderr,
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

  /// Runs `ps` or `taskkill` to kill what a stopped `adb` had started.
  final ToolRunner runTool;

  /// Finds what a stopped `adb` had started by the mark it inherited.
  final MarkedProcessFinder findMarked;

  /// Reports that only `adb` itself could be killed.
  final void Function(String message) warn;

  static const _mark = 'ADB_PLUS_COMMAND';
  static var _commands = 0;

  /// An environment for one `adb` command. Start the process with it and pass
  /// it to [wait], so that what `adb` started can be found after `adb` exits.
  static Map<String, String> markedEnvironment() => {
    _mark: '${io.pid}-${DateTime.now().microsecondsSinceEpoch}-${_commands++}',
  };

  /// Runs `adb` with [arguments] and returns its result, within the limits of
  /// [wait]. `adb` is started directly, without a shell, so a kill reaches it.
  Future<io.ProcessResult> run(
    List<String> arguments, {
    Duration? timeout,
    bool diagnose = false,
  }) async {
    final environment = markedEnvironment();
    return await wait(
      await startProcess('adb', arguments, environment: environment),
      arguments,
      environment: environment,
      timeout: timeout,
      diagnose: diagnose,
    );
  }

  /// Returns the result of [process], an `adb` started with [arguments] and
  /// without a shell.
  ///
  /// If it hasn't exited and closed its output within [timeout], by default
  /// [commandTimeout], kills it and the processes it started and throws
  /// [AdbCommandTimeout]. With [diagnose], that also carries what
  /// `adb devices -l` reported. [environment] is the [markedEnvironment] the
  /// process was started with.
  Future<io.ProcessResult> wait(
    io.Process process,
    List<String> arguments, {
    Map<String, String>? environment,
    Duration? timeout,
    bool diagnose = false,
  }) async {
    final limit = timeout ?? commandTimeout;
    // Malformed bytes are replaced rather than thrown: after a timeout these
    // futures are never awaited.
    const decoder = Utf8Decoder(allowMalformed: true);
    final stdout = process.stdout.transform(decoder).join();
    final stderr = process.stderr.transform(decoder).join();
    // One limit covers the exit and the output, because a child of `adb` can
    // hold the pipes open after `adb` itself has exited.
    int? exited;
    final exit = process.exitCode.then((code) => exited = code);
    var timedOut = false;
    int? exitedInTime;
    final (exitCode, out, err) = await (exit, stdout, stderr).wait.timeout(
      limit,
      onTimeout: () {
        timedOut = true;
        // Read before the kill, which makes a running `adb` exit.
        exitedInTime = exited;
        return (-1, '', '');
      },
    );
    if (timedOut) {
      final treeKill = await _killTree(
        process,
        marker: environment?[_mark],
        exited: exitedInTime != null,
      );
      throw AdbCommandTimeout(
        arguments: arguments,
        limit: limit,
        exitCode: exitedInTime,
        devices: diagnose ? await _listDevices() : null,
        treeKill: treeKill,
      );
    }
    return io.ProcessResult(process.pid, exitCode, out, err);
  }

  /// Kills [process] and every process it started. Killing only [process] would
  /// leave its children running.
  ///
  /// Where processes can be found by [marker], that reaches them even once
  /// [process] has [exited] and they have a new parent. Elsewhere they are
  /// found below [process]. Returns false, after [warn], if some may still run.
  Future<bool> _killTree(
    io.Process process, {
    required String? marker,
    required bool exited,
  }) async {
    if (marker != null && await findMarked(marker) != null) {
      return await _killMarked(process, marker);
    }
    final pid = process.pid;
    var descendants = const <int>[];
    String? failure;
    // A real child never has an id this low, and everything descends from 1.
    if (exited) {
      failure = '`adb` had already exited';
    } else if (pid > 1) {
      final tool = io.Platform.isWindows ? 'taskkill' : 'ps';
      try {
        if (io.Platform.isWindows) {
          // It also fails when `adb` has already exited, so its code is ignored.
          await runTool(tool, ['/T', '/F', '/PID', '$pid']);
        } else {
          // Listed before the kill: afterwards the children have a new parent.
          final result = await runTool(tool, ['-A', '-o', 'pid=,ppid=']);
          if (result.exitCode == 0) {
            descendants = _descendants(pid, result.stdOut);
          } else {
            failure = '`$tool` exited with code ${result.exitCode}';
          }
        }
      } on io.ProcessException catch (err) {
        failure = '`$tool` could not be run (${err.message})';
      }
    }
    process.kill(io.ProcessSignal.sigkill);
    for (final descendant in descendants) {
      io.Process.killPid(descendant, io.ProcessSignal.sigkill);
    }
    if (failure != null) {
      warn('$failure, so what `adb` started was not killed.');
    }
    return failure == null;
  }

  /// Kills [process] and what carries [marker], until a scan finds nothing.
  Future<bool> _killMarked(io.Process process, String marker) async {
    process.kill(io.ProcessSignal.sigkill);
    // A process can start another between a scan and its kill, and a killed one
    // takes a moment to go.
    for (var scan = 0; scan < 40; scan++) {
      final found = await findMarked(marker) ?? const [];
      if (found.isEmpty) {
        return true;
      }
      for (final id in found) {
        io.Process.killPid(id, io.ProcessSignal.sigkill);
      }
      await Future<void>.delayed(_scanInterval);
    }
    warn('Some processes `adb` started are still running after being killed.');
    return false;
  }

  Future<String> _listDevices() async {
    try {
      final result = await run(['devices', '-l'], timeout: attemptTimeout);
      return '${result.stdOut}${result.stdErr}'.trim();
    } on Exception catch (err) {
      return 'failed: $err';
    }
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

/// Reads each process's environment from `/proc`, so only Linux can tell. A
/// server that `adb` started is left out: other commands use it.
Future<List<int>?> _findMarkedInProc(String marker) async {
  if (!io.Platform.isLinux && !io.Platform.isAndroid) {
    return null;
  }
  final entry = '${AdbInternals._mark}=$marker';
  final found = <int>[];
  await for (final directory in io.Directory('/proc').list()) {
    final id = int.tryParse(directory.path.split('/').last);
    if (id == null) {
      continue;
    }
    try {
      final environment = await io.File(
        '${directory.path}/environ',
      ).readAsBytes();
      if (!String.fromCharCodes(environment).split('\x00').contains(entry)) {
        continue;
      }
      final command = await io.File('${directory.path}/cmdline').readAsBytes();
      final words = String.fromCharCodes(command).split('\x00');
      if (!words.contains('fork-server')) {
        found.add(id);
      }
    } on io.FileSystemException {
      // The process has ended, or belongs to another user.
    }
  }
  return found;
}

/// The ids of the processes below [root], from `ps -o pid=,ppid=` output.
List<int> _descendants(int root, String table) {
  final children = <int, List<int>>{};
  for (final line in const LineSplitter().convert(table)) {
    final ids = line.trim().split(RegExp(r'\s+')).map(int.tryParse).toList();
    if (ids case [final int child, final int parent]) {
      (children[parent] ??= []).add(child);
    }
  }
  final found = <int>[];
  final pending = [root];
  while (pending.isNotEmpty) {
    final next = children[pending.removeLast()] ?? const [];
    found.addAll(next);
    pending.addAll(next);
  }
  return found;
}
