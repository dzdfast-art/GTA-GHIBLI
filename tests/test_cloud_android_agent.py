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

QA_PATH = ROOT / "tools" / "cloud_android_deterministic_qa.py"
QA_SPEC = importlib.util.spec_from_file_location("cloud_android_deterministic_qa", QA_PATH)
qa = importlib.util.module_from_spec(QA_SPEC)
QA_SPEC.loader.exec_module(qa)


def png_bytes(draw_patch=False):
    image = Image.new("RGB", (320, 180), (24, 24, 24))
    if draw_patch:
        ImageDraw.Draw(image).rectangle((80, 50, 240, 140), fill=(220, 180, 90))
    buffer = io.BytesIO()
    image.save(buffer, format="PNG")
    return buffer.getvalue()


class AppProcessTests(unittest.TestCase):
    @staticmethod
    def _ps_result(stdout, returncode=0):
        return type(
            "CompletedProcess",
            (),
            {"stdout": stdout, "returncode": returncode},
        )()

    def test_detects_exact_android_package_process(self):
        output = (
            "USER PID PPID VSZ RSS WCHAN ADDR S NAME\n"
            "u0_a123 12345 1 0 0 0 0 S org.gtaghibli.game\n"
        )
        with patch.object(
            agent.subprocess, "run", return_value=self._ps_result(output)
        ) as run_mock:
            self.assertTrue(agent.app_is_running("org.gtaghibli.game"))
        run_mock.assert_called_once_with(
            [agent.ADB, "shell", "ps", "-A"],
            capture_output=True,
            text=True,
            timeout=10,
            check=False,
        )

    def test_detects_package_scoped_secondary_process(self):
        output = (
            "USER PID PPID VSZ RSS WCHAN ADDR S NAME\n"
            "u0_a123 12345 1 0 0 0 0 S org.gtaghibli.game:remote\n"
        )
        with patch.object(
            agent.subprocess, "run", return_value=self._ps_result(output)
        ):
            self.assertTrue(agent.app_is_running("org.gtaghibli.game"))

    def test_rejects_similarly_prefixed_other_package(self):
        output = (
            "USER PID PPID VSZ RSS WCHAN ADDR S NAME\n"
            "u0_a123 12345 1 0 0 0 0 S org.gtaghibli.game.debug\n"
            "u0_a124 12346 1 0 0 0 0 S org.gtaghibli.game-helper\n"
        )
        with patch.object(
            agent.subprocess, "run", return_value=self._ps_result(output)
        ):
            self.assertFalse(agent.app_is_running("org.gtaghibli.game"))

    def test_returns_false_when_app_process_is_absent(self):
        output = "USER PID PPID VSZ RSS WCHAN ADDR S NAME\n"
        with patch.object(
            agent.subprocess, "run", return_value=self._ps_result(output)
        ):
            self.assertFalse(agent.app_is_running("org.gtaghibli.game"))

    def test_returns_false_when_adb_process_probe_times_out(self):
        with patch.object(
            agent.subprocess,
            "run",
            side_effect=agent.subprocess.TimeoutExpired("adb shell ps -A", 10),
        ):
            self.assertIsNone(agent.app_is_running("org.gtaghibli.game"))


    def test_returns_false_when_adb_process_probe_fails(self):
        result = self._ps_result("", returncode=1)
        with patch.object(agent.subprocess, "run", return_value=result):
            self.assertIsNone(agent.app_is_running("org.gtaghibli.game"))

    def test_returns_false_when_adb_executable_is_missing(self):
        with patch.object(
            agent.subprocess,
            "run",
            side_effect=FileNotFoundError("adb executable not found"),
        ):
            self.assertIsNone(agent.app_is_running("org.gtaghibli.game"))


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

    def test_viewport_fit_transform_accounts_for_letterbox_offsets(self):
        mapping = agent.viewport_fit_transform((1280, 720), (2340, 1080))
        self.assertEqual(mapping["scale"], 1.5)
        self.assertEqual(mapping["offset"], [210.0, 0.0])
        self.assertEqual(
            agent.viewport_to_screen_point((110, 610), (1280, 720), (2340, 1080)),
            [375, 915],
        )

    def test_joystick_direction_gesture_uses_correct_screen_mapping(self):
        gesture = agent.direction_swipe_coordinates(
            "up", (375, 915), (1280, 720), (2340, 1080)
        )
        self.assertEqual(gesture["start_px"], [375, 867])
        self.assertEqual(gesture["end_px"], [375, 837])
        self.assertEqual(gesture["start"], [160.32, 803.52])
        self.assertEqual(gesture["end"], [160.32, 775.72])
        self.assertEqual(agent.normalized_to_pixel(160.32, 2340), 375)
        self.assertEqual(agent.normalized_to_pixel(803.52, 1080), 867)
        self.assertEqual(agent.normalized_to_pixel(775.72, 1080), 837)
        self.assertEqual(
            agent.classify_swipe(
                {"kind": "swipe", "from_px": gesture["start_px"], "to_px": gesture["end_px"]},
                2340, 1080, [375, 915],
            ),
            "up",
        )
        self.assertIsNone(
            agent.classify_swipe(
                {"kind": "swipe", "from_px": [201, 867], "to_px": [201, 837]},
                2340, 1080, [375, 915],
            )
        )

    def test_all_direction_swipes_remain_inside_screen_and_are_classified(self):
        for direction in ("up", "down", "left", "right"):
            gesture = agent.direction_swipe_coordinates(
                direction, (375, 915), (1280, 720), (2340, 1080)
            )
            self.assertEqual(
                agent.classify_swipe(
                    {"kind": "swipe", "from_px": gesture["start_px"], "to_px": gesture["end_px"]},
                    2340, 1080, [375, 915],
                ),
                direction,
            )
            for x, y in (gesture["start_px"], gesture["end_px"]):
                self.assertGreaterEqual(x, 0)
                self.assertLess(x, 2340)
                self.assertGreaterEqual(y, 0)
                self.assertLess(y, 1080)


    def test_unknown_action_is_rejected(self):
        with self.assertRaises(RuntimeError):
            agent.act({"action": "shell"}, 2340, 1080)


