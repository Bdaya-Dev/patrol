#!/usr/bin/env python3
"""Checks the web coverage report of dev/e2e_app: check_web_coverage.py LCOV."""

import pathlib
import sys


def read(path):
    """The report as {source: {line: hits}}."""
    records, lines = {}, {}
    for line in pathlib.Path(path).read_text(encoding="utf-8").splitlines():
        if line.startswith("SF:"):
            lines = records.setdefault(line[3:], {})
        elif line.startswith("DA:"):
            number, hits = line[3:].split(",")[:2]
            lines[int(number)] = int(hits)
    return records


def check(records, automator_source):
    """The faults of the report, as messages."""
    faults = [f"not a Dart file: {s}" for s in records if not s.endswith(".dart")]
    for prefix in ("lib/", "../../packages/patrol_plus/lib/"):
        if not any(s.startswith(prefix) for s in records):
            faults.append(f"no file under {prefix}")
    if not any(hits for lines in records.values() for hits in lines.values()):
        faults.append("no line was hit")

    # The Android branch of openPlatformApp cannot run in a browser.
    marker = "androidAppId cannot be null when calling openPlatformApp"
    number = next(n for n, text in enumerate(automator_source, 1) if marker in text)
    source = "../../packages/patrol_plus/lib/src/platform/platform_automator.dart"
    lines = records.get(source, {})
    # The `throw` and its message; a report need not list both.
    hits = [lines[n] for n in (number - 1, number) if n in lines]
    if not hits or any(hits):
        faults.append(f"{source}:{number} never runs on web, reported {hits}")
    return faults


def main(argv):
    root = pathlib.Path(__file__).resolve().parents[2]
    automator = root / "packages/patrol_plus/lib/src/platform/platform_automator.dart"
    faults = check(read(argv[0]), automator.read_text(encoding="utf-8").splitlines())
    for fault in faults:
        print(f"web coverage: {fault}")
    return 1 if faults else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
