/// A stand-in for a `patrol_plus` run, for signals_test.dart: it starts a child
/// process, hands it to a dispose scope and waits for it.
library;

import 'dart:io';

import 'package:dispose_scope/dispose_scope.dart';
import 'package:patrol_cli_plus/src/runner/signals.dart';

Future<void> main() async {
  final scope = DisposeScope();
  final termination = Termination();
  disposeOnSignals(
    dispose: scope.dispose,
    log: (_) {},
    exit: exit,
    termination: termination,
  );

  // Ends by itself should everything else fail.
  final child = await Process.start('sleep', ['60']);
  scope.addDispose(child.kill);
  stdout.writeln('pids $pid ${child.pid}');

  await child.exitCode;
  exit(termination.exitCodeFor(0));
}
