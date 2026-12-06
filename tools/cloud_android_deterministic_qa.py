#!/usr/bin/env python3
"""Deterministic Android gameplay QA using ADB and Godot debug telemetry."""
import argparse
import json
import math
import re
import xml.etree.ElementTree as ET
import struct
import subprocess
import sys
import time
from pathlib import Path

ADB = "adb"
PLAYER_RE = re.compile(
    r"GTA_GHIBLI_QA_PLAYER input_x=(-?[0-9.]+) input_y=(-?[0-9.]+) "
    r"pos_x=(-?[0-9.]+) pos_y=(-?[0-9.]+) pos_z=(-?[0-9.]+)"
    r"(?: driving=(true|false) physics=(true|false))?"
    r"(?: source=([a-z_]+))?"
    r"(?: locked=(true|false) tick=(\d+))?"
    r"(?: release_buffer=(\d+))?"
)
CAMERA_RE = re.compile(
    r"GTA_GHIBLI_QA_CAMERA yaw=(-?[0-9.]+) pitch=(-?[0-9.]+) "
    r"source=([a-z]+) event_id=(\d+)"
)
RENDERER_RE = re.compile(r"GTA_GHIBLI_QA_RENDERER method=([A-Za-z0-9_]+)")
JOYSTICK_RE = re.compile(
    r"GTA_GHIBLI_QA_JOYSTICK center_x=([0-9.]+) center_y=([0-9.]+) "
    r"viewport_w=([0-9.]+) viewport_h=([0-9.]+)"
)
DIRECTIONS = {
    "up": (0.0, -1.0),
    "down": (0.0, 1.0),
    "left": (-1.0, 0.0),
    "right": (1.0, 0.0),
}


def adb(*args, timeout=30):
    result = subprocess.run(
        [ADB, *map(str, args)],
        capture_output=True,
        text=True,
        timeout=timeout,
    )
    if result.returncode:
        raise RuntimeError(
            f"adb {' '.join(map(str, args))} failed: {result.stderr[-1200:]}"
        )
    return result


def read_logcat():
    result = adb("logcat", "-d", "-v", "raw", timeout=25)
    return result.stdout + chr(10) + result.stderr


def parse_telemetry(log_text):
    players = [
        {
            "input_x": float(m.group(1)),
            "input_y": float(m.group(2)),
            "x": float(m.group(3)),
            "y": float(m.group(4)),
            "z": float(m.group(5)),
            "driving": (m.group(6) == "true") if m.group(6) is not None else None,
            "physics": (m.group(7) == "true") if m.group(7) is not None else None,
            "source": m.group(8),
            "locked": (m.group(9) == "true") if m.group(9) is not None else None,
            "physics_tick": int(m.group(10)) if m.group(10) is not None else None,
            "release_buffer": int(m.group(11)) if m.group(11) is not None else None,
        }
        for m in PLAYER_RE.finditer(log_text)
    ]
    cameras = [
        {
            "yaw": float(m.group(1)),
            "pitch": float(m.group(2)),
            "source": m.group(3),
            "event_id": int(m.group(4)),
        }
        for m in CAMERA_RE.finditer(log_text)
    ]
    renderer_match = RENDERER_RE.search(log_text)
    renderer = renderer_match.group(1) if renderer_match else None
    joystick_match = None
    for match in JOYSTICK_RE.finditer(log_text):
        joystick_match = match
    joystick = None
    if joystick_match:
        center_x, center_y, viewport_w, viewport_h = map(float, joystick_match.groups())
        if viewport_w > 0 and viewport_h > 0:
            joystick = {
                "center_norm": [
                    center_x / viewport_w * 1000.0,
                    center_y / viewport_h * 1000.0,
                ],
                "viewport": [viewport_w, viewport_h],
            }
    return {
        "players": players,
        "cameras": cameras,
        "renderer": renderer,
        "joystick": joystick,
        "intro_finished": "GTA_GHIBLI_CINEMATIC_FINISHED" in log_text,
        "cinematic_advances": log_text.count("GTA_GHIBLI_CINEMATIC_ADVANCE"),
        "joystick_touch_events": [
            line.strip() for line in log_text.splitlines()
            if "GTA_GHIBLI_QA_JOYSTICK_EVENT" in line
        ][-40:],
        "joystick_action_events": [
            line.strip() for line in log_text.splitlines()
            if "GTA_GHIBLI_QA_JOYSTICK_ACTIONS" in line
        ][-40:],
        "mobile_input_events": [
            line.strip() for line in log_text.splitlines()
            if "GTA_GHIBLI_QA_MOBILE_INPUT" in line
        ][-40:],
        "raw_screen_events": [
            line.strip() for line in log_text.splitlines()
            if "GTA_GHIBLI_QA_RAW_TOUCH" in line
        ][-80:],
    }


