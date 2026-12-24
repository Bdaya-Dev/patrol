"""Fails unless every melos package with a test/ directory ran its tests.

Usage: check_test_coverage.py <melos list json> <reports directory>

The first argument is the output of `melos list --dir-exists=test --json`. For
each package in it, <reports directory>/<package name>.json must be what
`dart test` / `flutter test` wrote with `--file-reporter json:`, from a run that
succeeded and ran at least one test.
"""

import json
import pathlib
import sys


def problem(report):
    """Why [report] does not show a successful test run, or None."""
    if not report.is_file():
        return 'no test report, so no job ran its tests'
    ran = 0
    success = False
    for line in report.read_text(encoding='utf-8').splitlines():
        try:
            event = json.loads(line)
        except ValueError:
            continue
        if not isinstance(event, dict):
            continue
        if event.get('type') == 'testDone':
            if not event.get('hidden') and not event.get('skipped'):
                ran += 1
        elif event.get('type') == 'done':
            success = event.get('success') is True
    if not success:
        return 'the run did not succeed, or its report is incomplete'
    if ran == 0:
        return 'no test ran'
    return None


def main(listing, reports):
    packages = json.loads(pathlib.Path(listing).read_text(encoding='utf-8'))
    if not packages:
        print('::error::melos listed no package with a test/ directory')
        return 1
    failed = False
    for name in sorted(package['name'] for package in packages):
        why = problem(pathlib.Path(reports) / f'{name}.json')
        if why:
            failed = True
            print(f'::error::{name}: {why}')
        else:
            print(f'{name}: ran')
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1], sys.argv[2]))
