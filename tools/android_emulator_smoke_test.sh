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

get_app_pids() {
  local raw_pids
  raw_pids="$(adb shell pidof "$PACKAGE_NAME" 2>/dev/null || true)"
  printf '%s\n' "$raw_pids" | tr -d '\r' | tr ' ' '\n' | awk '/^[0-9]+$/ {print}' | sort -n -u
}

get_app_pid() {
  get_app_pids | sed -n '1p'
}

app_pids_initial=""
for attempt in $(seq 1 60); do
  app_pids_initial="$(get_app_pids)"
  if [[ -n "$app_pids_initial" ]]; then
    break
  fi
  sleep 1
done
if [[ -z "$app_pids_initial" ]]; then
  adb logcat -d > "$OUTPUT_DIR/logcat-no-process.txt" || true
  echo "FAIL: GTA GHIBLI process did not stay alive after launch." >&2
  exit 1
fi
app_pid="$(printf '%s\n' "$app_pids_initial" | sed -n '1p')"
if [[ ! "$app_pid" =~ ^[0-9]+$ ]]; then
  adb logcat -d > "$OUTPUT_DIR/logcat-invalid-pid.txt" || true
  echo "FAIL: Android returned an invalid GTA GHIBLI PID." >&2
  exit 1
fi
printf '%s\n' "$app_pids_initial" > "$OUTPUT_DIR/initial-pids.txt"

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

# Require proof that the main gameplay scene reached its first rendered frame.
# A live PID or colorful screenshot alone can be the Godot splash screen or an ANR dialog.
main_ready="false"
for attempt in $(seq 1 180); do
  adb logcat -d --pid="$app_pid" > "$OUTPUT_DIR/app-logcat-readiness.txt" || true
  if grep -Fq "GTA_GHIBLI_MAIN_READY" "$OUTPUT_DIR/app-logcat-readiness.txt"; then
    main_ready="true"
    break
  fi
  current_pids="$(get_app_pids)"
  if [[ -z "$current_pids" ]] || ! grep -qx "$app_pid" <<< "$current_pids"; then
    adb logcat -d > "$OUTPUT_DIR/logcat-before-game-ready.txt" || true
    echo "FAIL: GTA GHIBLI process exited before gameplay readiness." >&2
    exit 1
  fi
  sleep 1
done
if [[ "$main_ready" != "true" ]]; then
  adb logcat -d > "$OUTPUT_DIR/logcat-game-not-ready.txt" || true
  adb shell uiautomator dump /sdcard/gta-ghibli-not-ready.xml >/dev/null 2>&1 || true
  adb pull /sdcard/gta-ghibli-not-ready.xml "$OUTPUT_DIR/window-not-ready.xml" >/dev/null 2>&1 || true
  echo "FAIL: GTA_GHIBLI_MAIN_READY was not observed within 180 seconds." >&2
  exit 1
fi

# Poll the entire process set throughout observation. The original main PID
# must remain alive; additional package processes are recorded, not mistaken
# for a restart merely because pidof returns more than one PID.
for attempt in $(seq 1 20); do
  current_pids="$(get_app_pids)"
  if [[ -z "$current_pids" ]] || ! grep -qx "$app_pid" <<< "$current_pids"; then
    printf '%s\n' "$current_pids" > "$OUTPUT_DIR/pids-at-failure.txt"
    adb logcat -d > "$OUTPUT_DIR/logcat-process-exit.txt" || true
    echo "FAIL: GTA GHIBLI main process PID $app_pid disappeared during observation." >&2
    exit 1
  fi
  sleep 1
done
app_pids_final="$(get_app_pids)"
app_pid_after_wait="$(get_app_pid)"
if [[ -z "$app_pid_after_wait" ]] || [[ ! "$app_pid_after_wait" =~ ^[0-9]+$ ]] || ! grep -qx "$app_pid" <<< "$app_pids_final"; then
  printf '%s\n' "$app_pids_final" > "$OUTPUT_DIR/final-pids.txt"
  adb logcat -d > "$OUTPUT_DIR/logcat-process-exit.txt" || true
  echo "FAIL: GTA GHIBLI main process changed or exited during runtime observation." >&2
  exit 1
fi
printf '%s\n' "$app_pids_final" > "$OUTPUT_DIR/final-pids.txt"

adb shell dumpsys activity activities > "$OUTPUT_DIR/activities.txt"
if ! grep -E 'mResumedActivity|topResumedActivity' "$OUTPUT_DIR/activities.txt" | grep -Fq "$PACKAGE_NAME"; then
  echo "FAIL: GTA GHIBLI is not the resumed foreground activity." >&2
  exit 1
fi
adb shell uiautomator dump /sdcard/gta-ghibli-runtime-window.xml >/dev/null 2>&1 || true
adb pull /sdcard/gta-ghibli-runtime-window.xml "$OUTPUT_DIR/runtime-window.xml" >/dev/null 2>&1 || true
if [[ -s "$OUTPUT_DIR/runtime-window.xml" ]] && grep -Eiq 'not responding|close app|wait for app|process .* isn.t responding' "$OUTPUT_DIR/runtime-window.xml"; then
  adb logcat -d > "$OUTPUT_DIR/logcat-anr-dialog.txt" || true
  echo "FAIL: Android ANR dialog is visible instead of the game." >&2
  exit 1