class TelemetryTests(unittest.TestCase):
    SAMPLE_LOG = """
GTA_GHIBLI_QA_PLAYER input_x=-1.000 input_y=0.000 pos_x=-0.100 pos_y=0.950 pos_z=0.000 driving=false physics=true source=mobile locked=false tick=8 release_buffer=5
GTA_GHIBLI_QA_PLAYER input_x=-1.000 input_y=0.000 pos_x=-0.350 pos_y=0.950 pos_z=0.000 driving=false physics=true source=mobile locked=false tick=9 release_buffer=4
GTA_GHIBLI_QA_CAMERA yaw=0.00000 pitch=0.00000 source=ready event_id=1
GTA_GHIBLI_QA_CAMERA yaw=0.18000 pitch=0.02000 source=input event_id=2
GTA_GHIBLI_QA_JOYSTICK center_x=110.00 center_y=430.00 viewport_w=1170.00 viewport_h=540.00
GTA_GHIBLI_CINEMATIC_FINISHED
"""

    def test_parser_extracts_player_camera_joystick_and_intro_markers(self):
        telemetry = agent.parse_runtime_telemetry(self.SAMPLE_LOG)
        self.assertEqual(len(telemetry["player_samples"]), 2)
        self.assertEqual(telemetry["player_samples"][-1]["x"], -0.35)
        self.assertEqual(telemetry["player_samples"][-1]["source"], "mobile")
        self.assertTrue(telemetry["player_samples"][-1]["physics"])
        self.assertEqual(telemetry["player_samples"][-1]["physics_tick"], 9)
        self.assertEqual(telemetry["player_samples"][-1]["release_buffer"], 4)
        self.assertEqual(len(telemetry["camera_samples"]), 2)
        self.assertAlmostEqual(telemetry["camera_samples"][-1]["yaw"], 0.18)
        self.assertEqual(telemetry["camera_samples"][-1]["event_id"], 2)
        self.assertEqual(telemetry["joystick"]["center_norm"], [110 / 1170 * 1000, 430 / 540 * 1000])
        self.assertTrue(telemetry["cinematic_finished"])

    def test_deterministic_parser_reads_monotonic_camera_event_id(self):
        telemetry = qa.parse_telemetry(
            "GTA_GHIBLI_QA_CAMERA yaw=-3.14159 pitch=0.00000 "
            "source=ready event_id=7\n"
            "GTA_GHIBLI_QA_CAMERA yaw=2.39826 pitch=0.00000 "
            "source=input event_id=8\n"
        )
        self.assertEqual(telemetry["cameras"][-1]["event_id"], 8)
        changed = qa.camera_input_samples_with_rotation(
            telemetry["cameras"], telemetry["cameras"][0]
        )
        self.assertEqual([sample["event_id"] for sample in changed], [8])

    def test_deterministic_camera_gate_rejects_old_event_id(self):
        baseline = {
            "yaw": -3.14159, "pitch": 0.0,
            "source": "ready", "event_id": 8,
        }
        old_input = {
            "yaw": 2.39826, "pitch": 0.0,
            "source": "input", "event_id": 7,
        }
        self.assertEqual(
            qa.camera_input_samples_with_rotation([old_input], baseline), []
        )

    def test_joystick_swipe_must_start_near_measured_center(self):
        center = [374, 860]
        valid = {"kind": "swipe", "from_px": center, "to_px": [374, 760]}
        invalid = {"kind": "swipe", "from_px": [900, 600], "to_px": [900, 500]}
        self.assertEqual(agent.classify_swipe(valid, 2340, 1080, center), "up")
        self.assertIsNone(agent.classify_swipe(invalid, 2340, 1080, center))

    def test_camera_swipe_requires_far_right_capture_zone(self):
        center = [374, 860]
        outside = {"kind": "swipe", "from_px": [1403, 540], "to_px": [1871, 540]}
        inside = {"kind": "swipe", "from_px": [1919, 540], "to_px": [2246, 540]}
        self.assertIsNone(agent.classify_swipe(outside, 2340, 1080, center))
        self.assertEqual(agent.classify_swipe(inside, 2340, 1080, center), "camera")


