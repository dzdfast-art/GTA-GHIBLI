#!/usr/bin/env bash
set -euo pipefail

APK_PATH="${1:-build/GTA-GHIBLI-x86_64-debug.apk}"
PACKAGE_NAME="${2:-org.gtaghibli.game}"
OUTPUT_DIR="${3:-build/android-smoke}"
OBSERVATION_SECONDS=120

mkdir -p "$OUTPUT_DIR"
test -s "$APK_PATH"

capture_failure_evidence() {
  local status=$?
  if [[ "$status" -ne 0 ]]; then
    adb logcat -d -v threadtime > "$OUTPUT_DIR/logcat-failure.txt" 2>/dev/null || true
    adb shell dumpsys activity activities > "$OUTPUT_DIR/activities-failure.txt" 2>/dev/null || true
    adb shell dumpsys meminfo "$PACKAGE_NAME" > "$OUTPUT_DIR/app-meminfo-failure.txt" 2>/dev/null || true
    adb shell cat /proc/meminfo > "$OUTPUT_DIR/device-meminfo-failure.txt" 2>/dev/null || true
    adb shell screencap -p /sdcard/gta-ghibli-failure.png >/dev/null 2>&1 || true
    adb pull /sdcard/gta-ghibli-failure.png "$OUTPUT_DIR/screenshot-failure.png" >/dev/null 2>&1 || true
  fi
  return "$status"
}
trap capture_failure_evidence EXIT

adb wait-for-device
boot_completed=""
for attempt in $(seq 1 180); do
  boot_completed="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"
  if [[ "$boot_completed" == "1" ]]; then
    break
  fi
  sleep 2
done
if [[ "$boot_completed" != "1" ]]; then
  echo "FAIL: Android emulator did not finish booting." >&2
  exit 1
fi

adb shell getprop ro.product.cpu.abi | tr -d '\r' | tee "$OUTPUT_DIR/device-abi.txt"
if ! grep -qx "x86_64" "$OUTPUT_DIR/device-abi.txt"; then
  echo "FAIL: the Android emulator ABI is not x86_64." >&2
  exit 1
fi
adb shell getprop ro.build.version.sdk | tr -d '\r' | tee "$OUTPUT_DIR/android-api-level.txt"
if ! grep -qx "35" "$OUTPUT_DIR/android-api-level.txt"; then
  echo "FAIL: emulator API level is not 35." >&2
  exit 1
fi

adb install -r "$APK_PATH" 2>&1 | tee "$OUTPUT_DIR/install.txt"
adb shell am force-stop "$PACKAGE_NAME" || true
adb shell monkey -p "$PACKAGE_NAME" -c android.intent.category.LAUNCHER 1 2>&1 | tee "$OUTPUT_DIR/launch.txt"

get_app_pid() {
  adb shell pidof "$PACKAGE_NAME" 2>/dev/null | tr -d '\r' | awk '{print $1}'
}

app_pid=""
for attempt in $(seq 1 90); do
  app_pid="$(get_app_pid || true)"
  if [[ -n "$app_pid" ]]; then
    break
  fi
  sleep 1
done
if [[ -z "$app_pid" ]]; then
  echo "FAIL: GTA GHIBLI process did not start after launch." >&2
  exit 1
fi
printf 'INITIAL_PID=%s\n' "$app_pid" | tee "$OUTPUT_DIR/process.txt"

# Android may show the first-run immersive-mode confirmation over the game.
# Dismiss only the system OK control if it is actually present.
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
    raise SystemExit("System confirmation button was not found.")
match = re.search(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", button.attrib.get("bounds", ""))
if not match:
    raise SystemExit("System confirmation button bounds are unavailable.")
x1, y1, x2, y2 = map(int, match.groups())
subprocess.run(["adb", "shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2)], check=True)
PY
    break
  fi
  sleep 1
done

if [[ "$dialog_found" == "true" ]]; then
  sleep 2
  adb shell uiautomator dump /sdcard/gta-ghibli-window-after.xml >/dev/null 2>&1 || true
  adb pull /sdcard/gta-ghibli-window-after.xml "$OUTPUT_DIR/window-after.xml" >/dev/null 2>&1 || true
  if [[ -s "$OUTPUT_DIR/window-after.xml" ]] && grep -Fq 'resource-id="android:id/ok"' "$OUTPUT_DIR/window-after.xml"; then
    echo "FAIL: Android immersive-mode confirmation remained visible after dismissal." >&2
    exit 1
  fi
fi

# The candidate must remain the same live process for the complete observation.
for elapsed in $(seq 1 "$OBSERVATION_SECONDS"); do
  current_pid="$(get_app_pid || true)"
  if [[ -z "$current_pid" || "$current_pid" != "$app_pid" ]]; then
    printf 'FAIL_AT_SECOND=%s\nLAST_PID=%s\n' "$elapsed" "$current_pid" >> "$OUTPUT_DIR/process.txt"
    echo "FAIL: GTA GHIBLI process exited or was replaced during runtime observation." >&2
    exit 1
  fi
  if (( elapsed % 15 == 0 )); then
    printf 'PROCESS_ALIVE_AT_SECOND=%s\n' "$elapsed" >> "$OUTPUT_DIR/process.txt"
    {
      printf '\nELAPSED_SECONDS=%s\n' "$elapsed"
      adb shell dumpsys meminfo "$PACKAGE_NAME" 2>&1 || true
    } >> "$OUTPUT_DIR/app-memory-profile.txt"
    adb shell cat /proc/meminfo > "$OUTPUT_DIR/device-meminfo-\${elapsed}s.txt" 2>/dev/null || true
  fi
  sleep 1
done

adb shell dumpsys activity activities > "$OUTPUT_DIR/activities.txt"
if ! grep -E 'mResumedActivity|topResumedActivity' "$OUTPUT_DIR/activities.txt" | grep -Fq "$PACKAGE_NAME"; then
  echo "FAIL: GTA GHIBLI is not the resumed foreground activity after 120 seconds." >&2
  exit 1
fi

adb shell screencap -p /sdcard/gta-ghibli-android-qa.png
adb pull /sdcard/gta-ghibli-android-qa.png "$OUTPUT_DIR/screenshot.png" >/dev/null
test -s "$OUTPUT_DIR/screenshot.png"

adb logcat -d -v threadtime > "$OUTPUT_DIR/logcat-full.txt"
adb logcat -d --pid="$app_pid" -v time > "$OUTPUT_DIR/app-logcat.txt"
python3 tools/android_logcat_gate.py --input "$OUTPUT_DIR/logcat-full.txt" --package "$PACKAGE_NAME" --output "$OUTPUT_DIR/logcat-gate.json"

cat > "$OUTPUT_DIR/result.txt" <<EOF
RESULT=PASS
PACKAGE=$PACKAGE_NAME
ABI=x86_64
ANDROID_API=35
PID=$app_pid
FOREGROUND_ACTIVITY=confirmed
OBSERVATION_SECONDS=$OBSERVATION_SECONDS
SCREENSHOT=screenshot.png
LOGCAT_GATE=PASS
EOF

echo "PASS: installed, launched, remained foreground, and survived 120 seconds on Android API 35 x86_64."
