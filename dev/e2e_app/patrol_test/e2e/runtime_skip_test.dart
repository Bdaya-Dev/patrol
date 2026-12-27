import '../common.dart';

void main() {
  // A test that starts, then calls markTestSkipped(). Patrol used to report
  // it as passed on every platform. CI checks that `patrol_plus test
  // --results-json` and the platform's own result (Gradle's JUnit report,
  // the .xcresult bundle) both report it as skipped:
  // .github/scripts/check_runtime_skip.py, which finds it by the
  // patrol_runtime_skip_probe token in its name.
  patrol('patrol_runtime_skip_probe reports a runtime skip as skipped', (
    $,
  ) async {
    await createApp($);
    markTestSkipped('patrol_runtime_skip_probe: skipped at runtime on purpose');
  });
}
