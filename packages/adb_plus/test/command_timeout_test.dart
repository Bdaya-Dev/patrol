import 'dart:async';
import 'dart:io' as io;

import 'package:adb_plus/adb.dart';
import 'package:test/test.dart';

const _commandTimeout = Duration(milliseconds: 50);
const _installTimeout = Duration(seconds: 2);

/// Stands for a system whose processes can't be scanned.
Future<List<int>?> _cannotScan(String marker) async => null;

/// Skips the server and service checks, so only `adb uninstall` is left.
class _ReadyDevice extends AdbInternals {
  const _ReadyDevice({required super.startProcess})
    : super(commandTimeout: _commandTimeout, findMarked: _cannotScan);

  @override
  Duration get installTimeout => _installTimeout;

  @override
  Future<void> ensureServerRunning() async {}

  @override
  Future<void> ensurePackageServiceRunning({required String? device}) async {}

  @override
  Future<void> ensureActivityServiceRunning({required String? device}) async {}
}

/// A process that never exits until it is killed.
class _HungProcess implements io.Process {
  _HungProcess({this.id = -1});

  final int id;
  final _exitCode = Completer<int>();
  bool killed = false;

  @override
  Future<int> get exitCode => _exitCode.future;

  void exit(int code) {
    if (!_exitCode.isCompleted) {
      _exitCode.complete(code);
    }
  }

