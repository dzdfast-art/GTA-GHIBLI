#!/usr/bin/env python3
"""Prepare a generated Godot 4.7 Android Gradle template for Firebase Game Loop."""

from __future__ import annotations

import argparse
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ANDROID_NS = "http://schemas.android.com/apk/res/android"
A = "{" + ANDROID_NS + "}"
ACTION = "com.google.intent.action.TEST_LOOP"
MARKER = "GTA_GHIBLI_GAME_LOOP_INSTRUMENTATION_V1"

IMPORTS = [
    "import android.app.ActivityManager;",
    "import android.content.Intent;",
    "import android.content.res.AssetFileDescriptor;",
    "import android.net.Uri;",
    "import android.os.Build;",
    "import android.os.Debug;",
    "import android.os.Handler;",
    "import android.os.Looper;",
    "import android.os.SystemClock;",
    "import org.json.JSONObject;",
    "import java.io.BufferedReader;",
    "import java.io.BufferedWriter;",
    "import java.io.FileReader;",
    "import java.io.FileOutputStream;",
    "import java.io.OutputStreamWriter;",
    "import java.nio.charset.StandardCharsets;",
]

MEMBERS = r'''
    // GTA_GHIBLI_GAME_LOOP_INSTRUMENTATION_V1
    private static final String GTA_LOOP_ACTION = "com.google.intent.action.TEST_LOOP";
    private static final String GTA_LOOP_TAG = "GTA_GHIBLI_GAME_LOOP";
    private static final long GTA_LOOP_WARMUP_MS = 10000L;
    private static final long GTA_LOOP_DURATION_MS = 120000L;
    private static final long GTA_LOOP_INTERVAL_MS = 5000L;
    private static final long GTA_REF_MAX_PSS_KB = 750000L;
    private static final long GTA_REF_MAX_APP_SWAP_KB = 500000L;
    private static final long GTA_REF_MIN_MEM_AVAILABLE_KB = 196608L;
    private static final long GTA_REF_MIN_SWAP_FREE_KB = 189928L;
    private final Handler ghibliLoopHandler = new Handler(Looper.getMainLooper());
    private boolean ghibliLoopRequested = false;
    private boolean ghibliLoopScheduled = false;
    private boolean ghibliLoopFinished = false;
    private int ghibliLoopScenario = 0;
    private long ghibliLoopStartElapsedMs = 0L;
    private int ghibliLoopSampleCount = 0;
    private long ghibliMinMemAvailableKb = Long.MAX_VALUE;
    private long ghibliMinSwapFreeKb = Long.MAX_VALUE;
    private long ghibliMaxAppPssKb = 0L;
    private long ghibliMaxAppTotalSwapKb = -1L;
    private AssetFileDescriptor ghibliLoopOutputDescriptor;
    private BufferedWriter ghibliLoopWriter;

    private void initializeGhibliGameLoop() {
        Intent launchIntent = getIntent();
        if (launchIntent == null || !GTA_LOOP_ACTION.equals(launchIntent.getAction())) return;
        ghibliLoopRequested = true;
        ghibliLoopScenario = launchIntent.getIntExtra("scenario", 1);
        Log.i(GTA_LOOP_TAG, "Game Loop requested; scenario=" + ghibliLoopScenario);
        Uri outputUri = launchIntent.getData();
        if (outputUri != null) {
            try {
                ghibliLoopOutputDescriptor = getContentResolver().openAssetFileDescriptor(outputUri, "w");
                if (ghibliLoopOutputDescriptor != null) {
                    ghibliLoopWriter = new BufferedWriter(new OutputStreamWriter(
                            new FileOutputStream(ghibliLoopOutputDescriptor.getFileDescriptor()),
                            StandardCharsets.UTF_8));
                }
            } catch (Exception exception) {
                Log.e(GTA_LOOP_TAG, "Unable to open Firebase Game Loop output URI.", exception);
            }
        } else {
            Log.w(GTA_LOOP_TAG, "No output URI; metrics will be logged to logcat only.");
        }
        writeGhibliLoopMetadata();
        recordGhibliMemorySample("before_godot_main_loop", 0L);
    }

    private void writeGhibliLoopMetadata() {
        try {
            JSONObject row = new JSONObject();
            row.put("record_type", "metadata");
            row.put("instrumentation", "GTA_GHIBLI_GAME_LOOP_INSTRUMENTATION_V1");
            row.put("scenario", ghibliLoopScenario);
            row.put("scenario_name", "foreground_game_world_memory_soak");
            row.put("package_name", getPackageName());
            row.put("manufacturer", Build.MANUFACTURER);
            row.put("device_model", Build.MODEL);
            row.put("android_api", Build.VERSION.SDK_INT);
            row.put("android_release", Build.VERSION.RELEASE);
            row.put("warmup_ms", GTA_LOOP_WARMUP_MS);
            row.put("measurement_duration_ms", GTA_LOOP_DURATION_MS);
            row.put("sample_interval_ms", GTA_LOOP_INTERVAL_MS);
            row.put("reference_max_app_pss_kb", GTA_REF_MAX_PSS_KB);
            row.put("reference_max_app_total_swap_kb", GTA_REF_MAX_APP_SWAP_KB);
            row.put("reference_min_mem_available_kb", GTA_REF_MIN_MEM_AVAILABLE_KB);
            row.put("reference_min_swap_free_kb", GTA_REF_MIN_SWAP_FREE_KB);
            writeGhibliLoopRecord(row);
        } catch (Exception exception) {
            Log.e(GTA_LOOP_TAG, "Unable to serialize metadata.", exception);
        }
    }

    private void startGhibliMemorySoak() {
        if (ghibliLoopFinished || !ghibliLoopRequested) return;
        if (ghibliLoopScenario != 1) {
            writeGhibliLoopStatus("UNSUPPORTED_SCENARIO");
            finishGhibliGameLoop();
            return;
        }
        ghibliLoopStartElapsedMs = SystemClock.elapsedRealtime();
        Log.i(GTA_LOOP_TAG, "GAME_LOOP_MEASUREMENT_STARTED");
        recordGhibliMemorySample("measurement_start", 0L);
        ghibliLoopHandler.postDelayed(ghibliMemorySampleRunnable, GTA_LOOP_INTERVAL_MS);
    }

    private final Runnable ghibliMemorySampleRunnable = new Runnable() {
        @Override public void run() {
            if (ghibliLoopFinished || !ghibliLoopRequested || ghibliLoopStartElapsedMs == 0L) return;
            long elapsedMs = SystemClock.elapsedRealtime() - ghibliLoopStartElapsedMs;
            if (elapsedMs >= GTA_LOOP_DURATION_MS) {
                recordGhibliMemorySample("measurement_end", GTA_LOOP_DURATION_MS);
                writeGhibliLoopSummary();
                finishGhibliGameLoop();
                return;
            }
            recordGhibliMemorySample("steady_game_world", elapsedMs);
            ghibliLoopHandler.postDelayed(this, GTA_LOOP_INTERVAL_MS);
        }
    };

    private void recordGhibliMemorySample(String phase, long elapsedMs) {
        Debug.MemoryInfo app = new Debug.MemoryInfo();
        Debug.getMemoryInfo(app);
        long appPssKb = Math.max(0, app.getTotalPss());
        long appTotalSwapKb = readGhibliAppMemoryStatKb(app, "summary.total-swap");
        ActivityManager.MemoryInfo system = new ActivityManager.MemoryInfo();
        ActivityManager manager = (ActivityManager) getSystemService(ACTIVITY_SERVICE);
        if (manager != null) manager.getMemoryInfo(system);

        long memTotalKb = readGhibliProcMeminfoKb("MemTotal:");
        long memAvailableKb = readGhibliProcMeminfoKb("MemAvailable:");
        long swapTotalKb = readGhibliProcMeminfoKb("SwapTotal:");
        long swapFreeKb = readGhibliProcMeminfoKb("SwapFree:");
        ghibliLoopSampleCount++;
        if (memAvailableKb >= 0L) ghibliMinMemAvailableKb = Math.min(ghibliMinMemAvailableKb, memAvailableKb);
        if (swapFreeKb >= 0L) ghibliMinSwapFreeKb = Math.min(ghibliMinSwapFreeKb, swapFreeKb);
        ghibliMaxAppPssKb = Math.max(ghibliMaxAppPssKb, appPssKb);
        if (appTotalSwapKb >= 0L) ghibliMaxAppTotalSwapKb = Math.max(ghibliMaxAppTotalSwapKb, appTotalSwapKb);

        try {
            JSONObject row = new JSONObject();
            row.put("record_type", "memory_sample");
            row.put("sample_index", ghibliLoopSampleCount);
            row.put("phase", phase);
            row.put("elapsed_ms", elapsedMs);
            row.put("app_pss_kb", appPssKb);
            row.put("app_private_dirty_kb", app.getTotalPrivateDirty());
            row.put("app_shared_dirty_kb", app.getTotalSharedDirty());
            row.put("app_total_swap_kb", appTotalSwapKb);
            row.put("mem_total_kb", memTotalKb);
            row.put("mem_available_kb", memAvailableKb);
            row.put("swap_total_kb", swapTotalKb);
            row.put("swap_free_kb", swapFreeKb);
            row.put("activity_manager_avail_mem_bytes", system.availMem);
            row.put("activity_manager_low_memory", system.lowMemory);
            row.put("device_model", Build.MODEL);
            row.put("android_api", Build.VERSION.SDK_INT);
            writeGhibliLoopRecord(row);
        } catch (Exception exception) {
            Log.e(GTA_LOOP_TAG, "Unable to serialize memory sample.", exception);
        }
    }

    private long readGhibliAppMemoryStatKb(Debug.MemoryInfo memoryInfo, String key) {
        try {
            String value = memoryInfo.getMemoryStat(key);
            return value == null || value.trim().isEmpty() ? -1L : Long.parseLong(value.trim());
        } catch (Exception exception) {
            Log.w(GTA_LOOP_TAG, "Cannot read app memory statistic " + key, exception);
            return -1L;
        }
    }

    private long readGhibliProcMeminfoKb(String key) {
        try (BufferedReader reader = new BufferedReader(new FileReader("/proc/meminfo"))) {
            String line;
            while ((line = reader.readLine()) != null) {
                if (line.startsWith(key)) {
                    String[] fields = line.trim().split("\\s+");
                    if (fields.length >= 2) return Long.parseLong(fields[1]);
                }
            }
        } catch (Exception exception) {
            Log.w(GTA_LOOP_TAG, "Cannot read /proc/meminfo field " + key, exception);
        }
        return -1L;
    }

    private void writeGhibliLoopSummary() {
        boolean pssOk = ghibliMaxAppPssKb <= GTA_REF_MAX_PSS_KB;
        boolean appSwapReported = ghibliMaxAppTotalSwapKb >= 0L;
        boolean appSwapOk = appSwapReported && ghibliMaxAppTotalSwapKb <= GTA_REF_MAX_APP_SWAP_KB;
        boolean memAvailableReported = ghibliMinMemAvailableKb != Long.MAX_VALUE;
        boolean memAvailableOk = memAvailableReported && ghibliMinMemAvailableKb >= GTA_REF_MIN_MEM_AVAILABLE_KB;
        boolean swapWasReported = ghibliMinSwapFreeKb != Long.MAX_VALUE;
        boolean swapFreeOk = !swapWasReported || ghibliMinSwapFreeKb >= GTA_REF_MIN_SWAP_FREE_KB;
        try {
            JSONObject row = new JSONObject();
            row.put("record_type", "summary");
            row.put("measurement_status", "COMPLETED");
            row.put("measurement_duration_ms", GTA_LOOP_DURATION_MS);
            row.put("sample_count", ghibliLoopSampleCount);
            row.put("max_app_pss_kb", ghibliMaxAppPssKb);
            row.put("max_app_total_swap_kb", ghibliMaxAppTotalSwapKb);
            row.put("min_mem_available_kb", ghibliMinMemAvailableKb == Long.MAX_VALUE ? -1L : ghibliMinMemAvailableKb);
            row.put("min_swap_free_kb", ghibliMinSwapFreeKb == Long.MAX_VALUE ? -1L : ghibliMinSwapFreeKb);
            row.put("app_pss_reference_status", pssOk ? "WITHIN_REFERENCE" : "ABOVE_REFERENCE");
            row.put("app_swap_reference_status", appSwapReported ? (appSwapOk ? "WITHIN_REFERENCE" : "ABOVE_REFERENCE") : "NOT_REPORTED");
            row.put("system_mem_available_reference_status", memAvailableReported
                    ? (memAvailableOk ? "WITHIN_REFERENCE" : "BELOW_REFERENCE") : "NOT_REPORTED");
            row.put("system_swap_reference_status", swapWasReported
                    ? (swapFreeOk ? "WITHIN_REFERENCE" : "BELOW_REFERENCE") : "NOT_REPORTED_BY_DEVICE");
            row.put("overall_result", "MEASUREMENTS_COMPLETE_REVIEW_METRICS");
            row.put("threshold_note", "Reference limits originate from docs/ANDROID_MEMORY_VALIDATION.md; system-wide headroom is environmental and not standalone proof of an app regression.");
            writeGhibliLoopRecord(row);
        } catch (Exception exception) {
            Log.e(GTA_LOOP_TAG, "Unable to serialize Game Loop summary.", exception);
        }
        Log.i(GTA_LOOP_TAG, "GAME_LOOP_MEASUREMENT_COMPLETED samples=" + ghibliLoopSampleCount);
    }

    private void writeGhibliLoopStatus(String status) {
        try {
            JSONObject row = new JSONObject();
            row.put("record_type", "status");
            row.put("status", status);
            row.put("scenario", ghibliLoopScenario);
            writeGhibliLoopRecord(row);
        } catch (Exception exception) {
            Log.e(GTA_LOOP_TAG, "Unable to serialize Game Loop status.", exception);
        }
    }

    private void writeGhibliLoopRecord(JSONObject row) {
        String line = row.toString();
        if (ghibliLoopWriter != null) {
            try {
                ghibliLoopWriter.write(line);
                ghibliLoopWriter.newLine();
                ghibliLoopWriter.flush();
            } catch (Exception exception) {
                Log.e(GTA_LOOP_TAG, "Unable to write Firebase Game Loop output.", exception);
            }
        }
        Log.i(GTA_LOOP_TAG, line);
    }

    private void finishGhibliGameLoop() {
        if (ghibliLoopFinished) return;
        ghibliLoopFinished = true;
        ghibliLoopHandler.removeCallbacks(ghibliMemorySampleRunnable);
        closeGhibliGameLoopOutput();
        Log.i(GTA_LOOP_TAG, "GAME_LOOP_FINISHING_ACTIVITY");
        finish();
    }

    private void closeGhibliGameLoopOutput() {
        try {
            if (ghibliLoopWriter != null) {
                ghibliLoopWriter.flush();
                ghibliLoopWriter = null;
            }
            if (ghibliLoopOutputDescriptor != null) {
                ghibliLoopOutputDescriptor.close();
                ghibliLoopOutputDescriptor = null;
            }
        } catch (Exception exception) {
            Log.e(GTA_LOOP_TAG, "Unable to close Firebase Game Loop output.", exception);
        }
    }

    @Override
    protected void onDestroy() {
        ghibliLoopHandler.removeCallbacks(ghibliMemorySampleRunnable);
        closeGhibliGameLoopOutput();
        super.onDestroy();
    }
'''


