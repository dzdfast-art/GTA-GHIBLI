#!/usr/bin/env python3
"""Static regression checks for the Godot Firebase Game Loop export hook."""

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
PLUGIN = ROOT / "addons/firebase_game_loop/export_plugin.gd"
CONFIG = ROOT / "addons/firebase_game_loop/plugin.cfg"
PROJECT = ROOT / "project.godot"
PRESETS = ROOT / "export_presets.cfg"

def fail(message: str) -> None:
    print(f"FAIL: {message}", file=sys.stderr)
    raise SystemExit(1)

for path in (PLUGIN, CONFIG, PROJECT, PRESETS):
    if not path.is_file():
        fail(f"required file is missing: {path.relative_to(ROOT)}")

plugin = PLUGIN.read_text(encoding="utf-8")
config = CONFIG.read_text(encoding="utf-8")
project = PROJECT.read_text(encoding="utf-8")
presets = PRESETS.read_text(encoding="utf-8")

if re.search(r"\bplatform\s*\.\s*get_name\s*\(", plugin):
    fail("unsupported platform.get_name() call remains in export plugin")

if not re.search(
    r"func\s+_supports_platform\s*\(\s*platform\s*:\s*EditorExportPlatform\s*\)"
    r"\s*->\s*bool\s*:\s*\n\s*return\s+platform\s+is\s+EditorExportPlatformAndroid",
    plugin,
):
    fail("_supports_platform() must use the EditorExportPlatformAndroid type check")

if 'script="export_plugin.gd"' not in config:
    fail("plugin.cfg does not point to export_plugin.gd")

if "res://addons/firebase_game_loop/plugin.cfg" not in project:
    fail("the editor plugin is not enabled in project.godot")

if 'name="Android Debug (ARM64)"' not in presets or 'platform="Android"' not in presets:
    fail("the Android ARM64 export preset is missing")
if 'gradle_build/use_gradle_build=true' not in presets:
    fail("Android ARM64 preset must enable Gradle Build for the manifest hooks")

if "FIREBASE_GAME_LOOP_EXPORT_PLATFORM=Android" not in plugin:
    fail("Android export activation evidence marker is missing")

if "_get_android_manifest_activity_element_contents" not in plugin:
    fail("Firebase Test Lab intent filter hook is missing")
if 'com.google.intent.action.TEST_LOOP' not in plugin:
    fail("Firebase Test Lab TEST_LOOP action is missing")
if 'application/javascript' not in plugin:
    fail("Firebase Test Lab JavaScript MIME type is missing")
if "_get_android_manifest_application_element_contents" not in plugin:
    fail("Firebase Game Loop application metadata hook is missing")
if 'com.google.test.loops' not in plugin or 'android:value="1"' not in plugin:
    fail("Firebase Game Loop scenario-count metadata is missing")

print("PASS: Firebase Game Loop export plugin uses Godot's Android platform type.")
print("PASS: unsupported platform.get_name() call is absent.")
print("PASS: plugin.cfg, editor activation, and Android ARM64 preset are connected.")
print("PASS: Firebase Test Lab TEST_LOOP intent and application metadata hooks are present.")
print("NOTE: runtime Intent handling and Firebase logFile writing still require separate validation.")
