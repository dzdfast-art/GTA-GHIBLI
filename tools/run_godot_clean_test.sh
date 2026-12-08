#!/usr/bin/env bash
set -euo pipefail

test_path="\${1:?Usage: bash tools/run_godot_clean_test.sh res://tests/example.gd}"
test_name="\${test_path##*/}"
test_name="\${test_name%.gd}"
mkdir -p build/test-logs
log_path="build/test-logs/\${test_name}.log"

set +e
godot --verbose --headless --path . --script "$test_path" 2>&1 | tee "$log_path"
godot_status="\${PIPESTATUS[0]}"
set -e

if [[ "$godot_status" -ne 0 ]]; then
  echo "FAIL: Godot test exited with status \${godot_status}: \${test_path}"
  exit "$godot_status"
fi

if grep -Eiq 'ObjectDB instances were leaked|resources still in use at exit|RID of type .* was leaked|SCRIPT ERROR:|ERROR:' "$log_path"; then
  echo "FAIL: Godot test emitted an error or left runtime objects/resources behind: \${test_path}"
  exit 1
fi

echo "PASS: \${test_path} exited without Godot errors, ObjectDB leaks, RID leaks, or resources left in use."
