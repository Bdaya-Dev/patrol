import 'dart:async';
import 'dart:io' as io;

import 'package:adb_plus/adb.dart';
import 'package:test/test.dart';

const _commandTimeout = Duration(milliseconds: 50);
const _installTimeout = Duration(seconds: 2);

/// Skips the server and service checks, so only `adb uninstall` is left.
class _ReadyDevice extends AdbInternals {
  const _ReadyDevice({required super.startProcess})
    : super(commandTimeout: _commandTimeout);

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
      adbInternals: _ReadyDevice(startProcess: (_, _) async => process),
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
        startProcess: (_, _) async {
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
      startProcess: (_, _) async =>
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
          startProcess: (_, arguments) async => arguments.first == 'devices'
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
      startProcess: (_, _) async => _HungProcess(id: 999999),
      runTool: (executable, arguments) async =>
          throw io.ProcessException(executable, arguments, 'not found'),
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
      final directory = await io.Directory.systemTemp.createTemp('adb_plus');
      addTearDown(() => directory.delete(recursive: true));
      final pidFile = io.File('${directory.path}/pids');
      final script = io.File('${directory.path}/adb');
      // A stand-in `adb` that starts a child of its own and never exits.
      await script.writeAsString(r'''
sleep 600 &
echo "$$ $!" > "$1"
wait
''');
      final internals = AdbInternals(
        startProcess: (_, arguments) =>
            io.Process.start('sh', [script.path, ...arguments]),
      );
      const limit = Duration(seconds: 2);
      final stopwatch = Stopwatch()..start();

      await expectLater(
        internals.run([pidFile.path], timeout: limit),
        throwsA(isA<AdbCommandTimeout>()),
      );

      expect(stopwatch.elapsed, lessThan(limit + const Duration(seconds: 10)));
      final pids = (await pidFile.readAsString()).trim().split(' ');
      expect(pids, hasLength(2));
      for (final pid in pids) {
        expect(await _isGone(pid), isTrue, reason: 'process $pid still runs');
      }
    },
    testOn: 'posix',
    skip: _hasPs() ? null : '`ps` is not installed, so only adb can be killed',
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
      adbInternals: _ReadyDevice(startProcess: (_, _) async => process),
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

bool _hasPs() {
  try {
    io.Process.runSync('ps', ['-o', 'stat=', '-p', '1']);
    return true;
  } on io.ProcessException {
    return false;
  }
}

/// Whether the process [pid] has ended. A zombie has ended: it only waits to be
/// reaped.
Future<bool> _isGone(String pid) async {
  for (var attempt = 0; attempt < 50; attempt++) {
    final result = await io.Process.run('ps', ['-o', 'stat=', '-p', pid]);
    final state = (result.stdout as String).trim();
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
}) => (_, arguments) async {
  final process = _HungProcess();
  if (answers(arguments)) {
    process.exit(0);
  }
  started['${started.length} ${arguments.join(' ')}'] = process;
  return process;
};
