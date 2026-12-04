#!/usr/bin/env python3
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from android_game_loop_instrumentation import patch_manifest, patch_godot_app

A = "{http://schemas.android.com/apk/res/android}"


class GameLoopTemplatePatchTests(unittest.TestCase):
    def test_manifest_game_loop_intent_and_metadata_are_idempotent(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "AndroidManifest.xml"
            path.write_text(
                '<manifest xmlns:android="http://schemas.android.com/apk/res/android">'
                '<application><activity android:name=".GodotApp" android:exported="false">'
                '</activity></application></manifest>',
                encoding="utf-8",
            )
            patch_manifest(path)
            root = ET.parse(path).getroot()
            app = root.find("application")
            activity = app.find("activity")
            self.assertEqual(activity.get(A + "exported"), "true")
            actions = [x.get(A + "name") for x in activity.findall("intent-filter/action")]
            self.assertIn("com.google.intent.action.TEST_LOOP", actions)
            metadata = {x.get(A + "name"): x.get(A + "value") for x in app.findall("meta-data")}
            self.assertEqual(metadata["com.google.test.loops"], "1")
            self.assertEqual(metadata["com.google.test.loops.performance"], "1")
            patch_manifest(path)
            root = ET.parse(path).getroot()
            actions = root.find("application/activity").findall("intent-filter/action")
            self.assertEqual(
                sum(x.get(A + "name") == "com.google.intent.action.TEST_LOOP" for x in actions),
                1,
            )

    def test_prepare_template_uses_generated_gradle_app_source_layout(self):
        from android_game_loop_instrumentation import prepare_template

        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp) / "android" / "build"
            source_root = root / "app" / "src" / "main"
            java = source_root / "java" / "com" / "godot" / "game" / "GodotApp.java"
            java.parent.mkdir(parents=True)
            (source_root / "AndroidManifest.xml").write_text(
                '<manifest xmlns:android="http://schemas.android.com/apk/res/android">'
                '<application><activity android:name=".GodotApp" android:exported="false">'
                '</activity></application></manifest>',
                encoding="utf-8",
            )
            java.write_text(
                "package com.godot.game;\n"
                "import android.os.Bundle;\n"
                "public class GodotApp extends GodotActivity {\n"
                "  @Override public void onCreate(Bundle savedInstanceState) { super.onCreate(savedInstanceState); }\n"
                "  @Override public void onGodotMainLoopStarted() { super.onGodotMainLoopStarted(); runOnUiThread(updateWindowAppearance); }\n"
                "}\n",
                encoding="utf-8",
            )
            prepare_template(root)
            self.assertIn("GTA_GHIBLI_GAME_LOOP_INSTRUMENTATION_V1", java.read_text(encoding="utf-8"))

    def test_java_instrumentation_is_idempotent(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "GodotApp.java"
            path.write_text(
                "package com.godot.game;\n"
                "import android.os.Bundle;\n"
                "public class GodotApp extends GodotActivity {\n"
                "  @Override public void onCreate(Bundle savedInstanceState) {\n"
                "    super.onCreate(savedInstanceState);\n"
                "  }\n"
                "  @Override public void onGodotMainLoopStarted() {\n"
                "    super.onGodotMainLoopStarted();\n"
                "    runOnUiThread(updateWindowAppearance);\n"
                "  }\n"
                "}\n",
                encoding="utf-8",
            )
            patch_godot_app(path)
            source = path.read_text(encoding="utf-8")
            self.assertIn("com.google.intent.action.TEST_LOOP", source)
            self.assertIn('getMemoryStat("summary.total-swap")', source)
            self.assertIn("/proc/meminfo", source)
            self.assertIn("GTA_LOOP_DURATION_MS = 120000L", source)
            self.assertIn("initializeGhibliGameLoop();", source)
            self.assertIn("startGhibliMemorySoak", source)
            self.assertIn("boolean memAvailableReported =", source)
            self.assertIn('"NOT_REPORTED"', source)
            self.assertIn("GTA_REF_MAX_APP_SWAP_KB", source)
            first = source
            patch_godot_app(path)
            self.assertEqual(path.read_text(encoding="utf-8"), first)


if __name__ == "__main__":
    unittest.main(verbosity=2)