def patch_manifest(path: Path) -> None:
    ET.register_namespace("android", ANDROID_NS)
    tree = ET.parse(path)
    root = tree.getroot()
    app = root.find("application")
    if app is None:
        raise RuntimeError("No application element in generated Android manifest.")
    activity = next(
        (node for node in app.findall("activity")
         if node.get(A + "name", "") == ".GodotApp"
         or node.get(A + "name", "").endswith(".GodotApp")),
        None,
    )
    if activity is None:
        raise RuntimeError("Could not locate generated .GodotApp activity.")
    activity.set(A + "exported", "true")

    found = any(
        action.get(A + "name") == ACTION
        for intent_filter in activity.findall("intent-filter")
        for action in intent_filter.findall("action")
    )
    if not found:
        intent_filter = ET.SubElement(activity, "intent-filter")
        ET.SubElement(intent_filter, "action", {A + "name": ACTION})
        ET.SubElement(intent_filter, "category", {A + "name": "android.intent.category.DEFAULT"})
        ET.SubElement(intent_filter, "data", {A + "mimeType": "application/javascript"})

    for name, value in {
        "com.google.test.loops": "1",
        "com.google.test.loops.performance": "1",
    }.items():
        existing = next(
            (item for item in app.findall("meta-data") if item.get(A + "name") == name),
            None,
        )
        if existing is None:
            ET.SubElement(app, "meta-data", {A + "name": name, A + "value": value})
        else:
            existing.set(A + "value", value)

    ET.indent(tree, space="    ")
    tree.write(path, encoding="utf-8", xml_declaration=True)


