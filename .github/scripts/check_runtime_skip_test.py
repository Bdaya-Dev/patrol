"""Tests of check_runtime_skip.py. Run with `python3 <this file>`."""

import json
import pathlib
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).parent))

import check_runtime_skip as crs  # noqa: E402

SCRIPT = pathlib.Path(__file__).with_name('check_runtime_skip.py')
PROBE_NAME = 'e2e.runtime_skip_test patrol_runtime_skip_probe reports a runtime skip as skipped'


def results(probe_status='skipped', probes=1):
    """What `patrol_plus test --results-json` writes."""
    tests = [{'name': 'e2e.cross_platform_test widget interaction smoke test', 'status': 'passed'}]
    tests += [{'name': PROBE_NAME, 'status': probe_status} for _ in range(probes)]
    return {
        'schema': 'patrol.test_results/1',
        'total': len(tests),
        'passed': sum(t['status'] == 'passed' for t in tests),
        'failed': sum(t['status'] == 'failed' for t in tests),
        'skipped': sum(t['status'] == 'skipped' for t in tests),
        'unfinished': sum(t['status'] == 'unfinished' for t in tests),
        'tests': tests,
    }


def android_junit(skipped=True):
    """Gradle's connected-test JUnit report for PatrolJUnitRunner."""
    probe_body = '<skipped/>' if skipped else ''
    return f"""<?xml version='1.0' encoding='UTF-8' ?>
<testsuite name="pl.leancode.patrol.e2e_app.MainActivityTest" tests="2" failures="0" errors="0" skipped="{int(skipped)}">
  <testcase name="runDartTest[e2e.cross_platform_test widget interaction smoke test]" classname="pl.leancode.patrol.e2e_app.MainActivityTest" time="3.1" />
  <testcase name="runDartTest[{PROBE_NAME}]" classname="pl.leancode.patrol.e2e_app.MainActivityTest" time="0.4">{probe_body}</testcase>
</testsuite>
"""


def xcresult_tests(result='Skipped'):
    """`xcrun xcresulttool get test-results tests`, reduced to what is read."""
    return {
        'testNodes': [{
            'nodeType': 'Test Plan',
            'name': 'RunnerUITests',
            'children': [{
                'nodeType': 'UI test bundle',
                'name': 'RunnerUITests',
                'children': [{
                    'nodeType': 'Test Suite',
                    'name': 'RunnerUITests',
                    'children': [
                        {
                            'nodeType': 'Test Case',
                            'name': 'e2e___cross_platform_test_widget_interaction_smoke_test',
                            'nodeIdentifier': 'RunnerUITests/e2e___cross_platform_test_widget_interaction_smoke_test',
                            'result': 'Passed',
                        },
                        {
                            'nodeType': 'Test Case',
                            'name': 'e2e___runtime_skip_test_patrol_runtime_skip_probe_reports_a_runtime_skip_as_skipped',
                            'nodeIdentifier': 'RunnerUITests/e2e___runtime_skip_test_patrol_runtime_skip_probe_reports_a_runtime_skip_as_skipped',
                            'result': result,
                        },
                    ],
                }],
            }],
        }],
    }


class PatrolResultsTest(unittest.TestCase):
    def test_skipped_probe_passes(self):
        self.assertEqual(crs.check_patrol_results(results()), [])

    def test_probe_reported_as_passed_fails(self):
        errors = crs.check_patrol_results(results('passed'))
        self.assertEqual(len(errors), 1)
        self.assertIn('passed', errors[0])

    def test_missing_probe_fails(self):
        self.assertTrue(crs.check_patrol_results(results(probes=0)))

    def test_probe_counted_twice_fails(self):
        self.assertTrue(crs.check_patrol_results(results(probes=2)))

    def test_wrong_schema_fails(self):
        doc = results()
        doc['schema'] = 'other/1'
        self.assertTrue(crs.check_patrol_results(doc))


