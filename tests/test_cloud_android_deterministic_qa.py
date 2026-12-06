import importlib.util
import math
import pathlib
import tempfile
import unittest
from unittest.mock import patch
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "tools" / "cloud_android_deterministic_qa.py"
SPEC = importlib.util.spec_from_file_location("cloud_android_deterministic_qa", SCRIPT)
qa = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(qa)


class AccessibilityNoticeTests(unittest.TestCase):
    def test_extracts_visible_got_it_button_bounds_and_center(self):
        root = ET.fromstring(
            '<hierarchy>'
            '<node text="Viewing full screen" bounds="[400,300][900,700]" />'
            '<node text="Got it" clickable="true" bounds="[640,560][820,640]" />'
            '</hierarchy>'
        )
        notice, button = qa.inspect_android_notice_nodes(list(root.iter("node")))
        self.assertTrue(notice)
        self.assertEqual(button, (730, 600, "[640,560][820,640]"))

    def test_detects_notice_text_without_button(self):
        root = ET.fromstring(
            '<hierarchy><node text="Viewing full screen" bounds="[0,0][500,300]" /></hierarchy>'
        )
        notice, button = qa.inspect_android_notice_nodes(list(root.iter("node")))
        self.assertTrue(notice)
        self.assertIsNone(button)

    def test_notice_absence_is_distinct_from_present_dialog(self):
        root = ET.fromstring(
            '<hierarchy><node text="GTA GHIBLI" bounds="[0,0][100,100]" /></hierarchy>'
        )
        notice, button = qa.inspect_android_notice_nodes(list(root.iter("node")))
        self.assertFalse(notice)
        self.assertIsNone(button)

    def test_case_insensitive_got_it_and_valid_bounds(self):
        root = ET.fromstring(
            '<hierarchy><node text="GOT IT" bounds="[10,20][110,120]" /></hierarchy>'
        )
        _, button = qa.inspect_android_notice_nodes(list(root.iter("node")))
        self.assertEqual(button, (60, 70, "[10,20][110,120]"))

    def test_malformed_bounds_are_not_tapped(self):
        root = ET.fromstring(
            '<hierarchy><node text="Got it" bounds="unknown" /></hierarchy>'
        )
        notice, button = qa.inspect_android_notice_nodes(list(root.iter("node")))
        self.assertTrue(notice)
        self.assertIsNone(button)


    def test_runtime_telemetry_detects_effective_gl_compatibility_renderer(self):
        telemetry = qa.parse_telemetry(
            "GTA_GHIBLI_QA_RENDERER method=gl_compatibility\n"
            "GTA_GHIBLI_QA_PLAYER input_x=0.000 input_y=0.000 "
            "pos_x=1.000 pos_y=0.950 pos_z=2.000\n"
        )
        self.assertEqual(telemetry["renderer"], "gl_compatibility")
        self.assertEqual(telemetry["players"][-1]["x"], 1.0)

    def test_direction_displacement_uses_latest_physics_sample_after_release_buffer(self):
        yaw = -math.pi
        baseline = {"x": 0.0, "z": 0.0}
        cases = [
            ("up", {"input_x": 0.0, "input_y": -0.89, "x": 0.0, "z": 0.0, "physics_tick": 10}),
            ("down", {"input_x": 0.0, "input_y": 0.89, "x": 0.0, "z": 0.0, "physics_tick": 20}),
            ("left", {"input_x": -0.89, "input_y": 0.0, "x": 0.0, "z": 0.0, "physics_tick": 30}),
            ("right", {"input_x": 0.89, "input_y": 0.0, "x": 0.0, "z": 0.0, "physics_tick": 40}),
        ]
        final_positions = {
            "up": {"x": 0.0, "z": 0.18},
            "down": {"x": 0.0, "z": -0.18},
            "left": {"x": 0.18, "z": 0.0},
            "right": {"x": -0.18, "z": 0.0},
        }
        for direction, first_sample in cases:
            with self.subTest(direction=direction):
                last_sample = dict(first_sample)
                last_sample.update(final_positions[direction])
                last_sample["physics_tick"] += 5
                measured = qa.measure_direction_displacement(
                    direction,
                    baseline,
                    [first_sample, last_sample],
                    yaw,
                )
                self.assertIsNotNone(measured)
                self.assertGreaterEqual(measured["distance_along_expected"], 0.17)
                self.assertAlmostEqual(measured["total_horizontal_distance"], 0.18, places=3)
                self.assertEqual(measured["physics_tick"], last_sample["physics_tick"])
                self.assertEqual(measured["direction_samples"], 2)

    def test_direction_displacement_rejects_samples_for_other_direction(self):
        measured = qa.measure_direction_displacement(
            "up",
            {"x": 0.0, "z": 0.0},
            [{"input_x": 0.9, "input_y": 0.0, "x": -0.5, "z": 0.0}],
            -math.pi,
        )
        self.assertIsNone(measured)

    def test_telemetry_cursor_returns_only_new_samples_without_clearing_logcat(self):
        before = {"players": [{"x": 1.0}, {"x": 2.0}]}
        current = {"players": [{"x": 1.0}, {"x": 2.0}, {"x": 3.0}]}
        self.assertEqual(
            qa.telemetry_samples_after(before, current, "players"),
            [{"x": 3.0}],
        )

    def test_telemetry_cursor_handles_equal_length_rotated_buffer(self):
        before = {"players": [{"x": 1.0}, {"x": 2.0}, {"x": 3.0}]}
        current = {"players": [{"x": 3.0}, {"x": 4.0}, {"x": 5.0}]}
        self.assertEqual(
            qa.telemetry_samples_after(before, current, "players"),
            [{"x": 4.0}, {"x": 5.0}],
        )

    def test_telemetry_cursor_recovers_when_android_ring_buffer_rotates(self):
        before = {"players": [{"x": 1.0}, {"x": 2.0}, {"x": 3.0}]}
        current = {"players": [{"x": 4.0}, {"x": 5.0}]}
        self.assertEqual(
            qa.telemetry_samples_after(before, current, "players"),
            [{"x": 4.0}, {"x": 5.0}],
        )

    def test_camera_qa_accepts_changed_input_event_after_logcat_rotation(self):
        baseline = {
            "yaw": -3.14159, "pitch": 0.0, "source": "ready", "event_id": 10
        }
        before = {"cameras": [baseline]}
        # Simulate a rotated logcat ring: the baseline record is gone and only
        # the new camera event remains in the current dump.
        current = {
            "cameras": [
                {"yaw": 2.39484, "pitch": 0.0, "source": "input", "event_id": 11},
            ]
        }
        changed = qa.camera_input_samples_with_rotation(
            current["cameras"], baseline
        )
        self.assertEqual(len(changed), 1)
        yaw_delta = abs(
            (changed[0]["yaw"] - baseline["yaw"] + math.pi) % (2.0 * math.pi) - math.pi
        )
        self.assertAlmostEqual(yaw_delta, 0.74675, places=4)

    def test_camera_qa_rejects_unchanged_input_event(self):
        baseline = {
            "yaw": -3.14159, "pitch": 0.0, "source": "ready", "event_id": 10
        }
        samples = [
            {"yaw": -3.14159, "pitch": 0.0, "source": "input", "event_id": 11}
        ]
        self.assertEqual(qa.camera_input_samples_with_rotation(samples, baseline), [])

    def test_camera_qa_requires_an_actual_input_source_event(self):
        baseline = {
            "yaw": -3.14159, "pitch": 0.0, "source": "ready", "event_id": 10
        }
        samples = [
            {"yaw": 2.39484, "pitch": 0.0, "source": "ready", "event_id": 11}
        ]
        self.assertEqual(qa.camera_input_samples_with_rotation(samples, baseline), [])

    def test_player_telemetry_records_release_buffer_ticks(self):
        telemetry = qa.parse_telemetry(
            "GTA_GHIBLI_QA_PLAYER input_x=0.000 input_y=-0.900 "
            "pos_x=1.000 pos_y=0.950 pos_z=-2.000 driving=false physics=true "
            "source=mobile locked=false tick=82 release_buffer=6\\n"
        )
        self.assertEqual(telemetry["players"][0]["release_buffer"], 6)

    def test_player_telemetry_records_physics_ticks_and_movement_lock(self):
        telemetry = qa.parse_telemetry(
            "GTA_GHIBLI_QA_PLAYER input_x=0.000 input_y=0.000 "
            "pos_x=1.000 pos_y=0.950 pos_z=2.000 "
            "driving=false physics=true source=inputmap locked=true tick=81\\n"
        )
        self.assertEqual(telemetry["players"][0]["physics_tick"], 81)
        self.assertTrue(telemetry["players"][0]["locked"])

    def test_player_telemetry_records_direct_mobile_input_source(self):
        telemetry = qa.parse_telemetry(
            "GTA_GHIBLI_QA_PLAYER input_x=0.000 input_y=-0.900 "
            "pos_x=1.200 pos_y=0.950 pos_z=-2.400 "
            "driving=false physics=true source=mobile\\n"
        )
        self.assertEqual(len(telemetry["players"]), 1)
        self.assertEqual(telemetry["players"][0]["source"], "mobile")
        self.assertTrue(telemetry["players"][0]["physics"])

    def test_runtime_telemetry_does_not_assume_renderer_when_marker_missing(self):
        telemetry = qa.parse_telemetry("GTA GHIBLI startup without renderer marker")
        self.assertIsNone(telemetry["renderer"])

    def test_maps_joystick_coordinates_with_horizontal_letterboxing(self):
        viewport = (1280.0, 720.0)
        screen = (2340, 1080)
        mapping = qa.viewport_fit_transform(viewport, screen)
        self.assertAlmostEqual(mapping["scale"], 1.5)
        self.assertAlmostEqual(mapping["offset"][0], 210.0)
        self.assertAlmostEqual(mapping["offset"][1], 0.0)
        # Measured joystick center from the cloud build: (110, 610) viewport px.
        self.assertEqual(
            qa.viewport_to_screen_point((110.0, 610.0), viewport, screen),
            [375, 915],
        )

    def test_maps_joystick_coordinates_with_vertical_letterboxing(self):
        viewport = (1280.0, 720.0)
        screen = (1080, 2340)
        mapping = qa.viewport_fit_transform(viewport, screen)
        self.assertAlmostEqual(mapping["scale"], 1080.0 / 1280.0)
        self.assertAlmostEqual(mapping["offset"][0], 0.0)
        self.assertGreater(mapping["offset"][1], 0.0)
        point = qa.viewport_to_screen_point((640.0, 360.0), viewport, screen)
        self.assertEqual(point[0], 540)
        self.assertEqual(point[1], 1170)

    def test_no_letterbox_when_aspect_ratios_match(self):
        self.assertEqual(
            qa.viewport_to_screen_point((640.0, 360.0), (1280.0, 720.0), (1920, 1080)),
            [960, 540],
        )

    def test_dump_hierarchy_streams_fresh_xml_without_adb_pull(self):
        xml = (
            b'<hierarchy><node text="Got it" '
            b'bounds="[10,20][110,120]" /></hierarchy>'
        )
        completed = qa.subprocess.CompletedProcess(
            args=["adb", "exec-out"], returncode=0, stdout=xml, stderr=b""
        )
        with tempfile.TemporaryDirectory() as temporary:
            with patch.object(qa.subprocess, "run", return_value=completed) as run_mock:
                nodes, error = qa.dump_android_window_hierarchy(pathlib.Path(temporary), 7)
                self.assertIsNone(error)
                self.assertEqual(len(nodes), 1)
                self.assertEqual(nodes[0].attrib["text"], "Got it")
                self.assertEqual(
                    (pathlib.Path(temporary) / "android-window-7.xml").read_bytes(),
                    xml,
                )
                command = run_mock.call_args.args[0]
                self.assertEqual(command[:3], [qa.ADB, "exec-out", "sh"])
                self.assertIn("uiautomator dump --compressed", command[4])
                self.assertIn("cat /sdcard/cloud-qa-window-7.xml", command[4])
                self.assertNotIn("adb pull", command[4])

    def test_dump_hierarchy_retries_transient_uiautomator_failure(self):
        xml = b'<hierarchy><node text="GTA GHIBLI" /></hierarchy>'
        failed = qa.subprocess.CompletedProcess(
            args=["adb", "exec-out"], returncode=1, stdout=b"",
            stderr=b"uiautomator is waiting for the window to become idle",
        )
        succeeded = qa.subprocess.CompletedProcess(
            args=["adb", "exec-out"], returncode=0, stdout=xml, stderr=b""
        )
        with tempfile.TemporaryDirectory() as temporary:
            with patch.object(
                qa.subprocess, "run", side_effect=[failed, succeeded]
            ) as run_mock, patch.object(qa.time, "sleep") as sleep_mock:
                nodes, error = qa.dump_android_window_hierarchy(pathlib.Path(temporary), 2)
        self.assertIsNone(error)
        self.assertEqual(len(nodes), 1)
        self.assertEqual(run_mock.call_count, 2)
        sleep_mock.assert_called_once_with(0.4)

    def test_dump_hierarchy_rejects_invalid_xml_after_bounded_retries(self):
        invalid = qa.subprocess.CompletedProcess(
            args=["adb", "exec-out"], returncode=0, stdout=b"not xml", stderr=b""
        )
        with tempfile.TemporaryDirectory() as temporary:
            with patch.object(
                qa.subprocess, "run", return_value=invalid
            ) as run_mock, patch.object(qa.time, "sleep"):
                nodes, error = qa.dump_android_window_hierarchy(pathlib.Path(temporary), 3)
        self.assertIsNone(nodes)
        self.assertIn("after 3 attempts", error)
        self.assertEqual(run_mock.call_count, 3)

    @patch.object(qa.time, "sleep")
    @patch.object(qa, "adb")
    @patch.object(qa, "dump_android_window_hierarchy")
    def test_notice_tap_uses_observed_bounds_then_rechecks(self, dump, adb_mock, _sleep):
        present = ET.fromstring(
            '<hierarchy><node text="Viewing full screen" />'
            '<node text="Got it" bounds="[10,20][110,120]" /></hierarchy>'
        )
        absent = ET.fromstring(
            '<hierarchy><node text="GTA GHIBLI" bounds="[0,0][100,100]" /></hierarchy>'
        )
        dump.side_effect = [
            (list(present.iter("node")), None),
            (list(absent.iter("node")), None),
        ]

        passed, evidence = qa.dismiss_android_fullscreen_notice(pathlib.Path("."), (1080, 2340))

        self.assertTrue(passed)
        adb_mock.assert_called_once_with("shell", "input", "tap", 60, 70)
        self.assertEqual(evidence["method"], "dismissed_accessibility_bounds")
        self.assertFalse(evidence.get("remaining_notice", False))

    @patch.object(qa.time, "sleep")
    @patch.object(qa, "adb")
    @patch.object(qa, "dump_android_window_hierarchy")
    def test_missing_accessible_button_fails_without_guessing_a_tap(self, dump, adb_mock, _sleep):
        notice_without_button = ET.fromstring(
            '<hierarchy><node text="Viewing full screen" bounds="[0,0][500,300]" /></hierarchy>'
        )
        nodes = list(notice_without_button.iter("node"))
        dump.side_effect = [(nodes, None), (nodes, None), (nodes, None)]

        passed, evidence = qa.dismiss_android_fullscreen_notice(pathlib.Path("."), (1080, 2340))

        self.assertFalse(passed)
        adb_mock.assert_not_called()
        self.assertTrue(evidence["remaining_notice"])
        self.assertEqual(evidence["method"], "accessibility_bounds_only")


