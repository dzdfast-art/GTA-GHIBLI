#!/usr/bin/env bash
set -uo pipefail

APK_PATH="${1:?usage: pr1_android_gpu_diagnostics.sh APK PACKAGE_ID OUTPUT_DIR}"
PACKAGE_ID="${2:?missing Android package ID}"
OUT_DIR="${3:?missing output directory}"
mkdir -p "$OUT_DIR"

failures=0
{
  echo "VERIFY_SCOPE=PR1_MERGE_COMMIT"
  echo "EXPECTED_BASE_COMMIT=115d18820bdd0b464488564b7a04518d78fc6523"
  echo "TEST_COMMIT=${GITHUB_SHA:-unknown}"
  echo "GPU_MODE=${ANDROID_EMULATOR_GPU_MODE:-unknown}"
  echo "PACKAGE_ID=$PACKAGE_ID"
  echo "APK_PATH=$APK_PATH"
  echo "APK_BYTES=$(stat -c%s "$APK_PATH" 2>/dev/null || echo unavailable)"
  echo "CAPTURED_AT_UTC=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
} > "$OUT_DIR/run-summary.txt"

adb wait-for-device
adb shell getprop ro.build.version.release > "$OUT_DIR/android-version.txt" 2>&1 || true
adb shell getprop ro.build.version.sdk >> "$OUT_DIR/android-version.txt" 2>&1 || true
adb shell getprop ro.product.cpu.abi > "$OUT_DIR/android-abi.txt" 2>&1 || true
adb shell wm size > "$OUT_DIR/screen-size.txt" 2>&1 || true
adb shell wm density > "$OUT_DIR/screen-density.txt" 2>&1 || true
adb shell dumpsys SurfaceFlinger > "$OUT_DIR/surfaceflinger.txt" 2>&1 || true
adb shell getprop > "$OUT_DIR/android-properties.txt" 2>&1 || true

adb logcat -c || true
adb install -r "$APK_PATH" > "$OUT_DIR/install.txt" 2>&1
if [ $? -ne 0 ]; then
  echo "INSTALL_RESULT=FAIL" >> "$OUT_DIR/run-summary.txt"
  cat "$OUT_DIR/install.txt"
  exit 10
fi
echo "INSTALL_RESULT=PASS" >> "$OUT_DIR/run-summary.txt"

adb shell settings put secure immersive_mode_confirmations confirmed > "$OUT_DIR/immersive-confirmation-setting.txt" 2>&1 || true
adb shell settings get secure immersive_mode_confirmations >> "$OUT_DIR/immersive-confirmation-setting.txt" 2>&1 || true
adb shell am force-stop "$PACKAGE_ID" >/dev/null 2>&1 || true
adb shell monkey -p "$PACKAGE_ID" -c android.intent.category.LAUNCHER 1 > "$OUT_DIR/launch.txt" 2>&1
sleep 30

PID="$(adb shell pidof "$PACKAGE_ID" 2>/dev/null | tr -d '\r' || true)"
{
  echo "APP_PID=${PID:-none}"
  if [ -n "$PID" ]; then echo "APP_PROCESS_ALIVE=YES"; else echo "APP_PROCESS_ALIVE=NO"; fi
} >> "$OUT_DIR/run-summary.txt"

adb shell dumpsys activity activities > "$OUT_DIR/activity-state.txt" 2>&1 || true
adb shell dumpsys window windows > "$OUT_DIR/window-state-before-dismissal.txt" 2>&1 || true
adb shell screencap -p /sdcard/pr1-gpu-initial.png > "$OUT_DIR/screencap-initial-command.txt" 2>&1 || true
adb pull /sdcard/pr1-gpu-initial.png "$OUT_DIR/game-screen-before-dismissal.png" >> "$OUT_DIR/screencap-initial-command.txt" 2>&1 || true

