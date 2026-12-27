"""Checks that the example app's runtime-skip probe ended as skipped.

dev/e2e_app has one test per suite (patrol_test/e2e/runtime_skip_test.dart,
patrol_test/web/web_runtime_skip_test.dart) that starts and then calls
markTestSkipped(). Patrol used to report such a test as passed on every
platform. This reads two records of the run and fails unless both say the
probe was skipped:

- patrol's own: the file `patrol_plus test --results-json` writes
  (schema patrol.test_results/1). Not on macOS, where the CLI has no
  summary of its own and does not support the flag;
- the platform's: Gradle's JUnit report on Android, Playwright's JUnit
  report on the web, the .xcresult bundle on iOS and macOS. On linux and
  windows patrol is the runner, so its record is the only one.

The probe is found by the token below in its name, whatever prefix or
separators a platform adds.

Usage:
  check_runtime_skip.py --platform <name> [--results-json <file>]
      [--junit-dir <dir>] [--xcresult <bundle>] [--json-out <file>]

Writes a verdict (schema patrol.runtime_skip_check/1) to --json-out on every
outcome. Exit status: 0 passed, 1 failed, 64 usage error.
"""

import argparse
import json
import pathlib
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

PROBE = 'patrol_runtime_skip_probe'
RESULTS_SCHEMA = 'patrol.test_results/1'
VERDICT_SCHEMA = 'patrol.runtime_skip_check/1'

# What each platform must also show, besides patrol's own record.
NATIVE = {
    'android': 'junit',
    'web': 'junit',
    'ios': 'xcresult',
    'macos': 'xcresult',
    'linux': None,
    'windows': None,
}


def _norm(text):
    return re.sub(r'[^a-z0-9]', '', (text or '').lower())


def _is_probe(*names):
    return any(_norm(PROBE) in _norm(n) for n in names)


def check_patrol_results(doc):
    """Errors in the --results-json document; empty when the probe skipped."""
    if not isinstance(doc, dict) or doc.get('schema') != RESULTS_SCHEMA:
        return [f'the patrol results are not a {RESULTS_SCHEMA} document']
    probes = [t for t in doc.get('tests', []) if _is_probe(t.get('name'))]
    if len(probes) != 1:
        return [f'patrol reported {len(probes)} tests named {PROBE}, expected 1']
    status = probes[0].get('status')
    if status != 'skipped':
        return [f'patrol reported {PROBE} as {status}, expected skipped']
    return []


def check_junit(documents):
    """Errors in the JUnit XML [documents]; empty when the probe skipped."""
    if not documents:
        return ['no JUnit report to read']
    probes = []
    for text in documents:
        root = ET.fromstring(text)
        for case in root.iter('testcase'):
            if _is_probe(case.get('name'), case.get('classname')):
                probes.append(case)
    if len(probes) != 1:
        return [f'the JUnit report has {len(probes)} test cases named {PROBE}, expected 1']
    case = probes[0]
    if case.find('skipped') is None:
        outcome = 'failed' if case.find('failure') is not None or case.find('error') is not None else 'passed'
        return [f'the JUnit report has {PROBE} as {outcome}, expected skipped']
    return []


def _test_cases(nodes):
    for node in nodes:
        if node.get('nodeType') == 'Test Case':
            yield node
        yield from _test_cases(node.get('children', []))


def check_xcresult(tests):
    """Errors in `xcresulttool get test-results tests` output."""
    probes = [
        n for n in _test_cases(tests.get('testNodes', []))
        if _is_probe(n.get('name'), n.get('nodeIdentifier'))
    ]
    if len(probes) != 1:
        return [f'the .xcresult has {len(probes)} test cases named {PROBE}, expected 1']
    result = probes[0].get('result')
    if result != 'Skipped':
        return [f'the .xcresult has {PROBE} as {result}, expected Skipped']
    return []


def _read_xcresult(bundle):
    out = subprocess.run(
        ['xcrun', 'xcresulttool', 'get', 'test-results', 'tests', '--path', bundle],
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    return json.loads(out)


def main(argv):
    parser = argparse.ArgumentParser(add_help=True)
    parser.add_argument('--platform', required=True, choices=sorted(NATIVE))
    parser.add_argument('--results-json')
    parser.add_argument('--junit-dir')
    parser.add_argument('--xcresult')
    parser.add_argument('--json-out')
    args = parser.parse_args(argv)

    def finish(result, errors, checked, code):
        verdict = {
            'schema': VERDICT_SCHEMA,
            'platform': args.platform,
            'result': result,
            'checked': checked,
            'errors': errors,
        }
        if args.json_out:
            pathlib.Path(args.json_out).write_text(json.dumps(verdict, indent=2))
        for error in errors:
            print(f'::error title=runtime skip ({args.platform})::{error}')
        if result == 'passed':
            print(f'{PROBE} is skipped in: {", ".join(checked)}')
        return code

    native = NATIVE[args.platform]
    patrol_record = args.platform != 'macos'
    if patrol_record and not args.results_json:
        return finish('usage_error', [f'{args.platform} needs --results-json'], [], 64)
    if native == 'junit' and not args.junit_dir:
        return finish('usage_error', [f'{args.platform} needs --junit-dir'], [], 64)
    if native == 'xcresult' and not args.xcresult:
        return finish('usage_error', [f'{args.platform} needs --xcresult'], [], 64)

    errors = []
    checked = []
    if patrol_record:
        try:
            doc = json.loads(pathlib.Path(args.results_json).read_text())
            errors += check_patrol_results(doc)
        except (OSError, ValueError) as e:
            errors.append(f'cannot read the patrol results {args.results_json}: {e}')
        checked.append('patrol')

    if native == 'junit':
        files = sorted(pathlib.Path(args.junit_dir).rglob('*.xml'))
        try:
            errors += check_junit([f.read_text(encoding='utf-8') for f in files])
        except (OSError, ET.ParseError) as e:
            errors.append(f'cannot read a JUnit report under {args.junit_dir}: {e}')
        checked.append('junit')
    elif native == 'xcresult':
        try:
            errors += check_xcresult(_read_xcresult(args.xcresult))
        except (OSError, ValueError, subprocess.CalledProcessError) as e:
            errors.append(f'cannot read the .xcresult {args.xcresult}: {e}')
        checked.append('xcresult')

    if errors:
        return finish('failed', errors, checked, 1)
    return finish('passed', [], checked, 0)


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
