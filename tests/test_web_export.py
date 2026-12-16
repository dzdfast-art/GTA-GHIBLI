#!/usr/bin/env python3
import importlib.util
import tempfile
import unittest
from pathlib import Path

MODULE_PATH = Path(__file__).resolve().parents[1] / "tools" / "gta_ghibli_engine" / "verify_web_export.py"
SPEC = importlib.util.spec_from_file_location("gta_ghibli_web_export", MODULE_PATH)
MODULE = importlib.util.module_from_spec(SPEC)
assert SPEC and SPEC.loader
SPEC.loader.exec_module(MODULE)


class WebExportVerificationTests(unittest.TestCase):
    def create_valid_export(self, root: Path) -> None:
        (root / "index.html").write_text(
            '<!doctype html><html><head><title>GTA GHIBLI</title></head>'
            '<body><canvas id="canvas"></canvas><script src="index.js"></script></body></html>',
            encoding="utf-8",
        )
        (root / "index.js").write_text("// Godot Web loader", encoding="utf-8")
        (root / "index.wasm").write_bytes(b"\x00asm\x01\x00\x00\x00" + b"test")
        (root / "index.pck").write_bytes(b"GDPC" + b"test")

    def test_valid_web_export_passes_and_records_hashes(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            self.create_valid_export(root)
            report = MODULE.verify_web_export(root)
            self.assertEqual(report["status"], "PASS")
            self.assertEqual(set(report["files"]), set(MODULE.REQUIRED_FILES))
            self.assertEqual(len(report["files"]["index.wasm"]["sha256"]), 64)

    def test_wrong_project_identity_fails(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            self.create_valid_export(root)
            index = root / "index.html"
            index.write_text(index.read_text().replace("GTA GHIBLI", "Other Game"), encoding="utf-8")
            report = MODULE.verify_web_export(root)
            self.assertEqual(report["status"], "FAIL")
            self.assertTrue(any("Unexpected Web title" in error for error in report["errors"]))

    def test_invalid_wasm_header_fails(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            self.create_valid_export(root)
            (root / "index.wasm").write_bytes(b"not-wasm")
            report = MODULE.verify_web_export(root)
            self.assertEqual(report["status"], "FAIL")
            self.assertTrue(any("WebAssembly binary header" in error for error in report["errors"]))

    def test_missing_pack_file_fails(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            self.create_valid_export(root)
            (root / "index.pck").unlink()
            report = MODULE.verify_web_export(root)
            self.assertEqual(report["status"], "FAIL")
            self.assertTrue(any("index.pck" in error for error in report["errors"]))


if __name__ == "__main__":
    unittest.main(verbosity=2)