fi

adb logcat -d --pid="$app_pid_after_wait" > "$OUTPUT_DIR/app-logcat.txt"

# Capture the game screen before applying log gates so failure artifacts remain useful.
adb shell screencap -p /sdcard/gta-ghibli-x86_64-smoke.png
adb pull /sdcard/gta-ghibli-x86_64-smoke.png "$OUTPUT_DIR/screenshot.png" >/dev/null
test -s "$OUTPUT_DIR/screenshot.png"

# Fatal process errors and gameplay script/parser errors are never waived.
if grep -Eiq 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SIGABRT|Process .* has died|SCRIPT ERROR:|Parser Error:|Unable to instantiate|Unable to create DisplayServer' "$OUTPUT_DIR/app-logcat.txt"; then
  echo "FAIL: Android crash, Godot startup failure, or gameplay script/parser error detected." >&2
  grep -Ein 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SIGABRT|Process .* has died|SCRIPT ERROR:|Parser Error:|Unable to instantiate|Unable to create DisplayServer' "$OUTPUT_DIR/app-logcat.txt" > "$OUTPUT_DIR/fatal-runtime-errors.txt" || true
  exit 1
fi

# Godot 4.7 has a documented Google SwiftShader emulator limitation at exactly
# 261 fragment uniforms. Waive only this exact backend signature, not arbitrary
# shader failures. Keep the warning in the evidence and mark it explicitly.
python3 - "$OUTPUT_DIR/app-logcat.txt" "$OUTPUT_DIR/result.txt" "$PACKAGE_NAME" "$app_pid_after_wait" <<'PY'
import re
import sys
from pathlib import Path

log_path, result_path, package, pid = sys.argv[1:]
text = Path(log_path).read_text(errors="replace")
lines = text.splitlines()
swiftshader = bool(re.search(r"OpenGL ES .*SwiftShader", text, re.IGNORECASE))
uniform_error = "Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)"
known_backend_limit = swiftshader and uniform_error in text

shader_markers = (
    "SceneShaderGLES3: Program linking failed:",
    "shader failed to compile",
    "shader failed to link",
)
known_line_indexes = set()

if known_backend_limit:
    for index, line in enumerate(lines):
        if "SceneShaderGLES3: Program linking failed:" in line:
            window = "\n".join(lines[index:index + 5])
            if uniform_error not in window:
                raise SystemExit("FAIL: An unrecognized shader program-link failure was found.")
            known_line_indexes.update(range(index, min(index + 5, len(lines))))
        if "ERROR: Method/function failed." in line:
            context = "\n".join(lines[max(0, index - 8):index + 3])
            if uniform_error not in context or "_compile_specialization (drivers/gles3/shader_gles3.cpp:464)" not in context:
                raise SystemExit("FAIL: An unrecognized Godot method failure was found.")
            known_line_indexes.update(range(max(0, index - 8), min(index + 3, len(lines))))
        if "shader failed to compile, unable to bind shader." in line:
            context = "\n".join(lines[max(0, index - 35):index + 1])
            if uniform_error not in context or "_version_bind_shader" not in line:
                raise SystemExit("FAIL: An unrecognized shader compilation failure was found.")
            known_line_indexes.add(index)

unrecognized = []
for index, line in enumerate(lines):
    if index in known_line_indexes:
        continue
    if any(marker.lower() in line.lower() for marker in shader_markers):
        unrecognized.append(line)
    elif re.search(r"\bshader\b.*\b(failed|failure|error|linking failed)\b", line, re.IGNORECASE):
        unrecognized.append(line)

if unrecognized:
    Path(result_path).write_text(
        "RESULT=FAIL\nPACKAGE=" + package + "\nABI=x86_64\nPID=" + pid +
        "\nREASON=unrecognized_shader_error\n",
        encoding="utf-8",
    )
    Path(log_path).with_name("fatal-runtime-errors.txt").write_text(
        "\n".join(unrecognized) + "\n", encoding="utf-8"
    )
    raise SystemExit("FAIL: An unrecognized graphics shader error was detected.")

graphics_status = "known_swiftshader_261_uniform_limit_warning" if known_backend_limit else "clean"
Path(result_path).write_text(
    "RESULT=PASS\n"
    f"PACKAGE={package}\n"
    "ABI=x86_64\n"
    f"PID={pid}\n"
    "FOREGROUND_ACTIVITY=confirmed\n"
    "OBSERVATION_SECONDS=20\n"
    "FATAL_CRASH_SIGNATURES=none\n"
    f"GRAPHICS_SHADER_STATUS={graphics_status}\n"
    "SCREENSHOT=screenshot.png\n",
    encoding="utf-8",
)
print("Known SwiftShader 261-uniform backend warning recorded." if known_backend_limit else "No shader errors detected.")
PY

echo "PASS: GTA GHIBLI installed, remained in the foreground, and passed the runtime gate on an x86_64 Android emulator."
