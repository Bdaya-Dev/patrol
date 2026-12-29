import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:patrol_cli_plus/src/runner/signals.dart';
import 'package:test/test.dart';

void main() {
  group('disposeOnSignals()', () {
    late StreamController<ProcessSignal> sigint;
    late StreamController<ProcessSignal> sigterm;
    late int disposals;
    late Completer<int> exited;
    late Termination termination;

    void listen({Future<void> Function()? dispose}) {
      final subscriptions = disposeOnSignals(
        dispose: dispose ?? () async => disposals++,
        log: (_) {},
        exit: exited.complete,
        termination: termination,
        sigint: sigint.stream,
        sigterm: sigterm.stream,
        grace: const Duration(milliseconds: 10),
      );
      addTearDown(() async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
      });
    }

    setUp(() {
      sigint = StreamController<ProcessSignal>();
      sigterm = StreamController<ProcessSignal>();
      disposals = 0;
      exited = Completer<int>();
      termination = Termination();
    });

    test('disposes on SIGINT and leaves the run to end by itself', () async {
      listen();

      sigint.add(ProcessSignal.sigint);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(disposals, 1);
      expect(exited.isCompleted, isFalse);
      expect(termination.exitCodeFor(0), 0);
    });

    test('disposes on SIGTERM, then exits if the run has not ended', () async {
      listen();

      sigterm.add(ProcessSignal.sigterm);

      expect(await exited.future, 143);
      expect(termination.exitCodeFor(0), 143);
      expect(disposals, 1);
    });

    test('exits after SIGTERM even when disposing never ends', () async {
      listen(dispose: () => Completer<void>().future);

      sigterm.add(ProcessSignal.sigterm);

      expect(await exited.future, 143);
    });

    test('disposes only once for repeated signals', () async {
      listen();

      sigint.add(ProcessSignal.sigint);
      sigterm.add(ProcessSignal.sigterm);
      await exited.future;

      expect(disposals, 1);
    });
  });

  test(
    'SIGTERM stops the processes the run started',
    () async {
      final run = await Process.start(Platform.resolvedExecutable, [
        'run',
        'test/src/signal_run.dart',
      ]);
      addTearDown(() => run.kill(ProcessSignal.sigkill));
      final line = await run.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .firstWhere((line) => line.startsWith('pids '));
      // The script's own id, which `dart run` need not share.
      final [script, child] = line.split(' ').skip(1).map(int.parse).toList();
      addTearDown(() => Process.killPid(child, ProcessSignal.sigkill));

      Process.killPid(script);
      // The stand-in's child is killed and it ends by itself, as if it passed.
      expect(await run.exitCode, 143);

      // The child is a zombie for a moment before it is reaped.
      var alive = true;
      for (var i = 0; i < 50 && alive; i++) {
        final ps = await Process.run('ps', ['-o', 'stat=', '-p', '$child']);
        final state = (ps.stdout as String).trim();
        alive = state.isNotEmpty && !state.startsWith('Z');
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(alive, isFalse);
    },
    testOn: '!windows',
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
