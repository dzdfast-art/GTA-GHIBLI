import unittest

from validate_dependabot_coverage import (
    ecosystem_directory,
    parse_dependabot_entries,
    validate_coverage,
)


class DependabotCoverageTests(unittest.TestCase):
    def setUp(self):
        self.config = """version: 2
updates:
  - package-ecosystem: github-actions
    directory: /
    schedule:
      interval: weekly
  - package-ecosystem: npm
    directory: /src
    schedule:
      interval: weekly
  - package-ecosystem: pip
    directory: /tools/security
    schedule:
      interval: weekly
"""

    def test_manifest_directory_detection(self):
        self.assertEqual(ecosystem_directory("package.json"), ("npm", "/"))
        self.assertEqual(ecosystem_directory("src/package.json"), ("npm", "/src"))
        self.assertEqual(
            ecosystem_directory("tools/security/requirements.txt"),
            ("pip", "/tools/security"),
        )
        self.assertIsNone(ecosystem_directory("README.md"))

    def test_current_manifests_are_covered(self):
        entries = parse_dependabot_entries(self.config)
        manifests = [
            "src/package.json",
            "tools/security/requirements.txt",
        ]
        self.assertEqual(validate_coverage(entries, manifests), [])

    def test_new_manifest_without_entry_fails(self):
        entries = parse_dependabot_entries(self.config)
        manifests = [
            "src/package.json",
            "tools/security/requirements.txt",
            "tools/new-tool/requirements-dev.txt",
        ]
        errors = validate_coverage(entries, manifests)
        self.assertTrue(any("Missing Dependabot entry" in error and "/tools/new-tool" in error
                            for error in errors))

    def test_unused_entry_fails(self):
        entries = parse_dependabot_entries(self.config)
        manifests = ["src/package.json"]
        errors = validate_coverage(entries, manifests)
        self.assertTrue(any("Unused Dependabot entry" in error for error in errors))

    def test_weekly_schedule_is_required(self):
        invalid = self.config.replace("interval: weekly", "interval: daily", 1)
        with self.assertRaisesRegex(ValueError, "weekly schedule"):
            parse_dependabot_entries(invalid)

    def test_duplicate_entries_fail(self):
        invalid = self.config + """  - package-ecosystem: npm
    directory: /src
    schedule:
      interval: weekly
"""
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            parse_dependabot_entries(invalid)


if __name__ == "__main__":
    unittest.main()
