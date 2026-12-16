import unittest

from tools.android_logcat_gate import classify_log


class AndroidLogcatGateTests(unittest.TestCase):
    def test_exact_hwui_egl_success_diagnostic_is_nonfatal(self) -> None:
        report = classify_log(
            "12-16 14:00:00.000 W HWUI: Failed to initialize 101010-2 format, error = EGL_SUCCESS",
            "org.gtaghibli.game",
        )
        self.assertEqual(report["status"], "PASS")
        self.assertEqual(report["fatal_matches"], [])
        self.assertEqual(report["ignored_nonfatal_hwui_egl_success_count"], 1)

    def test_fatal_exception_is_not_hidden_by_hwui_exception(self) -> None:
        report = classify_log(
            "\n".join(
                [
                    "W HWUI: Failed to initialize 101010-2 format, error = EGL_SUCCESS",
                    "E AndroidRuntime: FATAL EXCEPTION: main",
                ]
            ),
            "org.gtaghibli.game",
        )
        self.assertEqual(report["status"], "FAIL")
        self.assertTrue(any(item["category"] == "android_fatal_exception" for item in report["fatal_matches"]))

    def test_godot_script_and_parser_errors_are_fatal(self) -> None:
        report = classify_log(
            "E Godot: SCRIPT ERROR: Invalid call\nE Godot: Parser Error: Unexpected token",
            "org.gtaghibli.game",
        )
        categories = {item["category"] for item in report["fatal_matches"]}
        self.assertEqual(report["status"], "FAIL")
        self.assertIn("godot_script_error", categories)
        self.assertIn("godot_parser_error", categories)

    def test_target_process_death_is_fatal(self) -> None:
        report = classify_log(
            "I ActivityManager: Process org.gtaghibli.game (pid 1234) has died",
            "org.gtaghibli.game",
        )
        self.assertEqual(report["status"], "FAIL")
        self.assertEqual(report["fatal_matches"][0]["category"], "android_process_died")

    def test_other_egl_failure_is_not_suppressed(self) -> None:
        report = classify_log(
            "E HWUI: Failed to create EGL context: EGL_BAD_MATCH",
            "org.gtaghibli.game",
        )
        self.assertEqual(report["status"], "FAIL")
        self.assertEqual(report["fatal_matches"][0]["category"], "egl_hard_failure")


if __name__ == "__main__":
    unittest.main()
