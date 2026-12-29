import 'dart:async';
import 'dart:io';

/// What a shell reports for a process that SIGTERM ended.
const _sigtermExitCode = 128 + 15;

/// Calls [dispose], which stops the processes the run started, when Patrol gets
/// SIGINT or SIGTERM.
///
/// A Dart program that listens to neither is ended at once, and its child
/// processes keep running: a CI step timeout or `timeout(1)` sends SIGTERM to
/// Patrol alone, so nothing else would stop `flutter run`.
///
/// After SIGINT the run ends by itself. After SIGTERM it has [grace] to do so,
/// and then [exit] is called, because whoever sent SIGTERM wants Patrol gone
/// even if part of the run cannot be interrupted.
///
/// Windows has no SIGTERM to listen to.
List<StreamSubscription<ProcessSignal>> disposeOnSignals({
  required Future<void> Function() dispose,
  required void Function(String) log,
  required void Function(int) exit,
  Stream<ProcessSignal>? sigint,
  Stream<ProcessSignal>? sigterm,
  Duration grace = const Duration(seconds: 15),
}) {
  var disposing = false;
  var terminating = false;

  Future<void> handle(ProcessSignal signal) async {
    log('Caught $signal, exiting...');
    if (signal == ProcessSignal.sigterm && !terminating) {
      terminating = true;
      Timer(grace, () => exit(_sigtermExitCode));
    }
    if (!disposing) {
      disposing = true;
      await dispose();
    }
  }

  final terminations =
      sigterm ?? (Platform.isWindows ? null : ProcessSignal.sigterm.watch());
  return [
    (sigint ?? ProcessSignal.sigint.watch()).listen(handle),
    if (terminations != null) terminations.listen(handle),
  ];
}