def viewport_fit_transform(viewport_size, screen_size):
    """Map the Godot viewport into a device screenshot, including letterbox offsets."""
    viewport_w, viewport_h = map(float, viewport_size)
    screen_w, screen_h = map(int, screen_size)
    if viewport_w <= 0 or viewport_h <= 0 or screen_w <= 0 or screen_h <= 0:
        raise ValueError("Viewport and screenshot dimensions must be positive")
    scale = min(screen_w / viewport_w, screen_h / viewport_h)
    rendered_w = viewport_w * scale
    rendered_h = viewport_h * scale
    offset_x = (screen_w - rendered_w) / 2.0
    offset_y = (screen_h - rendered_h) / 2.0
    return {
        "scale": scale,
        "offset": [offset_x, offset_y],
        "rendered_size": [rendered_w, rendered_h],
        "screen_size": [screen_w, screen_h],
        "viewport_size": [viewport_w, viewport_h],
    }


def viewport_to_screen_point(point, viewport_size, screen_size):
    """Convert a point in Godot viewport coordinates to physical Android screenshot pixels."""
    mapping = viewport_fit_transform(viewport_size, screen_size)
    return [
        round(mapping["offset"][0] + float(point[0]) * mapping["scale"]),
        round(mapping["offset"][1] + float(point[1]) * mapping["scale"]),
    ]


def screen_size_from_png(data):
    if len(data) < 24 or data[:8] != bytes((137, 80, 78, 71, 13, 10, 26, 10)):
        raise RuntimeError("Android screenshot is not a valid PNG")
    return struct.unpack(">II", data[16:24])


def take_screenshot(folder, name):
    remote = f"/sdcard/{name}"
    local = folder / name
    adb("shell", "screencap", "-p", remote)
    adb("pull", remote, str(local))
    data = local.read_bytes()
    if not data:
        raise RuntimeError(f"Screenshot {name} is empty")
    return local, data, screen_size_from_png(data)


def dump_android_window_hierarchy(folder, attempt):
    """Read the Android accessibility hierarchy over one ADB stream.

    Avoid a separate adb pull: the previous implementation occasionally
    received a successful uiautomator exit code but the remote XML file had
    disappeared before the pull. Streaming the freshly-created XML through
    adb exec-out removes that race and lets us retry transient UI-idle
    failures without ever guessing a tap location.
    """
    remote_xml = f"/sdcard/cloud-qa-window-{attempt}.xml"
    local_xml = folder / f"android-window-{attempt}.xml"
    shell_command = (
        f"rm -f {remote_xml}; "
        f"uiautomator dump --compressed {remote_xml} >/dev/null 2>&1 && "
        f"cat {remote_xml}"
    )
    last_error = "uiautomator returned no XML"
    for retry in range(1, 4):
        try:
            result = subprocess.run(
                [ADB, "exec-out", "sh", "-c", shell_command],
                capture_output=True,
                timeout=18,
            )
        except (OSError, subprocess.TimeoutExpired) as exc:
            last_error = f"ADB accessibility stream failed: {exc}"
        else:
            if result.returncode != 0:
                stderr = result.stderr or b""
                if isinstance(stderr, bytes):
                    stderr = stderr.decode("utf-8", errors="replace")
                last_error = f"remote uiautomator/cat exited {result.returncode}: {str(stderr)[-500:]}"
            elif not result.stdout:
                last_error = "remote uiautomator hierarchy stream was empty"
            else:
                try:
                    root = ET.fromstring(result.stdout)
                    if root.tag != "hierarchy":
                        raise ET.ParseError(
                            f"expected hierarchy root, received {root.tag!r}"
                        )
                    local_xml.parent.mkdir(parents=True, exist_ok=True)
                    local_xml.write_bytes(result.stdout)
                    return list(root.iter("node")), None
                except (ET.ParseError, OSError) as exc:
                    last_error = f"Android window XML stream parse failed: {exc}"

        if retry < 3:
            time.sleep(0.4)

    return None, f"uiautomator hierarchy stream failed after 3 attempts: {last_error}"