  // -1 by default, so that nothing outside the test can be signalled.
  @override
  int get pid => id;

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
      adbInternals: _ReadyDevice(
        startProcess: (_, _, {environment}) async => process,
      ),
    );

    await expectLater(
      adb.uninstall('com.example.app', device: 'no-such-device'),
      throwsA(
        isA<AdbCommandTimeout>()
            .having((e) => e.arguments, 'arguments', [
              '-s',
              'no-such-device',
              'uninstall',
              'com.example.app',
            ])
            .having((e) => e.limit, 'limit', _commandTimeout),
      ),
    );
    expect(process.killed, isTrue);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('install may take longer than other commands', () async {
    final adb = Adb(
      adbInternals: _ReadyDevice(
        startProcess: (_, _, {environment}) async {
          final process = _HungProcess();
          Timer(_commandTimeout * 4, () => process.exit(0));
          return process;
        },
      ),
    );

    await expectLater(adb.install('app.apk'), completes);
    await expectLater(
      adb.uninstall('com.example.app'),
      throwsA(isA<AdbTimeout>()),
    );
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('run returns the exit code, stdout and stderr of adb', () async {
    final internals = AdbInternals(
      startProcess: (_, _, {environment}) async =>
          _AnsweredProcess('to stdout', error: 'to stderr', code: 7),
    );

    final result = await internals.run(['shell', 'true']);

    expect(result.exitCode, 7);
    expect(result.stdout, 'to stdout');
    expect(result.stderr, 'to stderr');
  });

  group('a timed-out uninstall says', () {
    Future<AdbCommandTimeout> timeoutFor(io.Process hung) async {
      final adb = Adb(
        adbInternals: _ReadyDevice(
          startProcess: (_, arguments, {environment}) async =>
              arguments.first == 'devices'
              ? _AnsweredProcess('emulator-5554 offline')
              : hung,
        ),
      );
      try {
        await adb.uninstall('com.example.app');
      } on AdbCommandTimeout catch (err) {
        return err;
      }
      fail('uninstall did not time out');
    }

    test('that adb was still running, and what adb devices reports', () async {
      final timeout = await timeoutFor(_HungProcess());

      expect(timeout.exitCode, isNull);
      expect(timeout.devices, 'emulator-5554 offline');
    });

    test('that adb had exited but its output stayed open', () async {
      final timeout = await timeoutFor(_OpenPipeProcess());

      expect(timeout.exitCode, 0);
      // What holds the pipes can no longer be found from `adb`.
      expect(timeout.treeKill, isFalse);
    });
  });

  test('a timeout says when only adb could be killed', () async {
    final warnings = <String>[];
    final internals = AdbInternals(
      startProcess: (_, _, {environment}) async => _HungProcess(id: 999999),
      runTool: (executable, arguments) async =>
          throw io.ProcessException(executable, arguments, 'not found'),
      findMarked: _cannotScan,
      warn: warnings.add,
    );
    final tool = io.Platform.isWindows ? 'taskkill' : 'ps';

    await expectLater(
      internals.run(['shell', 'true'], timeout: _commandTimeout),
      throwsA(
        isA<AdbCommandTimeout>().having((e) => e.treeKill, 'treeKill', isFalse),
      ),
    );
    expect(warnings.single, contains('`$tool`'));
  });

  test(
    'run kills a real adb and what it started',
    () async {
      final run = await _runStandIn(r'''
sleep 600 &
echo "$$ $!" > "$1"
wait
''');

      expect(run.timeout.treeKill, isTrue);
      expect(run.pids, hasLength(2));
      for (final pid in run.pids) {
        expect(await _isGone(pid), isTrue, reason: 'process $pid still runs');
      }
    },
    testOn: 'posix',
    timeout: const Timeout(Duration(seconds: 60)),
  );

  test(
    'run kills what a real adb left holding its output when it exited',
    () async {
      final run = await _runStandIn(r'''
sleep 600 &
echo "$!" > "$1"
exit 0
''');

      expect(run.timeout.exitCode, 0);
      expect(run.timeout.treeKill, isTrue);
      expect(await _isGone(run.pids.single), isTrue);
    },
    testOn: 'linux',
    timeout: const Timeout(Duration(seconds: 60)),
  );

  test(
    'run leaves an adb server it started running',
    () async {
      final run = await _runStandIn(r'''
mkfifo "$1.fifo"
sh -c 'read line < "$1"' fork-server "$1.fifo" &
echo "$!" > "$1"
exit 0
''');
      final server = int.parse(run.pids.single);
      addTearDown(() => io.Process.killPid(server, io.ProcessSignal.sigkill));

      expect(
        await io.File('/proc/$server/cmdline').readAsString(),
        contains('fork-server'),
      );
    },
    testOn: 'linux',
    timeout: const Timeout(Duration(seconds: 60)),
  );

  group('ensureServerRunning', () {
    Future<Map<String, _HungProcess>> ensure({
      required bool Function(List<String>) answers,
    }) async {
      final started = <String, _HungProcess>{};
      final internals = AdbInternals(
        readyTimeout: const Duration(milliseconds: 200),
        attemptTimeout: const Duration(milliseconds: 40),
        startProcess: _adbServer(started, answers: answers),
      );
      await expectLater(
        internals.ensureServerRunning(),
        throwsA(isA<AdbTimeout>()),
      );
      return started;
    }

    test('kills an adb probe that never answers', () async {
      final started = await ensure(answers: (_) => false);

      expect(started.keys, ['0 ']);
      expect(started.values.single.killed, isTrue);
    });

    test('kills every start-server attempt it gives up on', () async {
      final started = await ensure(answers: (arguments) => arguments.isEmpty);

      final attempts = started.entries.where(
        (e) => e.key.endsWith('start-server'),
      );
      expect(attempts.length, greaterThan(1));
      // The last attempt's kill can come just after the overall wait gives up.
      // A killed process exits, so wait for that instead of for a duration.
      await Future.wait(attempts.map((e) => e.value.exitCode));
      expect(attempts.map((e) => e.value.killed), everyElement(isTrue));
    });
  });

  test('install kills an adb that never answers', () async {
    final process = _HungProcess();
    final adb = Adb(
      adbInternals: _ReadyDevice(
        startProcess: (_, _, {environment}) async => process,
      ),
    );

    await expectLater(
      adb.install('app.apk', device: 'no-such-device'),
      throwsA(
        isA<AdbCommandTimeout>()
            .having((e) => e.arguments, 'arguments', [
              '-s',
              'no-such-device',
              'install',
              'app.apk',
            ])
            .having((e) => e.limit, 'limit', _installTimeout),
      ),
    );
    expect(process.killed, isTrue);
  }, timeout: const Timeout(Duration(seconds: 30)));
}

/// A process that has already exited, having printed [output].
class _AnsweredProcess extends _HungProcess {
  _AnsweredProcess(this.output, {this.error = '', int code = 0}) {
    exit(code);
  }

  final String output;
  final String error;

  @override
  Stream<List<int>> get stderr => Stream.value(error.codeUnits);

  @override
  Stream<List<int>> get stdout => Stream.value(output.codeUnits);
}

/// A process that exits while something else keeps its stdout open.
class _OpenPipeProcess extends _HungProcess {
  _OpenPipeProcess() {
    exit(0);
  }

  @override
  Stream<List<int>> get stdout => StreamController<List<int>>().stream;

  @override
  bool kill([io.ProcessSignal signal = io.ProcessSignal.sigterm]) => false;
}

/// Runs [script] in place of `adb` through [AdbInternals.run] until it times
/// out. The script gets a file to write process ids to as its argument.
Future<({AdbCommandTimeout timeout, List<String> pids})> _runStandIn(
  String script,
) async {
  final directory = await io.Directory.systemTemp.createTemp('adb_plus');
  addTearDown(() => directory.delete(recursive: true));
  final pidFile = io.File('${directory.path}/pids');
  final adb = io.File('${directory.path}/adb');
  await adb.writeAsString(script);
  final internals = AdbInternals(
    startProcess: (_, arguments, {environment}) => io.Process.start('sh', [
      adb.path,
      ...arguments,
    ], environment: environment),
  );
  const limit = Duration(seconds: 2);
  final stopwatch = Stopwatch()..start();

  try {
    await internals.run([pidFile.path], timeout: limit);
  } on AdbCommandTimeout catch (timeout) {
    expect(stopwatch.elapsed, lessThan(limit + const Duration(seconds: 10)));
    final pids = (await pidFile.readAsString()).trim().split(' ');
    return (timeout: timeout, pids: pids);
  }
  fail('the command did not time out');
}

/// Whether the process [pid] has ended. A zombie has ended: it only waits to be
/// reaped.
Future<bool> _isGone(String pid) async {
  for (var attempt = 0; attempt < 50; attempt++) {
    final String state;
    if (io.Platform.isLinux) {
      final stat = io.File('/proc/$pid/stat');
      // The state follows the command name, which is in parentheses.
      state = stat.existsSync()
          ? (await stat.readAsString()).split(') ').last
          : '';
    } else {
      final result = await io.Process.run('ps', ['-o', 'stat=', '-p', pid]);
      state = (result.stdout as String).trim();
    }
    if (state.isEmpty || state.startsWith('Z')) {
      return true;
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  return false;
}

/// Starts `adb` processes that answer only when [answers] says so.
ProcessStarter _adbServer(
  Map<String, _HungProcess> started, {
  required bool Function(List<String> arguments) answers,
}) => (_, arguments, {environment}) async {
  final process = _HungProcess();
  if (answers(arguments)) {
    process.exit(0);
  }
  started['${started.length} ${arguments.join(' ')}'] = process;
  return process;
};
