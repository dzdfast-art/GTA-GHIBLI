#!/usr/bin/env python3
"""Create an isolated Godot Android Gradle source template for Firebase Game Loop."""
from __future__ import annotations

import argparse
import hashlib
import os
import shutil
import tempfile
import zipfile
from pathlib import Path
import xml.etree.ElementTree as ET

ANDROID_NS = "http://schemas.android.com/apk/res/android"
MANIFEST_SUFFIX = "src/main/AndroidManifest.xml"
JAVA_SUFFIX = "src/main/java/com/godot/game/GameLoopBridge.java"
ACTION = "com.google.intent.action.TEST_LOOP"

ET.register_namespace("android", ANDROID_NS)


def android_attr(name: str) -> str:
    return f"{{{ANDROID_NS}}}{name}"


def add_metadata(application: ET.Element, name: str, value: str) -> None:
    for item in application.findall("meta-data"):
        if item.get(android_attr("name")) == name:
            item.set(android_attr("value"), value)
            return
    ET.SubElement(application, "meta-data", {
        android_attr("name"): name,
        android_attr("value"): value,
    })


def patch_manifest(data: bytes) -> bytes:
    root = ET.fromstring(data)
    application = root.find("application")
    if application is None:
        raise RuntimeError("Godot Android manifest has no application element.")

    add_metadata(application, "org.godotengine.plugin.v2.GameLoopBridge",
                 "com.godot.game.GameLoopBridge")
    add_metadata(application, "com.google.test.loops", "2")

    alias_name = ".GameLoopActivity"
    for alias in application.findall("activity-alias"):
        if alias.get(android_attr("name")) == alias_name:
            application.remove(alias)

    alias = ET.SubElement(application, "activity-alias", {
        android_attr("name"): alias_name,
        android_attr("targetActivity"): ".GodotApp",
        android_attr("exported"): "true",
    })
    intent_filter = ET.SubElement(alias, "intent-filter")
    ET.SubElement(intent_filter, "action", {android_attr("name"): ACTION})
    ET.SubElement(intent_filter, "category", {
        android_attr("name"): "android.intent.category.DEFAULT",
    })
    ET.SubElement(intent_filter, "data", {
        android_attr("mimeType"): "application/javascript",
    })
    return ET.tostring(root, encoding="utf-8", xml_declaration=True)