def inspect_android_notice_nodes(nodes):
    """Inspect accessibility nodes and return the notice state and Got it bounds."""
    got_it = None
    notice_present = False
    got_it_label_found = False
    for node in nodes:
        attrs = node.attrib if hasattr(node, "attrib") else node
        text_value = (attrs.get("text", "") + " " + attrs.get("content-desc", "")).strip()
        normalized = text_value.casefold()
        if "viewing full screen" in normalized or "view full screen" in normalized:
            notice_present = True
        if normalized == "got it" or normalized.endswith(" got it"):
            notice_present = True
            got_it_label_found = True
            bounds = attrs.get("bounds", "")
            match = re.fullmatch(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", bounds)
            if match:
                left, top, right, bottom = map(int, match.groups())
                got_it = ((left + right) // 2, (top + bottom) // 2, bounds)
                break
    return notice_present, got_it


def dismiss_android_fullscreen_notice(folder, screen_size):
    """Dismiss the Android full-screen warning only through observed Got it bounds."""
    evidence = {"method": None, "attempts": [], "notice_present": False}
    for attempt in range(1, 3):
        nodes, error = dump_android_window_hierarchy(folder, attempt)
        if nodes is None:
            evidence["attempts"].append({"attempt": attempt, "error": error})
            evidence["method"] = "accessibility_unavailable"
            return False, evidence

        notice_found, got_it = inspect_android_notice_nodes(nodes)
        evidence["notice_present"] = evidence["notice_present"] or notice_found
        if not notice_found and got_it is None:
            evidence["method"] = (
                "not_required_accessibility_notice_absent"
                if not evidence["attempts"] else "dismissed_accessibility_bounds"
            )
            evidence["attempts"].append({"attempt": attempt, "notice": "absent"})
            return True, evidence

        if got_it is None:
            evidence["attempts"].append({
                "attempt": attempt,
                "notice": "present",
                "got_it_button": "not_found",
            })
            continue

        x, y, bounds = got_it
        adb("shell", "input", "tap", x, y)
        time.sleep(0.8)
        evidence["attempts"].append({
            "attempt": attempt,
            "notice": "present",
            "got_it_bounds": bounds,
            "tap_px": [x, y],
        })

    # Final verification is read-only. Never tap a guessed or fixed screen coordinate.
    nodes_after, verify_error = dump_android_window_hierarchy(folder, 3)
    if nodes_after is None:
        evidence["final_verification_error"] = verify_error
        evidence["method"] = "accessibility_verification_unavailable"
        return False, evidence

    remaining_text, remaining_button = inspect_android_notice_nodes(nodes_after)
    remaining = remaining_text or remaining_button is not None
    evidence["remaining_notice"] = remaining
    evidence["method"] = "accessibility_bounds_only"
    return not remaining, evidence


def app_running(package):
    result = subprocess.run(
        [ADB, "shell", "pidof", package],
        capture_output=True,
        text=True,
        timeout=10,
    )
    return result.returncode == 0 and bool(result.stdout.strip())


def wait_for_marker(predicate, timeout_seconds, interval=0.5):
    deadline = time.monotonic() + timeout_seconds
    latest = parse_telemetry(read_logcat())
    while time.monotonic() < deadline:
        if predicate(latest):
            return latest
        time.sleep(interval)
        latest = parse_telemetry(read_logcat())
    return latest


def telemetry_samples_after(previous, current, key):
    """Return samples added since a logcat snapshot, including ring-buffer rotations."""
    old_samples = previous.get(key, [])
    new_samples = current.get(key, [])
    if not new_samples:
        return []
    if not old_samples:
        return new_samples
    # Normal, non-rotated logcat dump: the current list starts with the full
    # prior snapshot and has new samples appended at the end.
    if len(new_samples) >= len(old_samples) and new_samples[:len(old_samples)] == old_samples:
        return new_samples[len(old_samples):]
    if new_samples == old_samples:
        return []
    # Android logcat uses a bounded ring. After rotation, the newest old
    # samples overlap the beginning of the new dump. Find the longest overlap.
    max_overlap = min(len(old_samples), len(new_samples))
    for overlap in range(max_overlap, 0, -1):
        if old_samples[-overlap:] == new_samples[:overlap]:
            return new_samples[overlap:]
    # No shared boundary means the ring has completely rotated since the
    # snapshot; all samples in the current dump are new.
    return new_samples


def camera_input_samples_with_rotation(samples, baseline, threshold=0.01):
    """Keep input events with a newer monotonic ID and real rotation from baseline."""
    baseline_event_id = baseline.get("event_id")
    if baseline_event_id is None:
        return []
    changed = []
    for sample in samples:
        sample_event_id = sample.get("event_id")
        if sample.get("source") != "input" or sample_event_id is None:
            continue
        if int(sample_event_id) <= int(baseline_event_id):
            continue
        yaw_delta = abs(
            (sample["yaw"] - baseline["yaw"] + math.pi) % (2.0 * math.pi) - math.pi
        )
        pitch_delta = abs(sample["pitch"] - baseline["pitch"])
        if yaw_delta >= threshold or pitch_delta >= threshold:
            changed.append(sample)
    return changed


def save_report(folder, report):
    report_path = folder / "deterministic-qa-report.json"
    report_path.write_text(
        json.dumps(report, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    return report_path


def assert_gameplay_visible(screenshot_path):
    from PIL import Image, ImageStat

    with Image.open(screenshot_path) as image:
        rgb = image.convert("RGB")
        width, height = rgb.size
        # Ignore status/nav bars and most HUD controls. Inspect the central
        # gameplay area where the world should be rendered.
        crop = rgb.crop(
            (int(width * 0.25), int(height * 0.15),
             int(width * 0.75), int(height * 0.82))
        )
        stats = ImageStat.Stat(crop)
        average_stddev = sum(stats.stddev) / 3.0
        average_mean = sum(stats.mean) / 3.0
        unique_sampled = len(set(crop.resize((80, 45)).getdata()))
    evidence = {
        "mean_rgb": round(average_mean, 2),
        "average_stddev_rgb": round(average_stddev, 2),
        "sampled_unique_colors": unique_sampled,
    }
    passed = average_stddev >= 8.0 and not (
        average_mean >= 248.0 and average_stddev < 12.0
    ) and unique_sampled >= 20
    return passed, evidence


def expected_world_direction(yaw, input_x, input_y):
    right_x, right_z = math.cos(yaw), -math.sin(yaw)
    forward_x, forward_z = -math.sin(yaw), -math.cos(yaw)
    vx = right_x * input_x + forward_x * -input_y
    vz = right_z * input_x + forward_z * -input_y
    length = math.hypot(vx, vz)
    if length <= 1e-8:
        raise RuntimeError("Input vector produced no expected world direction")
    return vx / length, vz / length


def direction_swipe_points(direction, joystick_center, viewport_size, screen_size):
    """Build a real active joystick gesture whose ACTION_DOWN is not neutral.

    Android's adb input swipe can deliver its first non-neutral MOVE very late,
    immediately before ACTION_UP. Starting at the joystick center therefore
    creates only a momentary input that can fall between physics ticks. Start
    and end at two points on the requested radius, both inside the 58 px
    analog travel circle, so the action is held for the full swipe duration.
    """
    if direction not in DIRECTIONS:
        raise ValueError(f"Unsupported joystick direction: {direction}")
    mapping = viewport_fit_transform(viewport_size, screen_size)
    input_x, input_y = DIRECTIONS[direction]
    start_radius_viewport = 32.0
    end_radius_viewport = 52.0
    joystick_motion_radius_viewport = 58.0
    if not (0.0 < start_radius_viewport < end_radius_viewport < joystick_motion_radius_viewport):
        raise ValueError("Joystick test radii must remain inside the analog travel circle")

    start = [
        round(float(joystick_center[0]) + input_x * start_radius_viewport * mapping["scale"]),
        round(float(joystick_center[1]) + input_y * start_radius_viewport * mapping["scale"]),
    ]
    end = [
        round(float(joystick_center[0]) + input_x * end_radius_viewport * mapping["scale"]),
        round(float(joystick_center[1]) + input_y * end_radius_viewport * mapping["scale"]),
    ]
    screen_w, screen_h = mapping["screen_size"]
    for name, point in (("start", start), ("end", end)):
        if not (0 <= point[0] < screen_w and 0 <= point[1] < screen_h):
            raise RuntimeError(f"Joystick {name} point is outside the Android screen: {point}")
    return {
        "start_px": start,
        "end_px": end,
        "start_offset_viewport": [input_x * start_radius_viewport, input_y * start_radius_viewport],
        "end_offset_viewport": [input_x * end_radius_viewport, input_y * end_radius_viewport],
        "start_radius_viewport": start_radius_viewport,
        "end_radius_viewport": end_radius_viewport,
        "joystick_motion_radius_viewport": joystick_motion_radius_viewport,
    }


def measure_direction_displacement(direction, baseline, samples, camera_yaw):
    """Measure from the latest physics sample that still carries this direction.

    Android may dispatch only one physics sample before adb's swipe call
    returns. The player can then consume the short release buffer over several
    more physics ticks. Include those post-swipe samples before deciding whether
    the player moved; using only the first matching sample creates false FAILs.
    """
    def matches(sample):
        return (
            (direction == "up" and sample["input_y"] < -0.12)
            or (direction == "down" and sample["input_y"] > 0.12)
            or (direction == "left" and sample["input_x"] < -0.12)
            or (direction == "right" and sample["input_x"] > 0.12)
        )

    matching = [sample for sample in samples if matches(sample)]
    if not matching:
        return None

    end_position = matching[-1]
    dx = end_position["x"] - baseline["x"]
    dz = end_position["z"] - baseline["z"]
    world_x, world_z = expected_world_direction(
        camera_yaw, end_position["input_x"], end_position["input_y"]
    )
    return {
        "input_vector": [end_position["input_x"], end_position["input_y"]],
        "world_delta": [round(dx, 4), round(dz, 4)],
        "distance_along_expected": round(dx * world_x + dz * world_z, 4),
        "total_horizontal_distance": round(math.hypot(dx, dz), 4),
        "physics_tick": end_position.get("physics_tick"),
        "direction_samples": len(matching),
        "start_position": [round(baseline["x"], 4), round(baseline["z"], 4)],
        "end_position": [round(end_position["x"], 4), round(end_position["z"], 4)],
    }


def run_direction_test(folder, direction, joystick_center, viewport_size, screen_size, report):
    mapping = viewport_fit_transform(viewport_size, screen_size)
    swipe_points = direction_swipe_points(
        direction, joystick_center, viewport_size, screen_size
    )
    start_x, start_y = swipe_points["start_px"]
    end_x, end_y = swipe_points["end_px"]

    before_path, _, _ = take_screenshot(folder, f"before-{direction}.png")
    before_log = parse_telemetry(read_logcat())
    if not before_log["players"] or not before_log["cameras"]:
        raise RuntimeError("Missing player/camera baseline telemetry before " + direction)
    baseline = before_log["players"][-1]
    camera_yaw = before_log["cameras"][-1]["yaw"]
    previous_player_count = len(before_log["players"])
    # Keep the touch active long enough for several real Android/Godot physics
    # ticks even when the CI emulator renders slowly.
    adb("shell", "input", "swipe", start_x, start_y, end_x, end_y, 1600, timeout=15)

    deadline = time.monotonic() + 30.0
    after_log = parse_telemetry(read_logcat())
    new_samples = telemetry_samples_after(before_log, after_log, "players")
    matching = []

    def matching_direction_samples(samples):
        return [
            sample for sample in samples
            if (direction == "up" and sample["input_y"] < -0.12)
            or (direction == "down" and sample["input_y"] > 0.12)
            or (direction == "left" and sample["input_x"] < -0.12)
            or (direction == "right" and sample["input_x"] > 0.12)
        ]

    matching = matching_direction_samples(new_samples)
    while not matching and time.monotonic() < deadline:
        time.sleep(0.25)
        after_log = parse_telemetry(read_logcat())
        new_samples = telemetry_samples_after(before_log, after_log, "players")
        matching = matching_direction_samples(new_samples)

    after_path, _, _ = take_screenshot(folder, f"after-{direction}.png")
    if not matching:
        failure_log = read_logcat()
        return {
            "status": "FAIL",
            "reason": f"No runtime player physics sample observed {direction} input",
            "before": str(before_path.name),
            "after": str(after_path.name),
            "new_player_samples": len(new_samples),
            "observed_player_samples": new_samples[-16:],
            "player_samples_before_count": previous_player_count,
            "observed_joystick_touch_events": [
                line.strip() for line in failure_log.splitlines()
                if "GTA_GHIBLI_QA_JOYSTICK_EVENT" in line
            ][-40:],
            "observed_joystick_action_events": [
                line.strip() for line in failure_log.splitlines()
                if "GTA_GHIBLI_QA_JOYSTICK_ACTIONS" in line
            ][-40:],
            "observed_mobile_input_events": [
                line.strip() for line in failure_log.splitlines()
                if "GTA_GHIBLI_QA_MOBILE_INPUT" in line
            ][-40:],
            "observed_player_lock_events": [
                line.strip() for line in failure_log.splitlines()
                if "GTA_GHIBLI_QA_PLAYER_LOCK" in line
            ][-20:],
            "observed_runtime_errors": [
                line.strip() for line in failure_log.splitlines()
                if "SCRIPT ERROR" in line or "ERROR:" in line or "E Godot" in line
            ][-60:],
            "observed_control_state_events": [
                line.strip() for line in failure_log.splitlines()
                if "GTA_GHIBLI_QA_CONTROL_STATE" in line
            ][-40:],
            "observed_raw_screen_events": [
                line.strip() for line in failure_log.splitlines()
                if "GTA_GHIBLI_QA_RAW_TOUCH" in line
            ][-80:],
            "measured_joystick_center_px": joystick_center,
            "swipe_start_px": [start_x, start_y],
            "swipe_end_px": [end_x, end_y],
            "swipe_start_offset_viewport": swipe_points["start_offset_viewport"],
            "swipe_end_offset_viewport": swipe_points["end_offset_viewport"],
            "start_radius_viewport": swipe_points["start_radius_viewport"],
            "end_radius_viewport": swipe_points["end_radius_viewport"],
            "joystick_motion_radius_viewport": swipe_points["joystick_motion_radius_viewport"],
            "swipe_duration_ms": 1600,
            "viewport_size": viewport_size,
            "screen_size": screen_size,
            "viewport_mapping": mapping,
        }

    # Wait for the player to consume the short physics-tick buffer after
    # Android touch-up, then verify a fresh neutral physics sample. On a slow
    # emulator those buffered physics samples can be emitted after adb returns.
    release_deadline = time.monotonic() + 45.0
    release_log = parse_telemetry(read_logcat())
    post_release_samples = telemetry_samples_after(after_log, release_log, "players")
    neutral_release_samples = [
        sample for sample in post_release_samples
        if abs(sample["input_x"]) < 0.12 and abs(sample["input_y"]) < 0.12
    ]
    while not neutral_release_samples and time.monotonic() < release_deadline:
        time.sleep(0.4)
        release_log = parse_telemetry(read_logcat())
        post_release_samples = telemetry_samples_after(after_log, release_log, "players")
        neutral_release_samples = [
            sample for sample in post_release_samples
            if abs(sample["input_x"]) < 0.12 and abs(sample["input_y"]) < 0.12
        ]
    released = bool(neutral_release_samples)

    # Evaluate every direction-active physics sample collected during the swipe
    # AND while the release buffer was being consumed. Do not measure against
    # only the first sample captured when adb input swipe returns.
    all_direction_samples = new_samples + post_release_samples
    movement = measure_direction_displacement(
        direction, baseline, all_direction_samples, camera_yaw
    )
    if movement is None:
        movement = {
            "input_vector": [matching[-1]["input_x"], matching[-1]["input_y"]],
            "world_delta": [0.0, 0.0],
            "distance_along_expected": 0.0,
            "total_horizontal_distance": 0.0,
            "physics_tick": matching[-1].get("physics_tick"),
            "direction_samples": 0,
            "start_position": [round(baseline["x"], 4), round(baseline["z"], 4)],
            "end_position": [round(matching[-1]["x"], 4), round(matching[-1]["z"], 4)],
        }
    passed = (
        movement["distance_along_expected"] >= 0.06
        and movement["total_horizontal_distance"] >= 0.06
        and released
    )
    return {
        "status": "PASS" if passed else "FAIL",
        "reason": (
            "Direction input and player world displacement verified"
            if passed else "Player displacement or joystick release check failed"
        ),
        "input_vector": movement["input_vector"],
        "world_delta": movement["world_delta"],
        "distance_along_expected": movement["distance_along_expected"],
        "total_horizontal_distance": movement["total_horizontal_distance"],
        "measured_physics_tick": movement["physics_tick"],
        "direction_samples_used": movement["direction_samples"],
        "movement_start_world_position": movement["start_position"],
        "movement_end_world_position": movement["end_position"],
        "released_after_swipe": released,
        "neutral_release_samples": neutral_release_samples[-4:],
        "post_release_player_samples": post_release_samples[-8:],
        "release_buffer_remaining_at_last_direction_sample": (
            all_direction_samples[-1].get("release_buffer")
            if all_direction_samples else None
        ),
        "before": str(before_path.name),
        "after": str(after_path.name),
        "measured_joystick_center_px": joystick_center,
        "swipe_start_px": [start_x, start_y],
        "swipe_end_px": [end_x, end_y],
        "swipe_start_offset_viewport": swipe_points["start_offset_viewport"],
        "swipe_end_offset_viewport": swipe_points["end_offset_viewport"],
        "start_radius_viewport": swipe_points["start_radius_viewport"],
        "end_radius_viewport": swipe_points["end_radius_viewport"],
        "joystick_motion_radius_viewport": swipe_points["joystick_motion_radius_viewport"],
        "swipe_duration_ms": 1600,
        "new_player_samples": len(new_samples),
        "observed_player_samples": new_samples[-16:],
    }


def run_camera_test(folder, screen_size, report):
    screen_w, screen_h = screen_size
    before_log = parse_telemetry(read_logcat())
    if not before_log["cameras"]:
        return {"status": "FAIL", "reason": "No camera baseline telemetry"}
    baseline = before_log["cameras"][-1]
    before_path, _, _ = take_screenshot(folder, "before-camera.png")

    start_x = round(screen_w * 0.82)
    end_x = round(screen_w * 0.90)
    center_y = round(screen_h * 0.50)
    adb("shell", "input", "swipe", start_x, center_y, end_x, center_y, 1200, timeout=15)

    def collect_changed_input_samples(snapshot):
        # Camera event IDs are monotonic within this app session. Inspect the
        # full current snapshot so logcat list truncation/rotation cannot hide
        # a genuinely newer input event or make an old one look new.
        return camera_input_samples_with_rotation(snapshot["cameras"], baseline)

    deadline = time.monotonic() + 5.0
    after_log = parse_telemetry(read_logcat())
    new_samples = collect_changed_input_samples(after_log)
    while not new_samples and time.monotonic() < deadline:
        time.sleep(0.25)
        after_log = parse_telemetry(read_logcat())
        new_samples = collect_changed_input_samples(after_log)

    after_path, _, _ = take_screenshot(folder, "after-camera.png")

    # Read logcat again AFTER the post-touch screenshot. Godot can emit the
    # camera source=input marker while screencap/pull is running, just after
    # the previous polling snapshot. The old order made the gate decide FAIL
    # from a stale snapshot, then showed the late event only in diagnostics.
    # This final snapshot is now the single source for both the decision and
    # the failure evidence.
    final_log_text = read_logcat()
    final_log = parse_telemetry(final_log_text)
    new_samples = collect_changed_input_samples(final_log)

    if not new_samples:
        return {
            "status": "FAIL",
            "reason": "No changed source=input camera telemetry after far-right touch",
            "before": str(before_path.name),
            "after": str(after_path.name),
            "baseline_camera": baseline,
            "camera_sample_count_after_touch": len(final_log["cameras"]),
            "baseline_camera_event_id": baseline.get("event_id"),
            "latest_camera_event_id": max(
                (sample["event_id"] for sample in final_log["cameras"]),
                default=None,
            ),
            "changed_camera_samples_after_touch": len(new_samples),
            "observed_raw_touch_events": [
                line.strip() for line in final_log_text.splitlines()
                if "GTA_GHIBLI_QA_RAW_TOUCH" in line
            ][-40:],
            "observed_camera_events": [
                line.strip() for line in final_log_text.splitlines()
                if "GTA_GHIBLI_QA_CAMERA" in line
            ][-40:],
        }
    latest = new_samples[-1]
    yaw_delta = abs(
        (latest["yaw"] - baseline["yaw"] + math.pi) % (2.0 * math.pi) - math.pi
    )
    pitch_delta = abs(latest["pitch"] - baseline["pitch"])
    passed = yaw_delta >= 0.01 or pitch_delta >= 0.01
    return {
        "status": "PASS" if passed else "FAIL",
        "reason": "Camera source=input rotation telemetry changed" if passed else "Camera yaw and pitch did not change",
        "yaw_delta": round(yaw_delta, 5),
        "pitch_delta": round(pitch_delta, 5),
        "telemetry_source": latest["source"],
        "camera_input_samples_after_touch": len(new_samples),
        "baseline_camera_event_id": baseline["event_id"],
        "verified_camera_event_ids": [sample["event_id"] for sample in new_samples],
        "camera_samples_seen_in_final_logcat": len(final_log["cameras"]),
        "before": str(before_path.name),
        "after": str(after_path.name),
    }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--package", required=True)
    parser.add_argument("--output", default="cloud-android-evidence")
    args = parser.parse_args()
    folder = Path(args.output)
    folder.mkdir(parents=True, exist_ok=True)

    report = {
        "package": args.package,
        "mode": "deterministic_adb_and_godot_runtime_telemetry",
        "test_status": {
            "system_notice": "NOT_VERIFIABLE",
            "renderer": "NOT_VERIFIABLE",
            "intro": "NOT_VERIFIABLE",
            "world_visible": "NOT_VERIFIABLE",
            "gameplay_ready": "NOT_VERIFIABLE",
            "up": "NOT_VERIFIABLE",
            "down": "NOT_VERIFIABLE",
            "left": "NOT_VERIFIABLE",
            "right": "NOT_VERIFIABLE",
            "camera": "NOT_VERIFIABLE",
            "stability": "NOT_VERIFIABLE",
        },
        "evidence": {},
    }
    report_path = folder / "deterministic-qa-report.json"

    try:
        adb("wait-for-device", timeout=120)
        try:
            adb("logcat", "-G", "16M", timeout=10)
        except RuntimeError:
            # Some Android builds lock buffer sizing; cursor-based collection
            # still works with the default ring buffer.
            pass
        adb("logcat", "-c", timeout=10)
        abi = adb("shell", "getprop", "ro.product.cpu.abi").stdout.strip()
        report["evidence"]["device_abi"] = abi
        if abi != "x86_64":
            raise RuntimeError(f"Expected x86_64 emulator, found {abi}")

        adb("shell", "monkey", "-p", args.package, "-c", "android.intent.category.LAUNCHER", "1")
        startup = wait_for_marker(
            lambda data: (
                bool(data["renderer"]) and bool(data["joystick"]) and bool(data["cameras"])
            ),
            timeout_seconds=30,
        )
        if not startup["renderer"] or not startup["joystick"] or not startup["cameras"]:
            raise RuntimeError(
                "Game did not finish initial startup within 30 seconds; "
                f"renderer={startup['renderer']}, joystick={bool(startup['joystick'])}, "
                f"camera_samples={len(startup['cameras'])}"
            )
        report["evidence"]["effective_renderer"] = startup["renderer"]
        if startup["renderer"] != "gl_compatibility":
            report["test_status"]["renderer"] = "FAIL"
            raise RuntimeError(
                "Effective Android renderer is "
                + str(startup["renderer"])
                + "; expected gl_compatibility"
            )
        report["test_status"]["renderer"] = "PASS"

        _, _, screen_size = take_screenshot(folder, "screen-launched.png")
        screen_w, screen_h = screen_size
        report["evidence"]["screen_size"] = [screen_w, screen_h]

        # Find and dismiss the Android notice using accessibility bounds, then verify it.
        notice_dismissed, notice_evidence = dismiss_android_fullscreen_notice(folder, screen_size)
        report["evidence"]["system_notice"] = notice_evidence
        _, _, _ = take_screenshot(folder, "screen-after-system-notice.png")
        if not notice_dismissed:
            report["test_status"]["system_notice"] = "FAIL"
            raise RuntimeError("Android full-screen notice remained visible after targeted dismissal attempts")
        report["test_status"]["system_notice"] = "PASS"

        # Advance the five-line opening until the game's explicit completion marker.
        for _ in range(7):
            current = parse_telemetry(read_logcat())
            if current["intro_finished"]:
                break
            adb("shell", "input", "tap", round(screen_w * 0.50), round(screen_h * 0.50))
            time.sleep(0.45)

        intro_log = wait_for_marker(
            lambda data: data["intro_finished"],
            timeout_seconds=8,
        )
        if intro_log["intro_finished"] and intro_log["cinematic_advances"] >= 1:
            report["test_status"]["intro"] = "PASS"
            report["evidence"]["cinematic_advance_events"] = intro_log["cinematic_advances"]
        else:
            report["test_status"]["intro"] = "FAIL"
            raise RuntimeError(
                "Android full-screen notice/intro did not yield to game touch input; "
                f"intro_finished={intro_log['intro_finished']}, "
                f"advance_events={intro_log['cinematic_advances']}"
            )

        # A pre-intro sample is not proof of resumed gameplay: require a NEW
        # player physics sample emitted after the cinematic-finished marker.
        player_samples_before_resume = len(intro_log["players"])
        ready = wait_for_marker(
            lambda data: (
                bool(data["joystick"]) and bool(data["cameras"])
                and len(data["players"]) > player_samples_before_resume
            ),
            timeout_seconds=12,
        )
        report["evidence"]["player_samples_before_intro_finish"] = player_samples_before_resume
        report["evidence"]["player_samples_after_intro_finish"] = len(ready["players"])
        resumed_samples = ready["players"][player_samples_before_resume:]
        report["evidence"]["post_intro_player_physics_samples"] = resumed_samples[-8:]
        if not ready["joystick"] or not ready["cameras"] or len(ready["players"]) <= player_samples_before_resume:
            report["test_status"]["gameplay_ready"] = "FAIL"
            raise RuntimeError(
                "Intro marker appeared but player physics did not emit a fresh sample after it; "
                f"before={player_samples_before_resume}, after={len(ready['players'])}, "
                f"latest={ready['players'][-3:]}"
            )
        report["test_status"]["gameplay_ready"] = "PASS"
        if ready["renderer"] != "gl_compatibility":
            report["test_status"]["renderer"] = "FAIL"
            raise RuntimeError("Effective Android renderer changed or is no longer GL Compatibility")

        world_path, _, screen_size = take_screenshot(folder, "screen-free-gameplay.png")
        visible, visual_metrics = assert_gameplay_visible(world_path)
        report["evidence"]["gameplay_visual_metrics"] = visual_metrics
        report["test_status"]["world_visible"] = "PASS" if visible else "FAIL"
        if not visible:
            raise RuntimeError("Free gameplay screenshot still appears blank/white")

        joystick_norm = ready["joystick"]["center_norm"]
        viewport_size = ready["joystick"]["viewport"]
        joystick_center_viewport = [
            joystick_norm[0] * viewport_size[0] / 1000.0,
            joystick_norm[1] * viewport_size[1] / 1000.0,
        ]
        viewport_mapping = viewport_fit_transform(viewport_size, screen_size)
        joystick_center_px = viewport_to_screen_point(
            joystick_center_viewport, viewport_size, screen_size
        )
        report["evidence"]["joystick_center_normalized"] = joystick_norm
        report["evidence"]["joystick_viewport_size"] = viewport_size
        report["evidence"]["joystick_center_viewport_pixels"] = [
            round(joystick_center_viewport[0], 2),
            round(joystick_center_viewport[1], 2),
        ]
        report["evidence"]["viewport_to_screen_mapping"] = {
            "scale": round(viewport_mapping["scale"], 6),
            "offset_pixels": [round(v, 2) for v in viewport_mapping["offset"]],
            "rendered_viewport_size": [
                round(v, 2) for v in viewport_mapping["rendered_size"]
            ],
            "screen_size": viewport_mapping["screen_size"],
        }
        report["evidence"]["joystick_center_screen_pixels"] = joystick_center_px

        report["subtest_errors"] = []
        for direction in ("up", "down", "left", "right"):
            try:
                result = run_direction_test(
                    folder, direction, joystick_center_px, viewport_size, screen_size, report
                )
            except Exception as direction_error:
                result = {
                    "status": "FAIL",
                    "reason": f"{type(direction_error).__name__}: {direction_error}",
                }
            report["test_status"][direction] = result["status"]
            report["evidence"][direction] = result
            if result["status"] != "PASS":
                report["subtest_errors"].append(
                    f"{direction}: {result.get('reason', 'No detailed failure reason')}"
                )
            save_report(folder, report)

        # Camera look is independent of joystick movement and must still be tested
        # even when one or more movement directions fail.
        try:
            camera_result = run_camera_test(folder, screen_size, report)
        except Exception as camera_error:
            camera_result = {
                "status": "FAIL",
                "reason": f"{type(camera_error).__name__}: {camera_error}",
            }
        report["test_status"]["camera"] = camera_result["status"]
        report["evidence"]["camera"] = camera_result
        if camera_result["status"] != "PASS":
            report["subtest_errors"].append(
                f"camera: {camera_result.get('reason', 'No detailed failure reason')}"
            )
        save_report(folder, report)

        report["test_status"]["stability"] = "PASS" if app_running(args.package) else "FAIL"
        if report["test_status"]["stability"] != "PASS":
            report["subtest_errors"].append("stability: Android game process stopped during gameplay QA")

    except Exception as exc:
        report["error"] = f"{type(exc).__name__}: {exc}"
        print(report["error"], file=sys.stderr)

    statuses = list(report["test_status"].values())
    report["overall"] = "PASS" if statuses and all(s == "PASS" for s in statuses) else "FAIL"
    report["finished_utc"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    save_report(folder, report)
    try:
        logcat = adb("logcat", "-d", "-v", "time", timeout=30).stdout
        if len(logcat) > 8 * 1024 * 1024:
            logcat = logcat[-8 * 1024 * 1024:]
        (folder / "logcat.txt").write_text(logcat, encoding="utf-8")
    except Exception as log_error:
        (folder / "logcat.txt").write_text(
            "Unable to capture Android logcat: " + str(log_error),
            encoding="utf-8",
        )
    print("DETERMINISTIC_QA_FINAL=" + json.dumps(report, ensure_ascii=False))
    return 0 if report["overall"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
