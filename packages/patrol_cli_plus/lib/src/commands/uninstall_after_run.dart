// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import 'package:patrol_cli_plus/src/base/logger.dart';

/// Runs [uninstall], the clean-up after `patrol test` or `patrol develop`, and
/// logs a warning instead of throwing when it fails.
///
/// That uninstall only tidies the device: a run with `--uninstall` removes the
/// apps again before it installs them. So its failure must not fail a green
/// run, or replace the error of a failed one.
Future<void> uninstallAfterRun(
  Future<void> Function()? uninstall, {
  required Logger logger,
}) => _uninstallWarningOnError(
  uninstall,
  logger: logger,
  failure: (err) =>
      'Could not uninstall the app after the tests: $err. '
      'This does not change the test result.',
);

/// Runs [uninstall], the removal of a previous install before `patrol test`
/// or `patrol develop` installs the app, and logs a warning instead of
/// throwing when it fails.
///
/// The install that follows replaces the app anyway, so the run goes on. The
/// warning says why the app's old data may still be there, which a silent
/// failure hid.
Future<void> uninstallBeforeRun(
  Future<void> Function()? uninstall, {
  required Logger logger,
}) => _uninstallWarningOnError(
  uninstall,
  logger: logger,
  failure: (err) =>
      'Could not uninstall the app before the tests: $err. '
      'The tests run anyway, on top of the existing install and its data.',
);

Future<void> _uninstallWarningOnError(
  Future<void> Function()? uninstall, {
  required Logger logger,
  required String Function(Object err) failure,
}) async {
  if (uninstall == null) {
    return;
  }
  try {
    await uninstall();
  } catch (err, st) {
    logger
      ..warn(failure(err))
      ..detail('$st');
  }
}
