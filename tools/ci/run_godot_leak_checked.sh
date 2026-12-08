#!/usr/bin/env bash
set -euo pipefail

script_path="${1:?Usage: run_godot_leak_checked.sh res://path/to/test.gd}"
script_name="$(basename "${script_path}" .gd)"
mkdir -p build
log_file="build/${script_name}.log"

godot --headless --verbose --path . --script "${script_path}" 2>&1 | tee "${log_file}"

if grep -Eiq 'SCRIPT ERROR:|ERROR:|ObjectDB instances were leaked|resources still in use|RID of type .* was leaked|MAX_MESH_SURFACES' "${log_file}"; then
  echo "FAIL: Godot reported an ObjectDB, resource, RID, or mesh-surface lifetime diagnostic in ${script_path}."
  exit 1
fi
