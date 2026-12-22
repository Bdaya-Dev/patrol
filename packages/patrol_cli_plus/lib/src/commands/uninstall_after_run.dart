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
}) async {
  if (uninstall == null) {
    return;
  }
  try {
    await uninstall();
  } catch (err, st) {
    logger
      ..warn(
        'Could not uninstall the app after the tests: $err. '
        'This does not change the test result.',
      )
      ..detail('$st');
  }
}
