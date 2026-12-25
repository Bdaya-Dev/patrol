#!/usr/bin/env python3
# Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
"""Keeps hand-written "## Unreleased" notes out of released changelogs.

`melos version` prepends the new version's section to CHANGELOG.md and leaves
the rest of the file as it is, so notes written under "## Unreleased" would ship
under that heading, and the Apache notice would no longer be at the top.

    changelog.py fold              fold the notes into the version above them
    changelog.py check [--base R]  fail if any would ship; with --base, a package
                                   whose version differs from R's may have none
"""

import argparse
import re
import subprocess
import sys

UNRELEASED = "## Unreleased"
VERSION_HEADING = re.compile(r"^## \d")
NOTICE_MARKER = "from the original LeanCode Patrol source"


def _misplaced(lines):
    """Indexes of the "## Unreleased" headings that have a version above them."""
    found, below_a_version = [], False
    for index, line in enumerate(lines):
        if VERSION_HEADING.match(line):
            below_a_version = True
        elif below_a_version and line.rstrip() == UNRELEASED:
            found.append(index)
    return found


def fold(text):
    newline = "\r\n" if "\r\n" in text else "\n"
    lines = text.split(newline)

    for index in reversed(_misplaced(lines)):
        # The heading and the blank line after it; the blank line before stays.
        end = index + 2 if lines[index + 1 : index + 2] == [""] else index + 1
        del lines[index:end]

    for index, line in enumerate(lines):
        if NOTICE_MARKER in line and line.startswith("<!--"):
            lines.insert(0, lines.pop(index))
            break

    return newline.join(lines)


def problems(text, released):
    lines = text.splitlines()
    if released:
        found = [i for i, line in enumerate(lines) if line.rstrip() == UNRELEASED]
    else:
        found = _misplaced(lines)
    return [f'line {i + 1}: "{UNRELEASED}" would ship' for i in found]


def _git(*args):
    return subprocess.run(
        ["git", *args], capture_output=True, text=True, encoding="utf-8"
    )


def _changelogs():
    listed = _git("ls-files", "packages/**CHANGELOG.md")
    listed.check_returncode()
    return listed.stdout.split()


def _version(pubspec):
    match = re.search(r"^version:\s*([^\s#]+)", pubspec, re.MULTILINE)
    return match.group(1) if match else None


def _released(changelog, base):
    pubspec = changelog.removesuffix("CHANGELOG.md") + "pubspec.yaml"
    before = _git("show", f"{base}:{pubspec}")
    if before.returncode != 0:
        # A package that does not exist at the base has not been released.
        return False
    with open(pubspec, encoding="utf-8") as file:
        return _version(file.read()) != _version(before.stdout)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("fold")
    commands.add_parser("check").add_argument("--base")
    args = parser.parse_args()

    paths = _changelogs()
    if not paths:
        sys.exit("No packages/**/CHANGELOG.md found; run from the repository root.")
    if args.command == "check" and args.base:
        _git("rev-parse", "--verify", f"{args.base}^{{commit}}").check_returncode()

    failures = 0
    for path in paths:
        with open(path, encoding="utf-8", newline="") as file:
            text = file.read()
        if args.command == "fold":
            folded = fold(text)
            if folded != text:
                with open(path, "w", encoding="utf-8", newline="") as file:
                    file.write(folded)
                print(f"folded {path}")
            continue
        released = bool(args.base) and _released(path, args.base)
        for problem in problems(text, released):
            print(f"{path}: {problem}", file=sys.stderr)
            failures += 1

    if failures:
        sys.exit(1)


if __name__ == "__main__":
    main()
