import '../common.dart';

import 'web_example_app.dart';

void main() {
  // The web twin of e2e/runtime_skip_test.dart: a test that starts, then
  // calls markTestSkipped(). CI checks that `patrol_plus test --results-json`
  // and Playwright's JUnit report both report it as skipped
  // (.github/scripts/check_runtime_skip.py).
  patrol('patrol_runtime_skip_probe reports a runtime skip as skipped', (
    $,
  ) async {
    await $.pumpWidgetAndSettle(const WebExampleApp());
    markTestSkipped('patrol_runtime_skip_probe: skipped at runtime on purpose');
  });
}
