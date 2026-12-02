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

# Memory regression gate: use the exact low-swap watermark reported by Android
# in the earlier failure, and record per-process PSS/RSS/swap PSS throughout play.
MIN_SWAP_FREE_KB=189928
MIN_MEM_AVAILABLE_KB=196608
MAX_APP_PSS_KB=750000
MAX_APP_SWAP_KB=500000
OBSERVATION_SECONDS=120
MEMORY_SAMPLE_INDEX=0
SCRIPT_START_EPOCH=$(date +%s)
MEMORY_CSV="$OUTPUT_DIR/memory-samples.csv"
mkdir -p "$OUTPUT_DIR/memory"
printf 'sample,elapsed_seconds,phase,mem_total_kb,mem_available_kb,swap_total_kb,swap_free_kb,app_pss_kb,app_rss_kb,app_swap_kb_kb\n' > "$MEMORY_CSV"
app_pid=""

capture_memory_sample() {
  local phase="$1"
  local index="$MEMORY_SAMPLE_INDEX"
  local mem_file="$OUTPUT_DIR/memory/meminfo-$index.txt"
  local app_file="$OUTPUT_DIR/memory/dumpsys-meminfo-$index.txt"
  local timestamp elapsed mem_total mem_available swap_total swap_free
  local app_pss app_rss app_swap_kb

  timestamp=$(date -u +%FT%TZ)
  elapsed=$(( $(date +%s) - SCRIPT_START_EPOCH ))
  adb shell cat /proc/meminfo > "$mem_file" 2>&1 || true
  mem_total=$(awk '$1 == "MemTotal:" {print $2; exit}' "$mem_file")
  mem_available=$(awk '$1 == "MemAvailable:" {print $2; exit}' "$mem_file")
  swap_total=$(awk '$1 == "SwapTotal:" {print $2; exit}' "$mem_file")
  swap_free=$(awk '$1 == "SwapFree:" {print $2; exit}' "$mem_file")

  app_pss=""
  app_rss=""
  app_swap_kb=""
  if [[ -n "$app_pid" ]]; then
    adb shell dumpsys meminfo "$app_pid" > "$app_file" 2>&1 || true
    app_pss=$(awk 'match($0, /TOTAL PSS:[[:space:]]*[0-9,]+/) {value=substr($0, RSTART, RLENGTH); sub(/^TOTAL PSS:[[:space:]]*/, "", value); gsub(/,/, "", value); print value; exit}' "$app_file")
    app_rss=$(awk 'match($0, /TOTAL RSS:[[:space:]]*[0-9,]+/) {value=substr($0, RSTART, RLENGTH); sub(/^TOTAL RSS:[[:space:]]*/, "", value); gsub(/,/, "", value); print value; exit}' "$app_file")
    app_swap_kb=$(awk 'match($0, /TOTAL SWAP \\(KB\\):[[:space:]]*[0-9,]+/) {value=substr($0, RSTART, RLENGTH); sub(/^TOTAL SWAP \\(KB\\):[[:space:]]*/, "", value); gsub(/,/, "", value); print value; exit}' "$app_file")
  fi

  printf '%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' \
    "$MEMORY_SAMPLE_INDEX" "$elapsed" "$phase" \
    "$mem_total" "$mem_available" "$swap_total" "$swap_free" \
    "$app_pss" "$app_rss" "$app_swap_kb" >> "$MEMORY_CSV"
  MEMORY_SAMPLE_INDEX=$((MEMORY_SAMPLE_INDEX + 1))
}

capture_memory_sample "pre_launch"

adb install -r "$APK_PATH" 2>&1 | tee "$OUTPUT_DIR/install.txt"
adb shell am force-stop "$PACKAGE_NAME" || true
capture_memory_sample "installed_before_launch"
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
capture_memory_sample "process_started"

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
  if (( attempt % 5 == 0 )); then
    capture_memory_sample "waiting_for_main_ready"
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

# The QA APK deliberately spawns at Harbor City so the real terrain streamer,
# not just the boot scene, is exercised while memory is being measured.
terrain_streamed="false"
for attempt in $(seq 1 90); do
  adb logcat -d --pid="$app_pid" > "$OUTPUT_DIR/app-logcat-terrain.txt" || true
  if grep -Fq "GTA_GHIBLI_QA_TERRAIN_MEMORY_SPAWN" "$OUTPUT_DIR/app-logcat-terrain.txt" \
      && grep -Fq "GTA_GHIBLI_TERRAIN_TILE_ATTACHED" "$OUTPUT_DIR/app-logcat-terrain.txt"; then
    terrain_streamed="true"
    break
  fi
  current_pids="$(get_app_pids)"
  if [[ -z "$current_pids" ]] || ! grep -qx "$app_pid" <<< "$current_pids"; then
    adb logcat -d > "$OUTPUT_DIR/logcat-before-terrain-stream.txt" || true
    echo "FAIL: GTA GHIBLI exited before terrain streaming was observed." >&2
    exit 1
  fi
  if (( attempt % 5 == 0 )); then
    capture_memory_sample "waiting_for_terrain_stream"
  fi
  sleep 1