def patch_godot_app(path: Path) -> None:
    source = path.read_text(encoding="utf-8")
    if MARKER in source:
        return
    package = "package com.godot.game;"
    if package not in source:
        raise RuntimeError("Unexpected GodotApp.java package; expected com.godot.game.")
    imports = "\n".join(line for line in IMPORTS if line not in source)
    source = source.replace(package, package + "\n\n" + imports, 1)

    on_create = "super.onCreate(savedInstanceState);"
    if on_create not in source:
        raise RuntimeError("Could not find onCreate superclass call.")
    source = source.replace(on_create, on_create + "\n\t\tinitializeGhibliGameLoop();", 1)

    main_loop = "super.onGodotMainLoopStarted();"
    if main_loop not in source:
        raise RuntimeError("Could not find onGodotMainLoopStarted callback.")
    source = source.replace(
        main_loop,
        main_loop
        + "\n\t\tif (ghibliLoopRequested && !ghibliLoopScheduled) {"
        + "\n\t\t\tghibliLoopScheduled = true;"
        + "\n\t\t\tghibliLoopHandler.postDelayed(this::startGhibliMemorySoak, GTA_LOOP_WARMUP_MS);"
        + "\n\t\t}",
        1,
    )

    closing = source.rfind("\n}")
    if closing < 0:
        raise RuntimeError("Could not find closing brace for GodotApp class.")
    source = source[:closing] + "\n" + MEMBERS + source[closing:]
    path.write_text(source, encoding="utf-8")


def prepare_template(root: Path) -> None:
    # Godot's generated Gradle project places app sources under app/src/main.
    # Accept src/main as well for older or externally normalized template layouts.
    source_roots = [root / "app" / "src" / "main", root / "src" / "main"]
    source_root = next(
        (
            candidate
            for candidate in source_roots
            if (candidate / "AndroidManifest.xml").is_file()
            and (candidate / "java" / "com" / "godot" / "game" / "GodotApp.java").is_file()
        ),
        None,
    )
    if source_root is None:
        expected = [str(candidate) for candidate in source_roots]
        raise RuntimeError(
            "Godot 4.7 Gradle template files missing. Expected AndroidManifest.xml and "
            "GodotApp.java under one of: " + ", ".join(expected)
        )
    manifest = source_root / "AndroidManifest.xml"
    java = source_root / "java" / "com" / "godot" / "game" / "GodotApp.java"
    patch_manifest(manifest)
    patch_godot_app(java)
    print("Prepared Godot 4.7 Android template for Firebase Game Loop scenario 1.")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("template_root", type=Path)
    args = parser.parse_args()
    try:
        prepare_template(args.template_root)
    except Exception as error:
        print("ERROR: " + str(error), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
