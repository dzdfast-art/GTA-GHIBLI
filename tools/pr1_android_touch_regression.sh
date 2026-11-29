#!/usr/bin/env bash
set -uo pipefail

if [ "$#" -lt 1 ]; then
  echo "usage: pr1_android_touch_regression.sh OUTPUT_DIR" >&2
  exit 2
fi
OUT_DIR="$1"
mkdir -p "$OUT_DIR"
RESULT_FILE="$OUT_DIR/android-touch-regression.txt"
: > "$RESULT_FILE"
failures=0

SCREENSHOT="$OUT_DIR/game-screen.png"
if [ ! -s "$SCREENSHOT" ]; then
  echo "FAIL: no post-dismissal screenshot available for Android touch coordinate mapping." | tee -a "$RESULT_FILE"
  exit 1
fi

read -r SCREEN_W SCREEN_H < <(python3 - "$SCREENSHOT" <<'PY'
import struct
import sys
with open(sys.argv[1], "rb") as f:
    header = f.read(24)
if len(header) < 24 or header[:8] != b"\x89PNG\r\n\x1a\n":
    raise SystemExit("Invalid PNG screenshot")
print(*struct.unpack(">II", header[16:24]))
PY
)

# The project viewport is 1280x720. Convert its anchored control positions
# and drag radii to the actual landscape emulator screenshot dimensions.
read -r JOY_X JOY_Y JOY_DX JOY_DY CAM_X CAM_Y CAM_DX CAM_DY < <(python3 - "$SCREEN_W" "$SCREEN_H" <<'PY'
import sys
w, h = map(int, sys.argv[1:])
# Godot preserves the 1280x720 aspect ratio. Center the actual viewport
# inside the emulator screenshot rather than touching the side letterbox bars.
scale = min(w / 1280.0, h / 720.0)
viewport_w, viewport_h = 1280.0 * scale, 720.0 * scale
offset_x, offset_y = (w - viewport_w) / 2.0, (h - viewport_h) / 2.0
joy_x = round(offset_x + 110 * scale)
joy_y = round(offset_y + viewport_h - 110 * scale)
joy_dx = max(24, round(55 * scale))
joy_dy = max(24, round(55 * scale))
cam_x = round(offset_x + 0.82 * viewport_w)
cam_y = round(offset_y + 0.50 * viewport_h)
cam_dx = max(24, round(55 * scale))
cam_dy = max(24, round(55 * scale))
print(joy_x, joy_y, joy_dx, joy_dy, cam_x, cam_y, cam_dx, cam_dy)
PY
)

printf 'SCREEN=%sx%s\n' "$SCREEN_W" "$SCREEN_H" | tee -a "$RESULT_FILE"
printf 'JOYSTICK_CENTER=%s,%s\n' "$JOY_X" "$JOY_Y" | tee -a "$RESULT_FILE"
printf 'CAMERA_TOUCH_START=%s,%s\n' "$CAM_X" "$CAM_Y" | tee -a "$RESULT_FILE"

metric_line() {
  timeout 8s adb logcat -d -v threadtime 2>/dev/null | grep -F 'PR1_RUNTIME_METRIC|p=' | tail -n 1 || true
}

# Wait for a telemetry sample generated after the complete gesture. The
# SwiftShader software renderer may update the scene slowly, so a fixed short
# sleep can accidentally reuse a pre-gesture sample.
wait_for_post_gesture_metric() {
  local baseline="$1"
  local minimum_elapsed="$2"
  local current=""
  for attempt in $(seq 1 80); do
    current="$(metric_line)"
    if [ -n "$current" ] && python3 - "$baseline" "$current" "$minimum_elapsed" <<'PY'
from datetime import datetime
import sys

def stamp(line):
    fields = line.split()
    if len(fields) < 2:
        return None
    try:
        return datetime.strptime(fields[0] + " " + fields[1], "%m-%d %H:%M:%S.%f")
    except ValueError:
        return None

before = stamp(sys.argv[1])
after = stamp(sys.argv[2])
minimum = float(sys.argv[3])
if before is None or after is None:
    raise SystemExit(1)
if (after - before).total_seconds() < minimum:
    raise SystemExit(1)
PY
    then
      printf '%s\n' "$current"
      return 0
    fi
    sleep 0.25
  done
  return 1
}

