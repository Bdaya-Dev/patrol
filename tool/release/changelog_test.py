# Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
"""Tests for changelog.py. Run: python3 tool/release/changelog_test.py"""

import unittest

import changelog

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


if __name__ == "__main__":
    unittest.main()