class JUnitTest(unittest.TestCase):
    def test_skipped_probe_passes(self):
        self.assertEqual(crs.check_junit([android_junit()]), [])

    def test_probe_without_skipped_fails(self):
        self.assertTrue(crs.check_junit([android_junit(skipped=False)]))

    def test_no_report_fails(self):
        self.assertTrue(crs.check_junit([]))

    def test_playwright_report_passes(self):
        xml = f"""<?xml version="1.0" encoding="UTF-8"?>
<testsuites id="" name="" tests="1" failures="0" skipped="1" errors="0" time="2.0">
<testsuite name="test.spec.ts" timestamp="2026-12-25T00:00:00.000Z" hostname="chromium" tests="1" failures="0" skipped="1" time="1.0" errors="0">
<testcase name="{PROBE_NAME}" classname="test.spec.ts" time="0.5">
<skipped message="patrol_runtime_skip_probe: skipped at runtime on purpose"/>
</testcase>
</testsuite>
</testsuites>
"""
        self.assertEqual(crs.check_junit([xml]), [])


class XcresultTest(unittest.TestCase):
    def test_skipped_probe_passes(self):
        self.assertEqual(crs.check_xcresult(xcresult_tests()), [])

    def test_probe_reported_as_passed_fails(self):
        self.assertTrue(crs.check_xcresult(xcresult_tests('Passed')))


class MainTest(unittest.TestCase):
    def run_script(self, *args):
        return subprocess.run(
            [sys.executable, str(SCRIPT), *args],
            capture_output=True,
            text=True,
        )

    def test_desktop_passes_on_patrol_results_alone_and_writes_json(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            (root / 'results.json').write_text(json.dumps(results()))
            out = root / 'verdict.json'
            proc = self.run_script(
                '--platform', 'linux',
                '--results-json', str(root / 'results.json'),
                '--json-out', str(out),
            )
            self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
            verdict = json.loads(out.read_text())
            self.assertEqual(verdict['result'], 'passed')
            self.assertEqual(verdict['checked'], ['patrol'])

    def test_android_needs_the_junit_report(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            (root / 'results.json').write_text(json.dumps(results()))
            out = root / 'verdict.json'
            proc = self.run_script(
                '--platform', 'android',
                '--results-json', str(root / 'results.json'),
                '--json-out', str(out),
            )
            self.assertEqual(proc.returncode, 64, proc.stdout + proc.stderr)
            self.assertEqual(json.loads(out.read_text())['result'], 'usage_error')

    def test_android_reads_junit_recursively_and_fails_on_a_pass(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            (root / 'results.json').write_text(json.dumps(results()))
            nested = root / 'connected' / 'debug' / 'flavors'
            nested.mkdir(parents=True)
            (nested / 'TEST-emulator.xml').write_text(android_junit(skipped=False))
            out = root / 'verdict.json'
            proc = self.run_script(
                '--platform', 'android',
                '--results-json', str(root / 'results.json'),
                '--junit-dir', str(root / 'connected'),
                '--json-out', str(out),
            )
            self.assertEqual(proc.returncode, 1, proc.stdout + proc.stderr)
            verdict = json.loads(out.read_text())
            self.assertEqual(verdict['result'], 'failed')
            self.assertIn('::error', proc.stdout)

    def test_linux_needs_the_patrol_results(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = pathlib.Path(tmp) / 'verdict.json'
            proc = self.run_script('--platform', 'linux', '--json-out', str(out))
            self.assertEqual(proc.returncode, 64, proc.stdout + proc.stderr)
            self.assertEqual(json.loads(out.read_text())['result'], 'usage_error')

    # The CLI writes no --results-json on macOS, so only the bundle is read.
    def test_macos_needs_only_the_xcresult(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = pathlib.Path(tmp) / 'verdict.json'
            proc = self.run_script('--platform', 'macos', '--json-out', str(out))
            self.assertEqual(proc.returncode, 64, proc.stdout + proc.stderr)
            self.assertIn('--xcresult', json.loads(out.read_text())['errors'][0])

    def test_missing_results_file_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            out = root / 'verdict.json'
            proc = self.run_script(
                '--platform', 'linux',
                '--results-json', str(root / 'none.json'),
                '--json-out', str(out),
            )
            self.assertEqual(proc.returncode, 1, proc.stdout + proc.stderr)
            self.assertEqual(json.loads(out.read_text())['result'], 'failed')


if __name__ == '__main__':
    unittest.main()
