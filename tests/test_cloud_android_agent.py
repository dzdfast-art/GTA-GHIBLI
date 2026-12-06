import importlib.util
import pathlib
import unittest
from unittest.mock import patch

ROOT = pathlib.Path(__file__).resolve().parents[1]
AGENT_PATH = ROOT / "tools" / "cloud_android_agent.py"
SPEC = importlib.util.spec_from_file_location("cloud_android_agent", AGENT_PATH)
agent = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(agent)


class CoordinateMappingTests(unittest.TestCase):
    def test_png_dimensions_reads_full_resolution(self):
        png_header = (
            bytes((137, 80, 78, 71, 13, 10, 26, 10))
            + bytes(4)
            + b"IHDR"
            + (2340).to_bytes(4, "big")
            + (1080).to_bytes(4, "big")
        )
        self.assertEqual(agent.png_dimensions(png_header), (2340, 1080))

    def test_png_dimensions_rejects_invalid_header(self):
        with self.assertRaises(RuntimeError):
            agent.png_dimensions(b"not-a-png-file")

    def test_normalized_coordinates_cover_pixel_edges(self):
        self.assertEqual(agent.normalized_to_pixel(0, 2340), 0)
        self.assertEqual(agent.normalized_to_pixel(1000, 2340), 2339)
        self.assertEqual(agent.normalized_to_pixel(0, 1080), 0)
        self.assertEqual(agent.normalized_to_pixel(1000, 1080), 1079)

    def test_normalized_center_maps_to_actual_screen_center(self):
        self.assertEqual(agent.normalized_to_pixel(500, 2340), 1170)
        self.assertEqual(agent.normalized_to_pixel(500, 1080), 540)

    def test_tap_is_scaled_from_0_to_1000_coordinates(self):
        with patch.object(agent, "adb") as adb_mock:
            keep_running, applied = agent.act(
                {"action": "tap", "x": 723, "y": 481}, 2340, 1080
            )
        self.assertTrue(keep_running)
        adb_mock.assert_called_once_with("shell", "input", "tap", 1691, 519)
        self.assertEqual(applied, {"kind": "tap", "x_px": 1691, "y_px": 519})

    def test_swipe_scales_both_endpoints(self):
        with patch.object(agent, "adb") as adb_mock:
            keep_running, applied = agent.act(
                {"action": "swipe", "x": 500, "y": 500,
                 "x2": 900, "y2": 100, "duration_ms": 700},
                2340, 1080,
            )
        self.assertTrue(keep_running)
        adb_mock.assert_called_once_with(
            "shell", "input", "swipe", 1170, 540, 2105, 108, 700
        )
        self.assertEqual(applied["from_px"], [1170, 540])
        self.assertEqual(applied["to_px"], [2105, 108])

    def test_unknown_action_is_rejected(self):
        with self.assertRaises(RuntimeError):
            agent.act({"action": "shell"}, 2340, 1080)


class CompletionGateTests(unittest.TestCase):
    def test_only_all_pass_is_success(self):
        self.assertEqual(
            agent.determine_overall({name: "PASS" for name in agent.REQUIRED_TESTS}),
            "PASS",
        )

    def test_any_fail_fails_overall(self):
        statuses = {name: "PASS" for name in agent.REQUIRED_TESTS}
        statuses["left"] = "FAIL"
        self.assertEqual(agent.determine_overall(statuses), "FAIL")

    def test_any_unverified_prevents_success(self):
        statuses = {name: "PASS" for name in agent.REQUIRED_TESTS}
        statuses["camera"] = "NOT_VERIFIABLE"
        self.assertEqual(agent.determine_overall(statuses), "NOT_VERIFIABLE")


if __name__ == "__main__":
    unittest.main()
