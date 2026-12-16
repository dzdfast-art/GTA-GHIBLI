#!/usr/bin/env python3
import importlib.util
import unittest
from pathlib import Path

MODULE_PATH = Path(__file__).resolve().parents[1] / "tools" / "gta_ghibli_engine" / "diagnose.py"
SPEC = importlib.util.spec_from_file_location("gta_ghibli_diagnose", MODULE_PATH)
MODULE = importlib.util.module_from_spec(SPEC)
assert SPEC and SPEC.loader
SPEC.loader.exec_module(MODULE)

class LogClassificationTests(unittest.TestCase):
    def test_hwui_egl_success_is_non_fatal(self):
        report = MODULE.classify_log("W HWUI: Failed to initialize 101010-2 format, error = EGL_SUCCESS")
        self.assertEqual(report["status"], "PASS")
        self.assertEqual(report["fatal_findings"], [])
        self.assertEqual(report["non_fatal_findings"][0]["code"], "hwui_egl_success_warning")

    def test_fatal_android_exception_fails(self):
        report = MODULE.classify_log("E AndroidRuntime: FATAL EXCEPTION: main")
        self.assertEqual(report["status"], "FAIL")
        self.assertEqual(report["fatal_findings"][0]["code"], "android_fatal_exception")

    def test_godot_script_error_fails(self):
        report = MODULE.classify_log("SCRIPT ERROR: res://main.gd:12 - Invalid call")
        self.assertEqual(report["status"], "FAIL")
        self.assertEqual(report["fatal_findings"][0]["code"], "godot_script_error")

    def test_shader_compile_failure_fails(self):
        report = MODULE.classify_log("SceneShaderGLES3: Program linking failed")
        self.assertEqual(report["status"], "FAIL")
        self.assertEqual(report["fatal_findings"][0]["code"], "shader_compile_failure")

    def test_firebase_warning_is_non_fatal(self):
        report = MODULE.classify_log("W FirebaseApp: Default FirebaseApp failed to initialize because no default options were found")
        self.assertEqual(report["status"], "PASS")
        self.assertEqual(report["non_fatal_findings"][0]["code"], "firebase_missing_default_options")

if __name__ == "__main__":
    unittest.main(verbosity=2)
