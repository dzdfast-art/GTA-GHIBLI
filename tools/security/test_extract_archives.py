#!/usr/bin/env python3
"""Regression tests for the safe archive extractor."""
import stat
import tempfile
import unittest
import zipfile
from pathlib import Path

from extract_archives import _extract_zip


class ArchiveExtractionTests(unittest.TestCase):
    def test_extracts_normal_file(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "safe.zip"
            with zipfile.ZipFile(archive, "w") as zf:
                zf.writestr("docs/readme.txt", "safe content")
            output = root / "out"
            _extract_zip(archive, output, [1024])
            self.assertEqual((output / "docs/readme.txt").read_text(), "safe content")

    def test_rejects_parent_traversal(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "traversal.zip"
            with zipfile.ZipFile(archive, "w") as zf:
                zf.writestr("../escape.txt", "must not be written")
            with self.assertRaises(ValueError):
                _extract_zip(archive, root / "out", [1024])
            self.assertFalse((root / "escape.txt").exists())

    def test_rejects_windows_path_separator(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "windows.zip"
            with zipfile.ZipFile(archive, "w") as zf:
                zf.writestr(r"..\\escape.txt", "must not be written")
            with self.assertRaises(ValueError):
                _extract_zip(archive, root / "out", [1024])

    def test_rejects_symlink_entry(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "link.zip"
            info = zipfile.ZipInfo("link")
            info.create_system = 3
            info.external_attr = (stat.S_IFLNK | 0o777) << 16
            with zipfile.ZipFile(archive, "w") as zf:
                zf.writestr(info, "../target")
            with self.assertRaises(ValueError):
                _extract_zip(archive, root / "out", [1024])


if __name__ == "__main__":
    unittest.main(verbosity=2)
