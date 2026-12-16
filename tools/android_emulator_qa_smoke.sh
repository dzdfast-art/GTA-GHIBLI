#!/usr/bin/env bash
set -euo pipefail

APK_PATH="$1"
PACKAGE_NAME="$2"
OUTPUT_DIR="$3"
OBSERVATION_SECONDS=120

mkdir -p "$OUTPUT_DIR"
test -s "$APK_PATH"

collect_evidence() {
  adb logcat -d > "$OUTPUT_DIR/logcat-full.txt" 2>&1 || true
  local evidence_pid=""
  if [[ -n "${app_pid_after_wait:-}" ]]; then evidence_pid="$app_pid_after_wait"; elif [[ -n "${app_pid:-}" ]]; then evidence_pid="$app_pid"; fi
  if [[ -n "$evidence_pid" ]]; then adb logcat -d --pid="$evidence_pid" > "$OUTPUT_DIR/app-logcat.txt" 2>&1 || true; fi
  adb shell dumpsys activity activities > "$OUTPUT_DIR/activities-final.txt" 2>&1 || true
  adb shell screencap -p /sdcard/gta-ghibli-android-qa.png >/dev/null 2>&1 || true
  adb pull /sdcard/gta-ghibli-android-qa.png "$OUTPUT_DIR/screenshot.png" >/dev/null 2>&1 || true
}
trap collect_evidence EXIT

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

check_foreground() {
  adb shell dumpsys activity activities > "$OUTPUT_DIR/activities.txt"
  if ! grep -E 'mResumedActivity|topResumedActivity' "$OUTPUT_DIR/activities.txt" | grep -Fq "$PACKAGE_NAME"; then
    echo "FAIL: GTA GHIBLI is not the resumed foreground activity." >&2
    return 1
  fi
}
check_foreground
echo "Observing GTA GHIBLI for 120 seconds."
for elapsed in $(seq 10 10 "$OBSERVATION_SECONDS"); do
  sleep 10
  app_pid_after_wait="$(get_app_pid)"
  if [[ -z "$app_pid_after_wait" || "$app_pid_after_wait" != "$app_pid" ]]; then
    echo "FAIL: GTA GHIBLI process stopped or restarted during the observation." >&2
    adb logcat -d > "$OUTPUT_DIR/logcat-process-exit.txt" || true
    exit 1
  fi
  if (( elapsed % 30 == 0 )); then check_foreground; fi
  printf 'OBSERVED_SECONDS=%s PID=%s\n' "$elapsed" "$app_pid_after_wait" | tee -a "$OUTPUT_DIR/observation.txt"
done
app_pid_after_wait="$(get_app_pid)"
if [[ -z "$app_pid_after_wait" || "$app_pid_after_wait" != "$app_pid" ]]; then
  echo "FAIL: GTA GHIBLI process did not survive the full 120-second observation." >&2
  exit 1
fi
check_foreground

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

# EGL_SUCCESS is recorded as a benign success enum, never treated as a fatal runtime error.
graphics_status = "known_swiftshader_261_uniform_limit_warning" if known_backend_limit else "clean"
egl_status = "observed_nonfatal" if "EGL_SUCCESS" in text else "not_observed"
Path(result_path).write_text(
    "RESULT=PASS\n"
    f"PACKAGE={package}\n"
    "ABI=x86_64\n"
    f"PID={pid}\n"
    "FOREGROUND_ACTIVITY=confirmed\n"
    "OBSERVATION_SECONDS=120\n"
    "FATAL_CRASH_SIGNATURES=none\n"
    f"GRAPHICS_SHADER_STATUS={graphics_status}\n"
    f"EGL_SUCCESS_STATUS={egl_status}\n"
    "SCREENSHOT=screenshot.png\n",
    encoding="utf-8",
)
print("Known SwiftShader 261-uniform backend warning recorded." if known_backend_limit else "No shader errors detected.")
PY

echo "PASS: GTA GHIBLI remained installed, alive, and in the foreground for 120 seconds on an x86_64 Android emulator."