class TelemetryCursorTests(unittest.TestCase):
    def test_returns_only_appended_samples(self):
        old = [{"tick": 1}, {"tick": 2}]
        current = old + [{"tick": 3}, {"tick": 4}]
        self.assertEqual(
            agent.telemetry_samples_after(old, current),
            [{"tick": 3}, {"tick": 4}],
        )

    def test_equal_snapshot_has_no_new_samples(self):
        old = [{"tick": 1}, {"tick": 2}]
        self.assertEqual(agent.telemetry_samples_after(old, list(old)), [])

    def test_ring_rotation_uses_longest_overlap(self):
        old = [{"tick": 1}, {"tick": 2}, {"tick": 3}]
        current = [{"tick": 3}, {"tick": 4}, {"tick": 5}]
        self.assertEqual(
            agent.telemetry_samples_after(old, current),
            [{"tick": 4}, {"tick": 5}],
        )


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

    def _movement_case(self, direction, input_x, input_y, end_x, end_z, start, end):
        previous = {
            "applied_action": {"kind": "swipe", "from_px": start, "to_px": end},
            "joystick_center_px": [374, 860],
            "player_sample_count": 1,
            "player_physics_tick": 1,
            "player_position": [0.0, 0.0],
            "camera_yaw": 0.0,
        }
        runtime = {
            "player_samples": [
                {"input_x": 0.0, "input_y": 0.0, "x": 0.0, "z": 0.0,
                 "source": "inputmap", "physics": True, "locked": False,
                 "driving": False, "physics_tick": 1},
                {"input_x": input_x, "input_y": input_y, "x": end_x, "z": end_z,
                 "source": "mobile", "physics": True, "locked": False,
                 "driving": False, "physics_tick": 2},
                {"input_x": 0.0, "input_y": 0.0, "x": end_x, "z": end_z,
                 "source": "inputmap", "physics": True, "locked": False,
                 "driving": False, "physics_tick": 3},
            ],
            "camera_samples": [],
        }
        return agent.verify_pass_claim(
            direction, previous, runtime, 2340, 1080, False, True
        )

    def test_left_pass_requires_left_input_and_actual_displacement(self):
        verified, reason = self._movement_case(
            "left", -1.0, 0.0, -0.35, 0.0, [374, 860], [140, 860]
        )
        self.assertTrue(verified, reason)

    def test_up_pass_requires_up_input_and_actual_displacement(self):
        verified, reason = self._movement_case(
            "up", 0.0, -1.0, 0.0, -0.35, [374, 860], [374, 760]
        )
        self.assertTrue(verified, reason)

    def test_pass_is_rejected_when_player_does_not_move(self):
        verified, reason = self._movement_case(
            "left", -1.0, 0.0, 0.0, 0.0, [374, 860], [140, 860]
        )
        self.assertFalse(verified)
        self.assertIn("displacement", reason)

    def test_left_pass_is_rejected_when_last_gesture_was_right(self):
        previous = {
            "applied_action": {"kind": "swipe", "from_px": [374, 860], "to_px": [608, 860]},
            "joystick_center_px": [374, 860],
            "player_sample_count": 1,
            "player_position": [0.0, 0.0],
            "camera_yaw": 0.0,
        }
        runtime = {"player_samples": [], "camera_samples": []}
        verified, reason = agent.verify_pass_claim(
            "left", previous, runtime, 2340, 1080, False, True
        )
        self.assertFalse(verified)
        self.assertIn("did not start", reason)

    def test_camera_pass_requires_real_rotation_telemetry(self):
        previous = {
            "applied_action": {"kind": "swipe", "from_px": [1919, 540], "to_px": [2246, 540]},
            "joystick_center_px": [374, 860],
            "camera_sample_count": 1,
            "camera_baseline_samples": [
                {"yaw": 0.0, "pitch": 0.0, "source": "ready", "event_id": 1}
            ],
            "camera_yaw": 0.0,
            "camera_pitch": 0.0,
        }
        runtime = {
            "player_samples": [],
            "camera_samples": [
                {"yaw": 0.0, "pitch": 0.0, "source": "ready", "event_id": 1},
                {"yaw": 0.18, "pitch": 0.02, "source": "input", "event_id": 2},
            ],
        }
        verified, reason = agent.verify_pass_claim(
            "camera", previous, runtime, 2340, 1080, False, True
        )
        self.assertTrue(verified, reason)

    def test_camera_pass_survives_logcat_rotation_and_uses_input_event(self):
        previous = {
            "applied_action": {"kind": "swipe", "from_px": [1919, 540], "to_px": [2246, 540]},
            "joystick_center_px": [374, 860],
            # Two baseline camera samples existed before the swipe, but the
            # bounded Android logcat ring rotated and now contains only two
            # records, including the new source=input event.
            "camera_sample_count": 2,
            "camera_baseline_samples": [
                {"yaw": -3.14159, "pitch": 0.0, "source": "ready", "event_id": 10},
                {"yaw": -3.14159, "pitch": 0.0, "source": "ready", "event_id": 11},
            ],
            "camera_yaw": -3.14159,
            "camera_pitch": 0.0,
        }
        runtime = {
            "player_samples": [],
            "camera_samples": [
                {"yaw": -3.14159, "pitch": 0.0, "source": "ready", "event_id": 11},
                {"yaw": 2.39608, "pitch": 0.0, "source": "input", "event_id": 12},
            ],
        }
        verified, reason = agent.verify_pass_claim(
            "camera", previous, runtime, 2340, 1080, False, True
        )
        self.assertTrue(verified, reason)
        self.assertIn("source=input", reason)

    def test_camera_event_id_verifies_new_event_without_list_overlap(self):
        previous = {
            "applied_action": {
                "kind": "swipe", "from_px": [1919, 540], "to_px": [2246, 540]
            },
            "joystick_center_px": [374, 860],
            "camera_yaw": -3.14159,
            "camera_pitch": 0.0,
            "camera_baseline_samples": [
                {"yaw": -3.14159, "pitch": 0.0, "source": "ready", "event_id": 40},
                {"yaw": 2.0, "pitch": 0.0, "source": "input", "event_id": 41},
            ],
        }
        runtime = {
            "player_samples": [],
            "camera_samples": [
                {"yaw": 2.39826, "pitch": 0.0, "source": "input", "event_id": 42},
            ],
        }
        verified, reason = agent.verify_pass_claim(
            "camera", previous, runtime, 2340, 1080, False, True
        )
        self.assertTrue(verified, reason)
        self.assertIn("yaw delta", reason)

    def test_stale_camera_input_from_before_gesture_cannot_verify_new_gesture(self):
        old_ready = {"yaw": 0.2, "pitch": 0.0, "source": "ready", "event_id": 4}
        old_input = {"yaw": 0.8, "pitch": 0.0, "source": "input", "event_id": 5}
        previous = {
            "applied_action": {
                "kind": "swipe",
                "from_px": [1919, 540],
                "to_px": [2246, 540],
            },
            "joystick_center_px": [374, 860],
            "camera_yaw": 0.8,
            "camera_pitch": 0.0,
            "camera_baseline_samples": [old_ready, old_input],
        }
        runtime = {
            "player_samples": [],
            # The current logcat dump contains exactly the same old camera
            # events. No input event was recorded after the new gesture.
            "camera_samples": [old_ready, old_input],
        }
        verified, reason = agent.verify_pass_claim(
            "camera", previous, runtime, 2340, 1080, False, True
        )
        self.assertFalse(verified)
        self.assertIn("No camera input event changed", reason)

    def test_camera_pass_is_rejected_without_rotation(self):
        previous = {
            "applied_action": {"kind": "swipe", "from_px": [1919, 540], "to_px": [2246, 540]},
            "joystick_center_px": [374, 860],
            "camera_sample_count": 1,
            "camera_yaw": 0.0,
            "camera_pitch": 0.0,
        }
        runtime = {
            "player_samples": [],
            "camera_samples": [
                {"yaw": 0.0, "pitch": 0.0, "source": "ready", "event_id": 1},
                {"yaw": 0.0, "pitch": 0.0, "source": "input", "event_id": 2},
            ],
        }
        verified, reason = agent.verify_pass_claim(
            "camera", previous, runtime, 2340, 1080, False, True
        )
        self.assertFalse(verified)
        self.assertIn("No camera input event changed", reason)

    def test_intro_pass_requires_cinematic_completion_marker(self):
        verified, reason = agent.verify_pass_claim(
            "intro", None, {}, 2340, 1080, False, True
        )
        self.assertFalse(verified)
        self.assertIn("marker is absent", reason)
        verified, _ = agent.verify_pass_claim(
            "intro", None, {}, 2340, 1080, True, True
        )
        self.assertTrue(verified)


