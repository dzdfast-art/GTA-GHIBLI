#!/usr/bin/env bash
set -euo pipefail

APK_PATH="${1:-build/GTA-GHIBLI-x86_64-debug.apk}"
PACKAGE_NAME="${2:-org.gtaghibli.game}"
OUTPUT_DIR="${3:-build/android-smoke}"

mkdir -p "$OUTPUT_DIR"
test -s "$APK_PATH"

adb wait-for-device
boot_completed=""
for attempt in $(seq 1 90); do
  boot_completed="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"
  if [[ "$boot_completed" == "1" ]]; then
    break
  fi
  sleep 2
done
if [[ "$boot_completed" != "1" ]]; then
  echo "FAIL: Android emulator did not finish booting." >&2
  adb logcat -d > "$OUTPUT_DIR/logcat-boot-failure.txt" || true
  exit 1
fi

adb shell getprop ro.product.cpu.abi | tr -d '\r' | tee "$OUTPUT_DIR/device-abi.txt"
if ! grep -qx "x86_64" "$OUTPUT_DIR/device-abi.txt"; then
  echo "FAIL: smoke test is not running on an x86_64 Android emulator." >&2
  exit 1
fi

adb install -r "$APK_PATH" 2>&1 | tee "$OUTPUT_DIR/install.txt"
adb shell am force-stop "$PACKAGE_NAME" || true
adb shell monkey -p "$PACKAGE_NAME" -c android.intent.category.LAUNCHER 1 2>&1 | tee "$OUTPUT_DIR/launch.txt"

get_app_pid() {
  local raw_pid
  raw_pid="$(adb shell pidof "$PACKAGE_NAME" 2>/dev/null || true)"
  printf '%s' "$raw_pid" | tr -d '\r' | awk '{print $1}'
}

app_pid=""
for attempt in $(seq 1 60); do
  app_pid="$(get_app_pid)"
  if [[ -n "$app_pid" ]]; then
    break
  fi
  sleep 1
done
if [[ -z "$app_pid" ]]; then
  adb logcat -d > "$OUTPUT_DIR/logcat-no-process.txt" || true
  echo "FAIL: GTA GHIBLI process did not stay alive after launch." >&2
  exit 1
fi

# Wait for Android's delayed first-run immersive-mode confirmation and dismiss it.
dialog_found="false"
for attempt in $(seq 1 12); do
  adb shell uiautomator dump /sdcard/gta-ghibli-window.xml >/dev/null 2>&1 || true
  adb pull /sdcard/gta-ghibli-window.xml "$OUTPUT_DIR/window.xml" >/dev/null 2>&1 || true
  if [[ -s "$OUTPUT_DIR/window.xml" ]] && grep -Fq 'resource-id="android:id/ok"' "$OUTPUT_DIR/window.xml"; then
    dialog_found="true"
    python3 - "$OUTPUT_DIR/window.xml" <<'PY'
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

root = ET.parse(sys.argv[1]).getroot()
button = next((node for node in root.iter("node") if node.attrib.get("resource-id") == "android:id/ok"), None)
if button is None:
    raise SystemExit("Immersive confirmation button was not found.")
match = re.search(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", button.attrib.get("bounds", ""))
if not match:
    raise SystemExit("Could not parse immersive confirmation button bounds.")
x1, y1, x2, y2 = map(int, match.groups())
subprocess.run(["adb", "shell", "input", "tap", str((x1+x2)//2), str((y1+y2)//2)], check=True)
PY
    break
  fi
  sleep 1
done

# Verify dismissal after tapping; fail rather than capturing the Android popup as the game screen.
if [[ "$dialog_found" == "true" ]]; then
  sleep 2
  adb shell uiautomator dump /sdcard/gta-ghibli-window-after.xml >/dev/null 2>&1 || true
  adb pull /sdcard/gta-ghibli-window-after.xml "$OUTPUT_DIR/window-after.xml" >/dev/null 2>&1 || true
  if [[ -s "$OUTPUT_DIR/window-after.xml" ]] && grep -Fq 'resource-id="android:id/ok"' "$OUTPUT_DIR/window-after.xml"; then
    echo "FAIL: Android immersive-mode confirmation could not be dismissed." >&2
    adb logcat -d > "$OUTPUT_DIR/logcat-immersive-dialog.txt" || true
    exit 1
  fi
fi

sleep 20
app_pid_after_wait="$(get_app_pid)"
if [[ -z "$app_pid_after_wait" ]]; then
  adb logcat -d > "$OUTPUT_DIR/logcat-process-exit.txt" || true
  echo "FAIL: GTA GHIBLI exited during the 20-second runtime observation." >&2
  exit 1
fi

adb shell dumpsys activity activities > "$OUTPUT_DIR/activities.txt"
if ! grep -E 'mResumedActivity|topResumedActivity' "$OUTPUT_DIR/activities.txt" | grep -Fq "$PACKAGE_NAME"; then
  echo "FAIL: GTA GHIBLI is not the resumed foreground activity." >&2
  exit 1
fi

adb logcat -d --pid="$app_pid_after_wait" > "$OUTPUT_DIR/app-logcat.txt"

adb logcat -d --pid="$app_pid_after_wait" > "$OUTPUT_DIR/app-logcat.txt"

# The emulator run must be free from crashes, script errors, and shader compile/link errors.
if grep -Eiq 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SIGABRT|Process .* has died|SCRIPT ERROR:|SceneShaderGLES3: Program linking failed|Fragment shader active uniforms exceed|shader failed to compile' "$OUTPUT_DIR/app-logcat.txt"; then
  echo "FAIL: Android/Godot crash, gameplay script error, or graphics shader failure detected." >&2
  grep -E 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SIGABRT|Process .* has died|SCRIPT ERROR:|SceneShaderGLES3: Program linking failed|Fragment shader active uniforms exceed|shader failed to compile' "$OUTPUT_DIR/app-logcat.txt" > "$OUTPUT_DIR/fatal-runtime-errors.txt" || true
  exit 1
fi

adb shell screencap -p /sdcard/gta-ghibli-x86_64-smoke.png
adb pull /sdcard/gta-ghibli-x86_64-smoke.png "$OUTPUT_DIR/screenshot.png" >/dev/null
test -s "$OUTPUT_DIR/screenshot.png"

{
  echo "RESULT=PASS"
  echo "PACKAGE=$PACKAGE_NAME"
  echo "ABI=x86_64"
  echo "PID=$app_pid_after_wait"
  echo "FOREGROUND_ACTIVITY=confirmed"
  echo "OBSERVATION_SECONDS=20"
  echo "FATAL_CRASH_SIGNATURES=none"
  echo "GRAPHICS_SHADER_STATUS=clean"
  echo "SCREENSHOT=$OUTPUT_DIR/screenshot.png"
} | tee "$OUTPUT_DIR/result.txt"

echo "PASS: GTA GHIBLI installed, remained in the foreground, and passed the graphics log gate on an x86_64 Android emulator."
