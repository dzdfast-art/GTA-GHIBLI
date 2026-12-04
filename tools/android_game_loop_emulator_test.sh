#!/usr/bin/env bash
set -euo pipefail

APK_PATH="$1"
PACKAGE_NAME="$2"
OUTPUT_DIR="$3"
if [[ -z "$PACKAGE_NAME" ]]; then PACKAGE_NAME="org.gtaghibli.game.gameloop"; fi
if [[ -z "$OUTPUT_DIR" ]]; then OUTPUT_DIR="build/android-game-loop-smoke"; fi
TEST_LOOP_ACTION="com.google.intent.action.TEST_LOOP"

mkdir -p "$OUTPUT_DIR"
test -s "$APK_PATH"

adb wait-for-device
adb install -r "$APK_PATH" 2>&1 | tee "$OUTPUT_DIR/install.txt"

for scenario in 1 2; do
  echo "Starting Android Game Loop scenario $scenario."
  adb shell am force-stop "$PACKAGE_NAME" || true
  adb logcat -c
  # Use an implicit Intent exactly as Firebase Test Lab does. This verifies
  # that the exported activity-alias intent-filter resolves the action and MIME.
  adb shell am start -W \
    -a "$TEST_LOOP_ACTION" \
    -c android.intent.category.DEFAULT \
    -t application/javascript \
    -p "$PACKAGE_NAME" \
    --ei scenario "$scenario" 2>&1 | tee "$OUTPUT_DIR/scenario-$scenario-start.txt"

  finished="false"
  for attempt in $(seq 1 90); do
    adb logcat -d > "$OUTPUT_DIR/scenario-$scenario-logcat.txt"
    if grep -Fq "GTA_GHIBLI_GAME_LOOP: INTENT_RECEIVED scenario=$scenario" "$OUTPUT_DIR/scenario-$scenario-logcat.txt" \
        && grep -Fq "GTA_GHIBLI_GAME_LOOP_FINISHED scenario=$scenario status=PASS output_written=true" "$OUTPUT_DIR/scenario-$scenario-logcat.txt"; then
      finished="true"
      break
    fi
    if grep -Fq "GTA_GHIBLI_GAME_LOOP_FINISHED scenario=$scenario status=FAIL" "$OUTPUT_DIR/scenario-$scenario-logcat.txt"; then
      echo "FAIL: Game Loop scenario $scenario reported failure." >&2
      exit 1
    fi
    sleep 1
  done

  if [[ "$finished" != "true" ]]; then
    adb logcat -d > "$OUTPUT_DIR/scenario-$scenario-timeout-logcat.txt"
    echo "FAIL: scenario $scenario did not receive and finish its Android TEST_LOOP Intent." >&2
    exit 1
  fi

  grep -F "GTA_GHIBLI_GAME_LOOP: RESULT_JSON=" "$OUTPUT_DIR/scenario-$scenario-logcat.txt" \
    > "$OUTPUT_DIR/scenario-$scenario-result.jsonl"
  test -s "$OUTPUT_DIR/scenario-$scenario-result.jsonl"
done

echo "PASS: TEST_LOOP Intent filter dispatch and both in-app scenarios completed."
