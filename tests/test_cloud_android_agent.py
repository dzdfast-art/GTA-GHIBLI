import importlib.util
import io
import pathlib
import unittest
from unittest.mock import patch

from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parents[1]
AGENT_PATH = ROOT / "tools" / "cloud_android_agent.py"
SPEC = importlib.util.spec_from_file_location("cloud_android_agent", AGENT_PATH)
agent = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(agent)


def png_bytes(draw_patch=False):
    image = Image.new("RGB", (320, 180), (24, 24, 24))
    if draw_patch:
        ImageDraw.Draw(image).rectangle((80, 50, 240, 140), fill=(220, 180, 90))
    buffer = io.BytesIO()
    image.save(buffer, format="PNG")
    return buffer.getvalue()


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


class VisualEvidenceTests(unittest.TestCase):
    def test_identical_screenshots_have_zero_visual_change(self):
        same = png_bytes()
        self.assertEqual(agent.screenshot_change_fraction(same, same), 0.0)

    def test_visible_scene_change_exceeds_threshold(self):
        before = png_bytes()
        after = png_bytes(draw_patch=True)
        self.assertGreater(
            agent.screenshot_change_fraction(before, after),
            agent.MIN_VISUAL_CHANGE_FRACTION,
        )

    def test_left_and_right_gestures_are_classified_from_applied_pixels(self):
        left = {"kind": "swipe", "from_px": [374, 915], "to_px": [140, 915]}
        right = {"kind": "swipe", "from_px": [374, 915], "to_px": [608, 915]}
        self.assertEqual(agent.classify_swipe(left, 2340), "left")
        self.assertEqual(agent.classify_swipe(right, 2340), "right")

    def test_camera_requires_starting_touch_inside_far_right_capture_zone(self):
        rejected = {"kind": "swipe", "from_px": [1403, 540], "to_px": [1871, 540]}
        accepted = {"kind": "swipe", "from_px": [1919, 540], "to_px": [2246, 540]}
        self.assertEqual(agent.classify_swipe(rejected, 2340), "right")
        self.assertEqual(agent.classify_swipe(accepted, 2340), "camera")

    def test_left_pass_is_rejected_when_last_gesture_was_right(self):
        previous = {"applied_action": {
            "kind": "swipe", "from_px": [374, 915], "to_px": [608, 915]
        }}
        verified, reason = agent.verify_pass_claim(
            "left", previous, 0.25, 2340, False, True
        )
        self.assertFalse(verified)
        self.assertIn("not 'left'", reason)

    def test_direction_pass_is_rejected_without_visible_pixel_change(self):
        previous = {"applied_action": {
            "kind": "swipe", "from_px": [374, 915], "to_px": [140, 915]
        }}
        verified, reason = agent.verify_pass_claim(
            "left", previous, 0.0, 2340, False, True
        )
        self.assertFalse(verified)
        self.assertIn("below required", reason)

    def test_camera_pass_is_rejected_for_swipe_outside_camera_zone(self):
        previous = {"applied_action": {
            "kind": "swipe", "from_px": [1403, 540], "to_px": [1871, 540]
        }}
        verified, reason = agent.verify_pass_claim(
            "camera", previous, 0.30, 2340, False, True
        )
        self.assertFalse(verified)
        self.assertIn("far-right", reason)

    def test_intro_pass_requires_cinematic_completion_marker(self):
        verified, reason = agent.verify_pass_claim(
            "intro", None, 0.50, 2340, False, True
        )
        self.assertFalse(verified)
        self.assertIn("marker is absent", reason)
        verified, _ = agent.verify_pass_claim(
            "intro", None, 0.0, 2340, True, True
        )
        self.assertTrue(verified)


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