wait_for_metric() {
  local line=""
  for attempt in $(seq 1 20); do
    line="$(metric_line)"
    if [[ "$line" == *"PR1_RUNTIME_METRIC|p="* ]]; then
      printf '%s\n' "$line"
      return 0
    fi
    sleep 0.25
  done
  return 1
}

if ! wait_for_metric > "$OUT_DIR/runtime-metric-initial.txt"; then
  echo "FAIL: runtime telemetry probe did not report player/camera state." | tee -a "$RESULT_FILE"
  exit 1
fi
echo "PASS: runtime telemetry probe found the live player and camera." | tee -a "$RESULT_FILE"

check_motion() {
  local direction="$1"
  local before="$2"
  local after="$3"
  python3 - "$direction" "$before" "$after" <<'PY'
import math
import re
import sys

direction, before_line, after_line = sys.argv[1:4]
pattern = re.compile(
    r"PR1_RUNTIME_METRIC\|p=([-+0-9.eE]+),([-+0-9.eE]+),([-+0-9.eE]+)"
    r"\|yaw=([-+0-9.eE]+)\|pitch=([-+0-9.eE]+)"
)
def parse(line):
    match = pattern.search(line)
    if not match:
        raise SystemExit("FAIL: malformed or missing runtime metric")
    return tuple(float(value) for value in match.groups())

bx, by, bz, yaw_before, pitch_before = parse(before_line)
ax, ay, az, yaw_after, pitch_after = parse(after_line)
dx, dz = ax - bx, az - bz

right = (math.cos(yaw_before), -math.sin(yaw_before))
forward = (-math.sin(yaw_before), -math.cos(yaw_before))
vectors = {
    "up": forward,
    "down": (-forward[0], -forward[1]),
    "left": (-right[0], -right[1]),
    "right": right,
}
ex, ez = vectors[direction]
along = dx * ex + dz * ez
cross = abs(dx * (-ez) + dz * ex)
yaw_change = (yaw_after - yaw_before + math.pi) % (2 * math.pi) - math.pi
pitch_change = pitch_after - pitch_before
if along < 0.10:
    raise SystemExit(f"FAIL: Android joystick {direction} displacement was only {along:.3f} m")
if cross > max(0.45, along * 0.55):
    raise SystemExit(f"FAIL: Android joystick {direction} had cross-axis drift {cross:.3f} m")
if abs(yaw_change) > 0.05 or abs(pitch_change) > 0.05:
    raise SystemExit(
        f"FAIL: Android joystick {direction} changed camera angles "
        f"(yaw {yaw_change:.3f}, pitch {pitch_change:.3f})"
    )
print(f"PASS: Android joystick {direction}: along={along:.3f}m cross={cross:.3f}m camera-stable")
PY
}

run_motion() {
  local direction="$1" end_x="$2" end_y="$3"
  local before after
  before="$(metric_line)"
  if [ -z "$before" ]; then
    echo "FAIL: no player baseline before joystick $direction." | tee -a "$RESULT_FILE"
    failures=$((failures + 1))
    return
  fi
  echo "BEGIN_ANDROID_JOYSTICK_$direction"
  timeout 7s adb shell input swipe "$JOY_X" "$JOY_Y" "$end_x" "$end_y" 5000 >> "$OUT_DIR/adb-touch-commands.txt" 2>&1 || true
  after="$(wait_for_post_gesture_metric "$before" 5.3 || true)"
  if [ -z "$after" ]; then
    echo "FAIL: no fresh player telemetry after joystick $direction within 20 seconds." | tee -a "$RESULT_FILE"
    failures=$((failures + 1))
    return
  fi
  {
    echo "JOYSTICK=$direction"
    echo "BEFORE=$before"
    echo "AFTER=$after"
  } >> "$OUT_DIR/runtime-touch-metrics.txt"
  if check_motion "$direction" "$before" "$after" >> "$RESULT_FILE" 2>&1; then
    :
  else
    failures=$((failures + 1))
  fi
}