done
if [[ "$terrain_streamed" != "true" ]]; then
  adb logcat -d > "$OUTPUT_DIR/logcat-terrain-not-streamed.txt" || true
  echo "FAIL: QA terrain spawn or streamed terrain tile was not observed." >&2
  exit 1
fi

# Hold the player in the streamed district and sample process/system memory for
# two minutes. The main process must remain alive for every sampling interval.
for sample in $(seq 1 $((OBSERVATION_SECONDS / 5))); do
  sleep 5
  current_pids="$(get_app_pids)"
  if [[ -z "$current_pids" ]] || ! grep -qx "$app_pid" <<< "$current_pids"; then
    printf '%s\n' "$current_pids" > "$OUTPUT_DIR/pids-at-failure.txt"
    adb logcat -d > "$OUTPUT_DIR/logcat-process-exit.txt" || true
    echo "FAIL: GTA GHIBLI main process PID $app_pid disappeared during memory observation." >&2
    exit 1
  fi
  capture_memory_sample "stable_terrain_gameplay"
done
app_pids_final="$(get_app_pids)"
app_pid_after_wait="$(get_app_pid)"
if [[ -z "$app_pid_after_wait" ]] || [[ ! "$app_pid_after_wait" =~ ^[0-9]+$ ]] || ! grep -qx "$app_pid" <<< "$app_pids_final"; then
  printf '%s\n' "$app_pids_final" > "$OUTPUT_DIR/final-pids.txt"
  adb logcat -d > "$OUTPUT_DIR/logcat-process-exit.txt" || true
  echo "FAIL: GTA GHIBLI main process changed or exited during memory observation." >&2
  exit 1
fi
printf '%s\n' "$app_pids_final" > "$OUTPUT_DIR/final-pids.txt"
capture_memory_sample "observation_end"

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
adb logcat -d > "$OUTPUT_DIR/logcat-full.txt"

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
    "OBSERVATION_SECONDS=120\n"
    "FATAL_CRASH_SIGNATURES=none\n"
    f"GRAPHICS_SHADER_STATUS={graphics_status}\n"
    "SCREENSHOT=screenshot.png\n",
    encoding="utf-8",
)
print("Known SwiftShader 261-uniform backend warning recorded." if known_backend_limit else "No shader errors detected.")
PY


# Prove the memory regression gate using raw /proc/meminfo and dumpsys samples.
python3 - "$MEMORY_CSV" "$OUTPUT_DIR/memory-summary.txt" "$OUTPUT_DIR/result.txt" \
  "$OUTPUT_DIR/app-logcat.txt" "$OUTPUT_DIR/logcat-full.txt" \
  "$MIN_SWAP_FREE_KB" "$MIN_MEM_AVAILABLE_KB" "$MAX_APP_PSS_KB" \
  "$MAX_APP_SWAP_KB" "$OBSERVATION_SECONDS" <<'PY'
import csv
import re
import sys
from pathlib import Path

csv_path, summary_path, result_path, app_log_path, full_log_path = sys.argv[1:6]
min_swap_free, min_mem_available, max_app_pss, max_app_swap_kb, observation = map(int, sys.argv[6:11])
rows = list(csv.DictReader(Path(csv_path).open(newline="", encoding="utf-8")))

def number(row, key):
    value = (row.get(key) or "").strip()
    return int(value) if value.isdigit() else None

baseline = next((row for row in rows if row.get("phase") == "pre_launch"), None)
runtime = [row for row in rows if (row.get("app_pss_kb") or "").strip().isdigit()]
failures = []

if baseline is None:
    failures.append("missing_pre_launch_baseline")
else:
    initial_swap_total = number(baseline, "swap_total_kb")
    initial_swap_free = number(baseline, "swap_free_kb")
    initial_mem_available = number(baseline, "mem_available_kb")
    if initial_swap_total is None or initial_swap_total <= 0:
        failures.append("guest_swap_not_measurable")
    if initial_swap_free is None or initial_swap_free < min_swap_free:
        failures.append("emulator_baseline_swap_below_lmk_watermark")
    if initial_mem_available is None or initial_mem_available < min_mem_available:
        failures.append("emulator_baseline_available_ram_too_low")

if len(runtime) < 10:
    failures.append("insufficient_runtime_memory_samples")