class ControllerEvidenceTests(unittest.TestCase):
    def test_controller_accepts_only_a_fresh_mobile_physics_proof(self):
        report = {
            "test_status": {name: "NOT_VERIFIABLE" for name in agent.REQUIRED_TESTS},
            "evidence_gates": [],
            "steps": [{
                "step": 1,
                "screen_width": 2340,
                "screen_height": 1080,
                "joystick_center_px": [375, 915],
                "player_physics_tick": 1,
                "player_position": [0.0, 0.0],
                "camera_yaw": 0.0,
                "applied_action": {
                    "kind": "swipe",
                    "from_px": [375, 867],
                    "to_px": [375, 837],
                },
            }],
        }
        runtime = {
            "player_samples": [{
                "input_x": 0.0, "input_y": -1.0,
                "x": 0.0, "y": 0.9, "z": -0.1,
                "source": "mobile", "physics": True,
                "locked": False, "driving": False, "physics_tick": 2,
            }],
            "camera_samples": [],
        }
        events = agent.record_controller_evidence(
            report, runtime, 2340, 1080, False, True, 2
        )
        self.assertEqual(report["test_status"]["up"], "PASS")
        self.assertEqual(report["test_status"]["down"], "NOT_VERIFIABLE")
        self.assertEqual(report["test_status"]["left"], "NOT_VERIFIABLE")
        self.assertTrue(any(e["test"] == "up" and e["accepted"] for e in events))

    def test_adb_unknown_state_does_not_become_a_false_stability_failure(self):
        report = {
            "test_status": {name: "NOT_VERIFIABLE" for name in agent.REQUIRED_TESTS},
            "evidence_gates": [],
            "steps": [],
        }
        events = agent.record_controller_evidence(
            report, {"player_samples": [], "camera_samples": []},
            2340, 1080, False, None, 1,
        )
        self.assertEqual(report["test_status"]["stability"], "NOT_VERIFIABLE")
        self.assertTrue(any(e["test"] == "stability" and not e["accepted"] for e in events))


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