run_motion up "$JOY_X" "$((JOY_Y - JOY_DY))"
run_motion down "$JOY_X" "$((JOY_Y + JOY_DY))"
run_motion left "$((JOY_X - JOY_DX))" "$JOY_Y"
run_motion right "$((JOY_X + JOY_DX))" "$JOY_Y"

check_camera() {
  local direction="$1"
  local before="$2"
  local after="$3"
  python3 - "$direction" "$before" "$after" <<'PY'
import math
import re
import sys

direction, before_line, after_line = sys.argv[1:4]
pattern = re.compile(r"PR1_RUNTIME_METRIC\|p=[-+0-9.eE]+,[-+0-9.eE]+,[-+0-9.eE]+\|yaw=([-+0-9.eE]+)\|pitch=([-+0-9.eE]+)")
def parse(line):
    match = pattern.search(line)
    if not match:
        raise SystemExit("FAIL: malformed or missing runtime metric")
    return tuple(float(value) for value in match.groups())

yaw_before, pitch_before = parse(before_line)
yaw_after, pitch_after = parse(after_line)
yaw_delta = (yaw_after - yaw_before + math.pi) % (2 * math.pi) - math.pi
pitch_delta = pitch_after - pitch_before
expected = {
    "left": ("yaw", 1.0),
    "right": ("yaw", -1.0),
    "up": ("pitch", 1.0),
    "down": ("pitch", -1.0),
}[direction]
axis, sign = expected
delta = yaw_delta if axis == "yaw" else pitch_delta
if delta * sign < 0.05:
    raise SystemExit(
        f"FAIL: Android camera {direction} swipe changed {axis} by {delta:.3f} rad"
    )
print(f"PASS: Android camera {direction}: {axis} delta={delta:.3f} rad")
PY
}

run_camera() {
  local direction="$1" end_x="$2" end_y="$3"
  local before after
  before="$(metric_line)"
  if [ -z "$before" ]; then
    echo "FAIL: no camera baseline before camera $direction." | tee -a "$RESULT_FILE"
    failures=$((failures + 1))
    return
  fi
  echo "BEGIN_ANDROID_CAMERA_$direction"
  timeout 7s adb shell input swipe "$CAM_X" "$CAM_Y" "$end_x" "$end_y" 5000 >> "$OUT_DIR/adb-touch-commands.txt" 2>&1 || true
  after="$(wait_for_post_gesture_metric "$before" 5.3 || true)"
  if [ -z "$after" ]; then
    echo "FAIL: no fresh camera telemetry after camera $direction within 20 seconds." | tee -a "$RESULT_FILE"
    failures=$((failures + 1))
    return
  fi
  {
    echo "CAMERA=$direction"
    echo "BEFORE=$before"
    echo "AFTER=$after"
  } >> "$OUT_DIR/runtime-touch-metrics.txt"
  if check_camera "$direction" "$before" "$after" >> "$RESULT_FILE" 2>&1; then
    :
  else
    failures=$((failures + 1))
  fi
}

run_camera left "$((CAM_X - CAM_DX))" "$CAM_Y"
run_camera right "$((CAM_X + CAM_DX))" "$CAM_Y"
run_camera up "$CAM_X" "$((CAM_Y - CAM_DY))"
run_camera down "$CAM_X" "$((CAM_Y + CAM_DY))"

if [ "$failures" -eq 0 ]; then
  echo "ANDROID_TOUCH_RESULT=PASS" | tee -a "$RESULT_FILE"
else
  echo "ANDROID_TOUCH_RESULT=FAIL" | tee -a "$RESULT_FILE"
  echo "ANDROID_TOUCH_FAILURES=$failures" | tee -a "$RESULT_FILE"
fi
exit "$failures"