class JoystickDiagnosticsTests(unittest.TestCase):
    def test_parser_collects_root_raw_touch_trace(self):
        telemetry = qa.parse_telemetry(
            "GTA_GHIBLI_QA_RAW_TOUCH kind=down index=0 x=375.00 y=915.00 canceled=false\\n"
            "GTA_GHIBLI_QA_JOYSTICK_EVENT kind=probe-down index=0 "
            "screen_x=375.00 screen_y=915.00 local_x=88.00 local_y=88.00 "
            "width=176.00 height=176.00 inside=true captured_index=-1\\n"
        )
        self.assertEqual(len(telemetry["raw_screen_events"]), 1)
        self.assertIn("x=375.00", telemetry["raw_screen_events"][0])
        self.assertEqual(len(telemetry["joystick_touch_events"]), 1)
        self.assertIn("inside=true", telemetry["joystick_touch_events"][0])

    def test_parser_collects_received_touch_and_vector_action_trace(self):
        telemetry = qa.parse_telemetry(
            "GTA_GHIBLI_QA_JOYSTICK_EVENT kind=down index=0 "
            "screen_x=375.00 screen_y=915.00 local_x=88.00 local_y=88.00 "
            "width=176.00 height=176.00 inside=true\n"
            "GTA_GHIBLI_QA_JOYSTICK_EVENT kind=drag index=0 "
            "screen_x=375.00 screen_y=818.00 local_x=88.00 local_y=23.00 "
            "vector_x=0.000 vector_y=-1.000\n"
            "GTA_GHIBLI_QA_JOYSTICK_ACTIONS x=0.000 y=-1.000 "
            "up=true down=false left=false right=false\n"
        )
        self.assertEqual(len(telemetry["joystick_touch_events"]), 2)
        self.assertIn("inside=true", telemetry["joystick_touch_events"][0])
        self.assertIn("vector_y=-1.000", telemetry["joystick_touch_events"][1])
        self.assertEqual(len(telemetry["joystick_action_events"]), 1)
        self.assertIn("up=true", telemetry["joystick_action_events"][0])


