"""Tests of check_test_coverage.py. Run with `python3 <this file>`."""

import json
import pathlib
import subprocess
import sys
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).with_name('check_test_coverage.py')


def report(*, success=True, skipped=False, tests=1):
    """The events `--file-reporter json:` writes, reduced to what is read."""
    events = [
        # The hidden entry the runner adds for loading a test file.
        {'type': 'testDone', 'hidden': True, 'skipped': False},
        *[
            {'type': 'testDone', 'hidden': False, 'skipped': skipped}
            for _ in range(tests)
        ],
        {'type': 'done', 'success': success},
    ]
    return ''.join(json.dumps(event) + '\n' for event in events)


class CheckTestCoverageTest(unittest.TestCase):
    def check(self, reports, packages=('a', 'b')):
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            listing = root / 'packages.json'
            listing.write_text(json.dumps([{'name': p} for p in packages]))
            for name, content in reports.items():
                (root / f'{name}.json').write_text(content)
            return subprocess.run(
                [sys.executable, str(SCRIPT), str(listing), str(root)],
                capture_output=True,
                text=True,
            )

    def assert_fails(self, result, message):
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn(message, result.stdout)

    def test_passes_when_every_package_ran_its_tests(self):
        result = self.check({'a': report(), 'b': report()})
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_fails_when_a_package_has_no_report(self):
        self.assert_fails(self.check({'a': report()}), 'b: no test report')

    def test_fails_when_a_run_failed(self):
        result = self.check({'a': report(), 'b': report(success=False)})
        self.assert_fails(result, 'b: the run did not succeed')

    def test_fails_when_a_report_was_cut_off(self):
        cut = report().rsplit('\n', 2)[0]
        result = self.check({'a': report(), 'b': cut})
        self.assert_fails(result, 'b: the run did not succeed')

    def test_fails_when_no_test_ran(self):
        result = self.check({'a': report(), 'b': report(tests=0)})
        self.assert_fails(result, 'b: no test ran')

    def test_fails_when_every_test_was_skipped(self):
        result = self.check({'a': report(), 'b': report(skipped=True)})
        self.assert_fails(result, 'b: no test ran')

    def test_fails_when_melos_lists_no_package(self):
        self.assert_fails(self.check({}, packages=()), 'no package')


if __name__ == '__main__':
    unittest.main()
