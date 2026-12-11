#!/usr/bin/env python3
"""Regression tests for the non-extracting Starter Pack ZIP audit."""
from __future__ import annotations

import subprocess
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
AUDITOR = ROOT / "tools" / "security" / "audit_starter_pack.py"


class StarterPackAuditTests(unittest.TestCase):
    def run_audit(self, members: list[tuple[str, bytes]]) -> subprocess.CompletedProcess[str]:
        with tempfile.TemporaryDirectory(prefix="gta-starter-pack-test-") as temp:
            archive = Path(temp) / "GTA_GHIBLI_Starter_Pack.zip"
            with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED) as zf:
                for name, data in members:
                    zf.writestr(name, data)
            return subprocess.run(
                [sys.executable, str(AUDITOR)],
                cwd=temp,
                text=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                check=False,
                timeout=20,
            )

    def test_minimal_safe_archive_passes(self) -> None:
        result = self.run_audit([("README.md", b"public documentation only\n")])
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("STARTER_PACK_AUDIT=PASS", result.stdout)
        self.assertIn('"method": "in-memory ZIP inspection; no extraction"', result.stdout)

    def test_parent_traversal_path_fails(self) -> None:
        result = self.run_audit([("../outside.txt", b"not safe")])
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("unsafe-path:", result.stdout)

    def test_environment_file_is_flagged(self) -> None:
        result = self.run_audit([(".env.production", b"PUBLIC_URL=https://example.invalid\n")])
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("sensitive-filename:.env.production", result.stdout)

    def test_private_key_marker_is_flagged(self) -> None:
        key_marker = b"-----BEGIN PRIVATE KEY-----\nredacted-test-fixture\n"
        result = self.run_audit([("docs/example.txt", key_marker)])
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("secret-pattern:private-key:docs/example.txt", result.stdout)

    def test_nested_archive_is_flagged_for_separate_review(self) -> None:
        result = self.run_audit([("nested.zip", b"PK\x03\x04placeholder")])
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("nested-archive-requires-independent-review:nested.zip", result.stdout)


if __name__ == "__main__":
    unittest.main(verbosity=2)