class GameplayMathTests(unittest.TestCase):
    def test_player_telemetry_records_driving_and_physics_flags(self):
        telemetry = qa.parse_telemetry(
            "GTA_GHIBLI_QA_PLAYER input_x=0.000 input_y=-1.000 "
            "pos_x=1.000 pos_y=0.950 pos_z=2.000 driving=false physics=true\\n"
            "GTA_GHIBLI_QA_PLAYER input_x=0.000 input_y=0.000 "
            "pos_x=1.000 pos_y=0.950 pos_z=2.000 driving=true physics=true\\n"
        )
        self.assertEqual(len(telemetry["players"]), 2)
        self.assertFalse(telemetry["players"][0]["driving"])
        self.assertTrue(telemetry["players"][0]["physics"])
        self.assertTrue(telemetry["players"][1]["driving"])


    def test_world_direction_respects_camera_yaw(self):
        forward_x, forward_z = qa.expected_world_direction(0.0, 0.0, -1.0)
        self.assertAlmostEqual(forward_x, 0.0, places=6)
        self.assertAlmostEqual(forward_z, -1.0, places=6)

        right_x, right_z = qa.expected_world_direction(0.0, 1.0, 0.0)
        self.assertAlmostEqual(right_x, 1.0, places=6)
        self.assertAlmostEqual(right_z, 0.0, places=6)

    def test_world_direction_rotates_with_camera_yaw(self):
        forward_x, forward_z = qa.expected_world_direction(1.57079632679, 0.0, -1.0)
        self.assertAlmostEqual(forward_x, -1.0, places=5)
        self.assertAlmostEqual(forward_z, 0.0, places=5)

    def test_android_direction_swipes_start_active_inside_joystick_circle(self):
        center = (375, 915)
        viewport = (1280.0, 720.0)
        screen = (2340, 1080)
        mapping = qa.viewport_fit_transform(viewport, screen)
        scale = mapping["scale"]

        for direction, (input_x, input_y) in qa.DIRECTIONS.items():
            with self.subTest(direction=direction):
                points = qa.direction_swipe_points(direction, center, viewport, screen)
                start_dx = (points["start_px"][0] - center[0]) / scale
                start_dy = (points["start_px"][1] - center[1]) / scale
                end_dx = (points["end_px"][0] - center[0]) / scale
                end_dy = (points["end_px"][1] - center[1]) / scale
                self.assertAlmostEqual(start_dx, input_x * 32.0, delta=0.5)
                self.assertAlmostEqual(start_dy, input_y * 32.0, delta=0.5)
                self.assertAlmostEqual(end_dx, input_x * 52.0, delta=0.5)
                self.assertAlmostEqual(end_dy, input_y * 52.0, delta=0.5)
                self.assertGreater(math.hypot(start_dx, start_dy), 9.28)
                self.assertLess(math.hypot(end_dx, end_dy), 58.0)
                self.assertGreaterEqual(points["start_px"][0], 0)
                self.assertGreaterEqual(points["start_px"][1], 0)
                self.assertLess(points["end_px"][0], screen[0])
                self.assertLess(points["end_px"][1], screen[1])

    def test_direction_swipe_points_reject_unknown_direction(self):
        with self.assertRaises(ValueError):
            qa.direction_swipe_points("diagonal", (375, 915), (1280, 720), (2340, 1080))

    def test_screenshot_dimensions_require_png_header(self):
        png = (
            bytes((137, 80, 78, 71, 13, 10, 26, 10))
            + bytes(4)
            + b"IHDR"
            + (1080).to_bytes(4, "big")
            + (2340).to_bytes(4, "big")
        )
        self.assertEqual(qa.screen_size_from_png(png), (1080, 2340))
        with self.assertRaises(RuntimeError):
            qa.screen_size_from_png(b"not-a-png")



