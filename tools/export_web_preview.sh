#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT_DIR="${1:-build/web}"

cd "$REPO_ROOT"
mkdir -p "$OUTPUT_DIR"
godot --headless --path "$REPO_ROOT" --export-release "Web Preview" "$OUTPUT_DIR/index.html"

# The page loads this guard as an external script. Godot's include_filter packs
# project resources into the PCK, so explicitly copy the script beside index.html.
install -D -m 0644 \
  "$REPO_ROOT/scripts/web/voice_fetch_redirect_guard.js" \
  "$OUTPUT_DIR/scripts/web/voice_fetch_redirect_guard.js"
cmp "$REPO_ROOT/scripts/web/voice_fetch_redirect_guard.js" \
  "$OUTPUT_DIR/scripts/web/voice_fetch_redirect_guard.js"
echo "PASS: Web export and external voice fetch guard are staged in $OUTPUT_DIR"