swap_free_values = []
mem_available_values = []
app_pss_values = []
app_swap_kb_values = []
for row in runtime:
    mem_available = number(row, "mem_available_kb")
    swap_total = number(row, "swap_total_kb")
    swap_free = number(row, "swap_free_kb")
    app_pss = number(row, "app_pss_kb")
    app_swap_kb = number(row, "app_swap_kb_kb")

    if mem_available is None or swap_total is None or swap_free is None:
        failures.append("guest_memory_sample_incomplete")
        continue
    if swap_total <= 0:
        failures.append("guest_swap_disappeared_or_unavailable")
    if swap_free is None or swap_free < min_swap_free:
        failures.append("swap_free_crossed_android_lmk_watermark")
    if mem_available < min_mem_available:
        failures.append("available_ram_below_192_mib")
    swap_free_values.append(swap_free)
    mem_available_values.append(mem_available)

    if app_pss is None:
        failures.append("app_pss_not_measurable")
    else:
        app_pss_values.append(app_pss)
        if app_pss > max_app_pss:
            failures.append("app_pss_exceeded_750000_kb")
    if app_swap_kb is None:
        failures.append("app_swap_kb_not_measurable")
    else:
        app_swap_kb_values.append(app_swap_kb)
        if app_swap_kb > max_app_swap_kb:
            failures.append("app_swap_kb_exceeded_500000_kb")

app_log = Path(app_log_path).read_text(errors="replace")
full_log = Path(full_log_path).read_text(errors="replace")
if "GTA_GHIBLI_QA_TERRAIN_MEMORY_SPAWN" not in app_log:
    failures.append("qa_terrain_spawn_marker_missing")
tile_counts = [int(match.group(1)) for match in re.finditer(
    r"GTA_GHIBLI_TERRAIN_TILE_ATTACHED.*?count=(\d+)", app_log
)]
if not tile_counts:
    failures.append("no_terrain_tile_streamed")
if tile_counts and max(tile_counts) > 6:
    failures.append("terrain_active_tile_limit_exceeded")
if re.search(r"lowmemorykiller: Kill 'org\.gtaghibli\.game'|lmkd.*(?:kill|killed).*org\.gtaghibli\.game",
             full_log, re.IGNORECASE):
    failures.append("android_low_memory_killer_killed_game")

metrics = {
    "RESULT": "FAIL" if failures else "PASS",
    "OBSERVATION_SECONDS": observation,
    "MEMORY_SAMPLES_TOTAL": len(rows),
    "MEMORY_SAMPLES_WITH_APP": len(runtime),
    "MIN_SWAP_FREE_KB": min(swap_free_values) if swap_free_values else "UNAVAILABLE",
    "MIN_MEM_AVAILABLE_KB": min(mem_available_values) if mem_available_values else "UNAVAILABLE",
    "MAX_APP_PSS_KB": max(app_pss_values) if app_pss_values else "UNAVAILABLE",
    "MAX_APP_SWAP_KB": max(app_swap_kb_values) if app_swap_kb_values else "UNAVAILABLE",
    "TERRAIN_STREAMED_TILES_MAX": max(tile_counts) if tile_counts else 0,
    "THRESHOLD_MIN_SWAP_FREE_KB": min_swap_free,
    "THRESHOLD_MIN_MEM_AVAILABLE_KB": min_mem_available,
    "THRESHOLD_MAX_APP_PSS_KB": max_app_pss,
    "THRESHOLD_MAX_APP_SWAP_KB": max_app_swap_kb,
    "FAILURES": ";".join(sorted(set(failures))) if failures else "none",
}
Path(summary_path).write_text(
    "".join(f"{key}={value}\n" for key, value in metrics.items()),
    encoding="utf-8",
)
result = Path(result_path).read_text(errors="replace")
result = re.sub(r"^RESULT=.*$", "RESULT=" + metrics["RESULT"], result, flags=re.MULTILINE)
result = re.sub(r"^OBSERVATION_SECONDS=.*$", f"OBSERVATION_SECONDS={observation}", result, flags=re.MULTILINE)
result += (
    f"MEMORY_GATE={metrics['RESULT']}\\n"
    f"MIN_SWAP_FREE_KB={metrics['MIN_SWAP_FREE_KB']}\\n"
    f"MIN_MEM_AVAILABLE_KB={metrics['MIN_MEM_AVAILABLE_KB']}\\n"
    f"MAX_APP_PSS_KB={metrics['MAX_APP_PSS_KB']}\\n"
    f"MAX_APP_SWAP_KB={metrics['MAX_APP_SWAP_KB']}\\n"
    f"MEMORY_SAMPLES_WITH_APP={metrics['MEMORY_SAMPLES_WITH_APP']}\\n"
)
Path(result_path).write_text(result, encoding="utf-8")
if failures:
    raise SystemExit("FAIL: Android RAM/Swap telemetry did not satisfy the recorded safety gates: " +
                     ", ".join(sorted(set(failures))))
print("PASS: RAM/Swap telemetry stayed within the explicit Android memory safety gates.")
print(Path(summary_path).read_text(encoding="utf-8"))
PY

echo "PASS: GTA GHIBLI installed, streamed terrain, remained in the foreground, and passed the 120-second RAM/Swap gate on an x86_64 Android emulator."
