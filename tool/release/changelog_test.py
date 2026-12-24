# Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
"""Tests for changelog.py. Run: python3 tool/release/changelog_test.py"""

import os
import subprocess
import sys
import tempfile
import unittest

import changelog

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "changelog.py")

HEADER = (
    "<!-- Modified by Bdaya-Dev from the original LeanCode Patrol source "
    "(Apache-2.0). See NOTICE.md. -->\n"
)

# What `melos version` leaves behind: its section prepended to the old file.
AFTER_MELOS = (
    "## 5.8.0\n\n - **FEAT**: generated.\n\n"
    + HEADER
    + "## Unreleased\n\n- **BREAKING**: written by hand.\n\n"
    "## 5.7.0\n\n - **FEAT**: older.\n\n"
    "## Unreleased\n\n- written by hand for 5.7.0.\n\n"
    "## 5.6.0\n\n - **FIX**: oldest.\n"
)

FOLDED = (
    HEADER
    + "## 5.8.0\n\n - **FEAT**: generated.\n\n"
    "- **BREAKING**: written by hand.\n\n"
    "## 5.7.0\n\n - **FEAT**: older.\n\n"
    "- written by hand for 5.7.0.\n\n"
    "## 5.6.0\n\n - **FIX**: oldest.\n"
)

PENDING = HEADER + "## Unreleased\n\n- not released yet.\n\n## 5.7.0\n\n - older.\n"


class FoldTest(unittest.TestCase):
    def test_folds_each_section_into_the_version_above_it(self):
        self.assertEqual(changelog.fold(AFTER_MELOS), FOLDED)

    def test_keeps_a_section_that_no_version_has_taken_yet(self):
        self.assertEqual(changelog.fold(PENDING), PENDING)

    def test_is_idempotent(self):
        self.assertEqual(changelog.fold(FOLDED), FOLDED)

    def test_keeps_crlf_line_endings(self):
        self.assertEqual(
            changelog.fold(AFTER_MELOS.replace("\n", "\r\n")),
            FOLDED.replace("\n", "\r\n"),
        )


class ProblemsTest(unittest.TestCase):
    def test_reports_a_section_below_a_version(self):
        self.assertEqual(len(changelog.problems(AFTER_MELOS, released=False)), 2)

    def test_allows_pending_notes_in_a_package_that_is_not_released(self):
        self.assertEqual(changelog.problems(PENDING, released=False), [])

    def test_rejects_pending_notes_in_a_package_that_is_released(self):
        self.assertEqual(len(changelog.problems(PENDING, released=True)), 1)

    def test_accepts_a_folded_changelog(self):
        self.assertEqual(changelog.problems(FOLDED, released=True), [])


class CommandTest(unittest.TestCase):
    """Runs the script in a git repository whose HEAD is the base."""

    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.repo = directory.name
        self.git("init", "-q")

    def git(self, *args):
        subprocess.run(
            ["git", "-c", "user.name=t", "-c", "user.email=t@t", *args],
            cwd=self.repo,
            check=True,
            capture_output=True,
        )

    def write(self, path, text):
        full = os.path.join(self.repo, path)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, "w", encoding="utf-8", newline="") as file:
            file.write(text)

    def package(self, version, changelog_text, name="a"):
        self.write(f"packages/{name}/pubspec.yaml", f"version: {version}\n")
        self.write(f"packages/{name}/CHANGELOG.md", changelog_text)

    def commit(self):
        self.git("add", "-A")
        self.git("commit", "-qm", "base", "--allow-empty")

    def run_script(self, *args):
        return subprocess.run(
            [sys.executable, "-B", SCRIPT, *args],
            cwd=self.repo,
            capture_output=True,
            text=True,
        )

    def test_a_package_whose_version_changed_may_have_no_pending_notes(self):
        self.package("5.7.0", PENDING)
        self.commit()
        self.package("5.8.0", PENDING)

        result = self.run_script("check", "--base", "HEAD")

        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("packages/a/CHANGELOG.md: line 2", result.stderr)

    def test_a_package_whose_version_did_not_change_may_keep_them(self):
        self.package("5.7.0", PENDING)
        self.commit()

        result = self.run_script("check", "--base", "HEAD")

        self.assertEqual(result.returncode, 0, result.stderr)

    def test_a_package_that_is_not_at_the_base_is_not_being_released(self):
        self.commit()
        self.package("5.0.0", PENDING)
        self.git("add", "-A")

        result = self.run_script("check", "--base", "HEAD")

        self.assertEqual(result.returncode, 0, result.stderr)

    def test_an_unknown_base_fails(self):
        self.package("5.7.0", PENDING)
        self.commit()

        result = self.run_script("check", "--base", "no-such-commit")

        self.assertNotEqual(result.returncode, 0)

    def test_check_without_a_base_reports_only_misplaced_notes(self):
        self.package("5.7.0", PENDING)
        self.package("5.8.0", AFTER_MELOS, name="b")
        self.commit()

        result = self.run_script("check")

        self.assertEqual(result.returncode, 1)
        self.assertNotIn("packages/a/", result.stderr)
        self.assertIn("packages/b/", result.stderr)

    def test_fold_rewrites_the_files(self):
        self.package("5.8.0", AFTER_MELOS)
        self.commit()

        self.assertEqual(self.run_script("fold").returncode, 0)

        path = os.path.join(self.repo, "packages/a/CHANGELOG.md")
        with open(path, encoding="utf-8", newline="") as file:
            self.assertEqual(file.read(), FOLDED)

    def test_finding_no_changelog_fails(self):
        self.commit()

        self.assertNotEqual(self.run_script("check").returncode, 0)


if __name__ == "__main__":
    unittest.main()