if grep -q 'ImmersiveModeConfirmation' "$OUT_DIR/window-state-before-dismissal.txt"; then
  echo "SYSTEM_FULLSCREEN_PROMPT=DETECTED" >> "$OUT_DIR/run-summary.txt"
  adb shell uiautomator dump --compressed /sdcard/pr1-ui.xml > "$OUT_DIR/uiautomator-dump.txt" 2>&1 || true
  adb pull /sdcard/pr1-ui.xml "$OUT_DIR/ui-hierarchy.xml" >> "$OUT_DIR/uiautomator-dump.txt" 2>&1 || true

  # Prefer the accessibility node bounds for the exact system "Got it" button.
  COORDS="$(python3 - "$OUT_DIR/ui-hierarchy.xml" <<'PY'
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
path = Path(sys.argv[1])
if path.is_file():
    try:
        root = ET.parse(path).getroot()
        for node in root.iter("node"):
            text = node.attrib.get("text", "").strip().casefold()
            desc = node.attrib.get("content-desc", "").strip().casefold()
            if text in {"got it", "ok"} or desc in {"got it", "ok"}:
                match = re.fullmatch(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", node.attrib.get("bounds", ""))
                if match:
                    x1, y1, x2, y2 = map(int, match.groups())
                    print((x1 + x2) // 2, (y1 + y2) // 2)
                    raise SystemExit(0)
    except (ET.ParseError, OSError):
        pass
print("-1 -1")
PY
)"
  read -r TAP_X TAP_Y <<< "$COORDS"
  if [ "$TAP_X" -lt 0 ] || [ "$TAP_Y" -lt 0 ]; then
    # Pixel position measured from the captured Android 15 landscape system dialog.
    read -r TAP_X TAP_Y < <(python3 - "$OUT_DIR/window-state-before-dismissal.txt" <<'PY'
import re
import sys
text = open(sys.argv[1], encoding="utf-8", errors="replace").read()
match = re.search(r"mBounds=Rect\(0, 0 - (\d+), (\d+)\)", text)
if not match:
    raise SystemExit("Could not determine rotated display bounds for immersive prompt")
width, height = map(int, match.groups())
print(round(width * 0.725), round(height * 0.445))
PY
    )
    echo "DISMISSAL_METHOD=measured_dialog_button_fallback" >> "$OUT_DIR/run-summary.txt"
  else
    echo "DISMISSAL_METHOD=accessibility_button_bounds" >> "$OUT_DIR/run-summary.txt"
  fi
  adb shell input tap "$TAP_X" "$TAP_Y" >> "$OUT_DIR/fullscreen-prompt-dismissal.txt" 2>&1 || true
  sleep 3
  adb shell dumpsys window windows > "$OUT_DIR/window-state-after-dismissal.txt" 2>&1 || true
  if grep -q 'ImmersiveModeConfirmation' "$OUT_DIR/window-state-after-dismissal.txt"; then
    # A focused ENTER event is a final harmless fallback for the system dialog.
    adb shell input keyevent 66 >> "$OUT_DIR/fullscreen-prompt-dismissal.txt" 2>&1 || true
    sleep 2
    adb shell dumpsys window windows > "$OUT_DIR/window-state-after-dismissal.txt" 2>&1 || true
  fi
  if grep -q 'ImmersiveModeConfirmation' "$OUT_DIR/window-state-after-dismissal.txt"; then
    echo "SYSTEM_FULLSCREEN_PROMPT=STILL_VISIBLE" >> "$OUT_DIR/run-summary.txt"
    IMMERSIVE_PROMPT_FAILED=1
  else
    echo "SYSTEM_FULLSCREEN_PROMPT=DISMISSED" >> "$OUT_DIR/run-summary.txt"
    IMMERSIVE_PROMPT_FAILED=0
  fi
else
  echo "SYSTEM_FULLSCREEN_PROMPT=NOT_PRESENT" >> "$OUT_DIR/run-summary.txt"
  echo "DISMISSAL_METHOD=not_needed" >> "$OUT_DIR/run-summary.txt"
  adb shell dumpsys window windows > "$OUT_DIR/window-state-after-dismissal.txt" 2>&1 || true
  IMMERSIVE_PROMPT_FAILED=0
fi

adb shell screencap -p /sdcard/pr1-gpu-diagnostic.png > "$OUT_DIR/screencap-command.txt" 2>&1 || true
adb pull /sdcard/pr1-gpu-diagnostic.png "$OUT_DIR/game-screen.png" >> "$OUT_DIR/screencap-command.txt" 2>&1 || true

if bash -n tools/pr1_android_touch_regression.sh; then
  if ! bash tools/pr1_android_touch_regression.sh "$OUT_DIR"; then
    echo "ANDROID_TOUCH_RESULT=FAIL" | tee -a "$OUT_DIR/run-summary.txt"
    failures=$((failures + 1))
  fi
else
  echo "ANDROID_TOUCH_RESULT=SCRIPT_SYNTAX_FAIL" | tee -a "$OUT_DIR/run-summary.txt"
  failures=$((failures + 1))
fi

adb shell screencap -p /sdcard/pr1-gpu-final.png > "$OUT_DIR/screencap-final-command.txt" 2>&1 || true
adb pull /sdcard/pr1-gpu-final.png "$OUT_DIR/game-screen-final.png" >> "$OUT_DIR/screencap-final-command.txt" 2>&1 || true
adb logcat -d -v threadtime > "$OUT_DIR/logcat.txt" 2>&1 || true

grep -niE 'OpenGL API|OpenGL ES|Vulkan|renderer|vendor|SwiftShader|ANGLE|Mesa' "$OUT_DIR/logcat.txt" "$OUT_DIR/surfaceflinger.txt" > "$OUT_DIR/graphics-identification.txt" || true
grep -niE 'SceneShaderGLES3|Program linking failed|GL_MAX_FRAGMENT_UNIFORM_VECTORS|shader failed to compile' "$OUT_DIR/logcat.txt" > "$OUT_DIR/shader-link-errors.txt" || true
{
  grep -niE 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SIGABRT' "$OUT_DIR/logcat.txt" || true
  grep -niF "ANR in $PACKAGE_ID" "$OUT_DIR/logcat.txt" || true
  grep -niF "Process $PACKAGE_ID" "$OUT_DIR/logcat.txt" | grep -i 'has died' || true
  grep -niF "Force finishing activity $PACKAGE_ID" "$OUT_DIR/logcat.txt" || true
} > "$OUT_DIR/crash-errors.txt"

if [ -z "$PID" ]; then
  echo "FAIL: Android package process was not alive after 30 seconds." | tee -a "$OUT_DIR/run-summary.txt"
  failures=$((failures + 1))
else
  echo "PASS: package process remained alive for the 30-second observation window." >> "$OUT_DIR/run-summary.txt"
fi

if [ -s "$OUT_DIR/shader-link-errors.txt" ]; then
  echo "SHADER_LINK_RESULT=FAIL" | tee -a "$OUT_DIR/run-summary.txt"
  echo "FAIL: OpenGL shader-link diagnostics were found. They are preserved in shader-link-errors.txt." | tee -a "$OUT_DIR/run-summary.txt"
  failures=$((failures + 1))
else
  echo "SHADER_LINK_RESULT=NO_MATCHING_ERROR_IN_CAPTURED_LOG" >> "$OUT_DIR/run-summary.txt"
fi

if [ -s "$OUT_DIR/crash-errors.txt" ]; then
  echo "CRASH_RESULT=FAIL" | tee -a "$OUT_DIR/run-summary.txt"
  failures=$((failures + 1))
else
  echo "CRASH_RESULT=NO_MATCHING_CRASH_IN_CAPTURED_LOG" >> "$OUT_DIR/run-summary.txt"
fi

if [ -s "$OUT_DIR/game-screen.png" ]; then
  echo "SCREENSHOT_CAPTURE=PASS" >> "$OUT_DIR/run-summary.txt"
  echo "WORLD_VISIBILITY=REQUIRES_VISUAL_REVIEW" >> "$OUT_DIR/run-summary.txt"
else
  echo "SCREENSHOT_CAPTURE=FAIL" | tee -a "$OUT_DIR/run-summary.txt"
  echo "WORLD_VISIBILITY=NOT_PROVEN" >> "$OUT_DIR/run-summary.txt"
  failures=$((failures + 1))
fi

if [ "$IMMERSIVE_PROMPT_FAILED" -eq 1 ]; then
  echo "FAIL: Android immersive confirmation remained above the game." | tee -a "$OUT_DIR/run-summary.txt"
  failures=$((failures + 1))
fi

# Record the renderer and actual ANGLE/Vulkan/GPU device reported by Godot.
python3 - "$OUT_DIR/logcat.txt" "$OUT_DIR/run-summary.txt" <<'PY'
import re
import sys
from pathlib import Path
log = Path(sys.argv[1]).read_text(encoding="utf-8", errors="replace")
summary = Path(sys.argv[2])
renderer = "unknown"
api = "unknown"
vendor = "unknown"
device = "unknown"
for line in log.splitlines():
    match = re.search(r"renderer:\s*([A-Za-z0-9_]+)\s*\(ProjectSettings\)", line)
    if match:
        renderer = match.group(1)
    if "OpenGL API " in line and "Using Device:" in line:
        tail = line.split("OpenGL API ", 1)[1]
        api_part, device_part = tail.split(" - Compatibility - Using Device:", 1)
        api = api_part.strip()
        device_part = device_part.strip()
        if " - " in device_part:
            vendor, device = [part.strip() for part in device_part.split(" - ", 1)]
        else:
            vendor = device_part
if "SwiftShader" in device or "SwiftShader" in vendor:
    backend = "ANGLE_VULKAN_SWIFTSHADER" if "ANGLE" in device else "SWIFTSHADER"
elif "ANGLE" in device or "ANGLE" in api:
    backend = "ANGLE"
elif "Vulkan" in api:
    backend = "VULKAN"
elif api != "unknown":
    backend = "OPENGL_ES"
else:
    backend = "unknown"
shader_count = len(re.findall(
    r"SceneShaderGLES3: Program linking failed|Fragment shader active uniforms exceed|GL_MAX_FRAGMENT_UNIFORM_VECTORS|shader failed to compile",
    log, re.IGNORECASE))
with summary.open("a", encoding="utf-8") as out:
    out.write(f"GODOT_RENDERER={renderer}\n")
    out.write(f"OPENGL_VERSION={api}\n")
    out.write(f"GPU_VENDOR={vendor}\n")
    out.write(f"GPU_DEVICE={device}\n")
    out.write(f"GRAPHICS_BACKEND={backend}\n")
    out.write(f"SHADER_ERRORS={shader_count}\n")
PY

if ! grep -Fq "$PACKAGE_ID/" "$OUT_DIR/activity-state.txt"; then
  echo "FAIL: GTA GHIBLI did not remain in the captured foreground activity state." | tee -a "$OUT_DIR/run-summary.txt"
  failures=$((failures + 1))
fi

echo "DIAGNOSTIC_FAILURE_COUNT=$failures" >> "$OUT_DIR/run-summary.txt"
cat "$OUT_DIR/run-summary.txt"
exit "$failures"