GAME_LOOP_BRIDGE_SOURCE = r'''package com.godot.game;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.util.Log;
import android.view.View;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

import java.io.IOException;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;

/** Native receiver for Firebase Test Lab Game Loop intents. */
public final class GameLoopBridge extends GodotPlugin {
    public static final String ACTION_TEST_LOOP = "com.google.intent.action.TEST_LOOP";
    private static final String TAG = "GTA_GHIBLI_GAME_LOOP";

    private volatile Activity activity;
    private volatile boolean active;
    private volatile int scenario;
    @Nullable
    private volatile Uri outputUri;

    public GameLoopBridge(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "GameLoopBridge";
    }

    @Nullable
    @Override
    public View onMainCreate(@Nullable Activity hostActivity) {
        activity = hostActivity;
        if (hostActivity == null) {
            return null;
        }

        Intent intent = hostActivity.getIntent();
        if (intent != null && ACTION_TEST_LOOP.equals(intent.getAction())) {
            active = true;
            scenario = intent.getIntExtra("scenario", 0);
            outputUri = intent.getData();
            Log.i(TAG, "INTENT_RECEIVED scenario=" + scenario
                    + " output_uri_present=" + (outputUri != null));
        }
        return null;
    }

    @UsedByGodot
    public boolean isGameLoopActive() {
        return active;
    }

    @UsedByGodot
    public int getScenario() {
        return scenario;
    }

    @UsedByGodot
    public boolean writeResult(String json) {
        Activity hostActivity = activity;
        if (!active || hostActivity == null || json == null) {
            Log.e(TAG, "RESULT_WRITE_FAILED reason=bridge_not_ready");
            return false;
        }

        Log.i(TAG, "RESULT_JSON=" + json);
        Uri uri = outputUri;
        if (uri == null) {
            // Local emulator smoke tests do not supply the Test Lab output URI.
            Log.i(TAG, "RESULT_OUTPUT=logcat_only");
            return true;
        }

        try (OutputStream stream = hostActivity.getContentResolver().openOutputStream(uri, "w")) {
            if (stream == null) {
                Log.e(TAG, "RESULT_WRITE_FAILED reason=content_resolver_returned_null");
                return false;
            }
            stream.write(json.getBytes(StandardCharsets.UTF_8));
            stream.flush();
            Log.i(TAG, "RESULT_OUTPUT=content_uri");
            return true;
        } catch (IOException exception) {
            Log.e(TAG, "RESULT_WRITE_FAILED reason=io_exception", exception);
            return false;
        }
    }

    @UsedByGodot
    public boolean finishGameLoop() {
        Activity hostActivity = activity;
        if (!active || hostActivity == null) {
            Log.e(TAG, "FINISH_FAILED reason=bridge_not_ready");
            return false;
        }
        Log.i(TAG, "FINISH_REQUESTED scenario=" + scenario);
        runOnHostThread(hostActivity::finish);
        return true;
    }
}
'''


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--gradle-project-dir", type=Path, default=Path("android/game_loop"))
    args = parser.parse_args()

    source = args.source.expanduser().resolve()
    output = args.output.expanduser().resolve()
    if not source.is_file():
        raise SystemExit(f"Godot Android source template not found: {source}")
    output.parent.mkdir(parents=True, exist_ok=True)

    with zipfile.ZipFile(source, "r") as source_zip:
        names = source_zip.namelist()
        manifest_candidates = [
            name for name in names
            if name == MANIFEST_SUFFIX or name.endswith("/" + MANIFEST_SUFFIX)
        ]
        if len(manifest_candidates) != 1:
            raise SystemExit(
                "Expected exactly one Android manifest ending in "
                f"{MANIFEST_SUFFIX}; found: {manifest_candidates}"
            )
        manifest_path = manifest_candidates[0]
        module_prefix = manifest_path[:-len(MANIFEST_SUFFIX)]
        java_path = module_prefix + JAVA_SUFFIX
        if java_path in names:
            raise SystemExit(f"Refusing to overwrite existing {java_path}.")
        entries = [(info, source_zip.read(info.filename))
                   for info in source_zip.infolist() if not info.is_dir()]

    with tempfile.NamedTemporaryFile(
        prefix="gta-ghibli-loop-", suffix=".zip", dir=output.parent, delete=False
    ) as tmp:
        temporary_output = Path(tmp.name)

    try:
        with zipfile.ZipFile(temporary_output, "w",
                             compression=zipfile.ZIP_DEFLATED, compresslevel=6) as target:
            for info, data in entries:
                if info.filename == manifest_path:
                    data = patch_manifest(data)
                target.writestr(info, data)
            target.writestr(java_path, GAME_LOOP_BRIDGE_SOURCE)
        os.replace(temporary_output, output)
    finally:
        temporary_output.unlink(missing_ok=True)

    with zipfile.ZipFile(output, "r") as check:
        manifest = check.read(manifest_path).decode("utf-8")
        if ACTION not in manifest or "com.google.test.loops" not in manifest:
            raise SystemExit("Generated manifest is missing Game Loop declarations.")
        if java_path not in check.namelist():
            raise SystemExit("Generated archive is missing GameLoopBridge.java.")

    # Godot checks for an installed Gradle project at <project-dir>/build and
    # a sibling .build_version marker before it permits a Gradle export.
    project_dir = args.gradle_project_dir.expanduser().resolve()
    build_dir = project_dir / "build"
    digest = hashlib.md5()
    with output.open("rb") as source_file:
        for chunk in iter(lambda: source_file.read(1024 * 1024), b""):
            digest.update(chunk)
    template_identifier = f"res://{output.relative_to(Path.cwd()).as_posix()} [{digest.hexdigest()}]"
    marker = project_dir / ".build_version"
    if project_dir.exists():
        current_identifier = marker.read_text(encoding="utf-8").strip() if marker.is_file() else ""
        if current_identifier != template_identifier:
            raise SystemExit(
                f"Refusing to overwrite existing Gradle project at {project_dir}; "
                "remove that dedicated Game Loop folder or use a clean workspace."
            )
    else:
        project_dir.mkdir(parents=True, exist_ok=True)
        build_dir.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(output, "r") as source_zip:
            for info in source_zip.infolist():
                if info.is_dir():
                    (build_dir / info.filename).mkdir(parents=True, exist_ok=True)
                    continue
                destination = (build_dir / info.filename).resolve()
                if not destination.is_relative_to(build_dir.resolve()):
                    raise SystemExit(f"Unsafe path in Android template ZIP: {info.filename}")
                destination.parent.mkdir(parents=True, exist_ok=True)
                with source_zip.open(info, "r") as src, destination.open("wb") as dst:
                    shutil.copyfileobj(src, dst)
                mode = (info.external_attr >> 16) & 0o777
                if mode:
                    destination.chmod(mode)
        (build_dir / ".gdignore").write_text("", encoding="utf-8")
        marker.write_text(template_identifier + "\n", encoding="utf-8")

    if not (build_dir / "gradlew").is_file() or not (build_dir / "build.gradle").is_file():
        raise SystemExit(f"Gradle project was not installed correctly at {build_dir}")
    if not any(path.is_file() for path in build_dir.rglob("AndroidManifest.xml")):
        raise SystemExit(f"No AndroidManifest.xml found under {build_dir}")

    print(f"ANDROID_SOURCE_TEMPLATE={output}")
    print(f"ANDROID_GRADLE_PROJECT={project_dir}")
    print(f"ANDROID_GRADLE_BUILD_DIR={build_dir}")
    print(f"ANDROID_TEMPLATE_IDENTIFIER={template_identifier}")
    print(f"GAME_LOOP_ACTION={ACTION}")
    print("GAME_LOOP_SCENARIOS=2")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