class CameraRuntimeTimingTests(unittest.TestCase):
    def test_camera_event_arriving_during_after_screenshot_is_counted(self):
        baseline = "GTA_GHIBLI_QA_CAMERA yaw=-3.14159 pitch=-0.00000 source=ready event_id=1\\n"
        late_event = (
            baseline
            + "GTA_GHIBLI_QA_CAMERA yaw=2.39826 pitch=-0.00000 source=input event_id=2\\n"
        )
        snapshots = iter((baseline, baseline, late_event))
        event_order = []

        def read_snapshot():
            snapshot_number = len(event_order) + 1
            event_order.append("logcat")
            return next(snapshots)

        def screenshot(_folder, name):
            event_order.append(name)
            return pathlib.Path(name), b"", (2340, 1080)

        with (
            patch.object(qa, "read_logcat", side_effect=read_snapshot),
            patch.object(qa, "take_screenshot", side_effect=screenshot),
            patch.object(qa, "adb") as adb_mock,
            patch.object(qa.time, "monotonic", side_effect=(10.0, 16.0)),
            patch.object(qa.time, "sleep"),
        ):
            result = qa.run_camera_test(
                pathlib.Path("."),
                (2340, 1080),
                {},
            )

        self.assertEqual(result["status"], "PASS")
        self.assertEqual(result["telemetry_source"], "input")
        self.assertGreaterEqual(result["yaw_delta"], 0.7)
        self.assertEqual(result["camera_input_samples_after_touch"], 1)
        self.assertLess(
            event_order.index("after-camera.png"),
            len(event_order) - 1,
        )
        self.assertEqual(event_order, [
            "logcat",
            "before-camera.png",
            "logcat",
            "after-camera.png",
            "logcat",
        ])
        adb_mock.assert_called_once_with(
            "shell", "input", "swipe", 1919, 540, 2106, 540, 1200, timeout=15
        )


if __name__ == "__main__":
    unittest.main()
