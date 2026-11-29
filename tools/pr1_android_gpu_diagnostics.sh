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
  # The emulator rotates to landscape for this project. Derive the actual
  # rotated bounds from WindowManager instead of hard-coding a device size.
  read -r TAP_X TAP_Y < <(python3 - "$OUT_DIR/window-state-before-dismissal.txt" <<'PY'
import re
import sys
text = open(sys.argv[1], encoding="utf-8", errors="replace").read()
match = re.search(r"mBounds=Rect\(0, 0 - (\d+), (\d+)\)", text)
if not match:
    raise SystemExit("Could not determine rotated display bounds for immersive prompt")
width, height = map(int, match.groups())
print(round(width * 0.80), round(height * 0.53))
PY
  )
  adb shell input tap "$TAP_X" "$TAP_Y" >> "$OUT_DIR/fullscreen-prompt-dismissal.txt" 2>&1 || true
  sleep 3
  adb shell dumpsys window windows > "$OUT_DIR/window-state-after-dismissal.txt" 2>&1 || true
  if grep -q 'ImmersiveModeConfirmation' "$OUT_DIR/window-state-after-dismissal.txt"; then
    echo "SYSTEM_FULLSCREEN_PROMPT=STILL_VISIBLE" >> "$OUT_DIR/run-summary.txt"
  else
    echo "SYSTEM_FULLSCREEN_PROMPT=DISMISSED" >> "$OUT_DIR/run-summary.txt"
  fi
else
  echo "SYSTEM_FULLSCREEN_PROMPT=NOT_PRESENT" >> "$OUT_DIR/run-summary.txt"
  adb shell dumpsys window windows > "$OUT_DIR/window-state-after-dismissal.txt" 2>&1 || true
fi

adb shell screencap -p /sdcard/pr1-gpu-diagnostic.png > "$OUT_DIR/screencap-command.txt" 2>&1 || true
adb pull /sdcard/pr1-gpu-diagnostic.png "$OUT_DIR/game-screen.png" >> "$OUT_DIR/screencap-command.txt" 2>&1 || true
adb logcat -d -v threadtime > "$OUT_DIR/logcat.txt" 2>&1 || true

grep -niE 'OpenGL API|OpenGL ES|Vulkan|renderer|vendor|SwiftShader|ANGLE|Mesa' "$OUT_DIR/logcat.txt" "$OUT_DIR/surfaceflinger.txt" > "$OUT_DIR/graphics-identification.txt" || true
grep -niE 'SceneShaderGLES3|Program linking failed|GL_MAX_FRAGMENT_UNIFORM_VECTORS' "$OUT_DIR/logcat.txt" > "$OUT_DIR/shader-link-errors.txt" || true
grep -niE 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SIGABRT|ANR in org\\.gtaghibli\\.game|Process org\\.gtaghibli\\.game.* has died|Force finishing activity org\\.gtaghibli\\.game' "$OUT_DIR/logcat.txt" > "$OUT_DIR/crash-errors.txt" || true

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

echo "DIAGNOSTIC_FAILURE_COUNT=$failures" >> "$OUT_DIR/run-summary.txt"
cat "$OUT_DIR/run-summary.txt"
exit "$failures"
