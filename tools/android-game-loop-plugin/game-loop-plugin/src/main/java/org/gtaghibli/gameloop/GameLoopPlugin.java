package org.gtaghibli.gameloop;

import android.app.Activity;
import android.app.ActivityManager;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Debug;
import android.util.Log;
import android.view.View;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileOutputStream;
import java.io.FileReader;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;

public final class GameLoopPlugin extends GodotPlugin {
    private static final String TAG = "GtaGhibliGameLoop";
    private static final String TEST_LOOP_ACTION = "com.google.intent.action.TEST_LOOP";
    private volatile int scenario = 0;
    private volatile boolean requested = false;
    private volatile String outputUri = "";

    public GameLoopPlugin(Godot godot) { super(godot); }

    @Override
    public String getPluginName() { return "GtaGhibliGameLoop"; }

    @Override
    public View onMainCreate(Activity activity) {
        if (activity == null) return null;
        Intent launchIntent = activity.getIntent();
        if (launchIntent != null && TEST_LOOP_ACTION.equals(launchIntent.getAction())) {
            scenario = launchIntent.getIntExtra("scenario", 0);
            Uri uri = launchIntent.getData();
            outputUri = uri == null ? "" : uri.toString();
            requested = scenario >= 1 && scenario <= 3;
            Log.i(TAG, "GTA_GHIBLI_GAME_LOOP_INTENT scenario=" + scenario
                    + " output_uri_available=" + (!outputUri.isEmpty()));
        }
        return null;
    }

    @UsedByGodot
    public boolean isGameLoopRequested() { return requested; }

    @UsedByGodot
    public int getScenario() { return scenario; }

    @UsedByGodot
    public String getDeviceInfoJson() {
        JSONObject result = new JSONObject();
        try {
            result.put("manufacturer", Build.MANUFACTURER);
            result.put("model", Build.MODEL);
            result.put("device", Build.DEVICE);
            result.put("android_release", Build.VERSION.RELEASE);
            result.put("api_level", Build.VERSION.SDK_INT);
            result.put("supported_abis", Build.SUPPORTED_ABIS);
            Activity activity = getActivity();
            result.put("package_name", activity == null ? JSONObject.NULL : activity.getPackageName());
        } catch (JSONException exception) {
            Log.e(TAG, "Device JSON error", exception);
        }
        return result.toString();
    }

    @UsedByGodot
    public String getMemorySnapshotJson() {
        JSONObject result = new JSONObject();
        Activity activity = getActivity();
        try {
            result.put("timestamp_elapsed_ms", android.os.SystemClock.elapsedRealtime());
            result.put("process_pss_kb", JSONObject.NULL);
            result.put("process_swap_pss_kb", JSONObject.NULL);
            result.put("process_native_heap_allocated_bytes", Debug.getNativeHeapAllocatedSize());
            result.put("process_native_heap_size_bytes", Debug.getNativeHeapSize());
            result.put("process_native_heap_free_bytes", Debug.getNativeHeapFreeSize());
            result.put("system_total_ram_bytes", JSONObject.NULL);
            result.put("system_available_ram_bytes", JSONObject.NULL);
            result.put("system_memory_threshold_bytes", JSONObject.NULL);
            result.put("system_low_memory", JSONObject.NULL);
            result.put("proc_meminfo_readable", false);
            result.put("system_mem_available_kb", JSONObject.NULL);
            result.put("system_swap_total_kb", JSONObject.NULL);
            result.put("system_swap_free_kb", JSONObject.NULL);
            result.put("process_vm_rss_kb", JSONObject.NULL);
            result.put("process_vm_swap_kb", JSONObject.NULL);

            Debug.MemoryInfo processMemory = new Debug.MemoryInfo();
            Debug.getMemoryInfo(processMemory);
            result.put("process_pss_kb", processMemory.getTotalPss());
            result.put("process_swap_pss_kb", processMemory.getTotalSwappedOutPss());
            result.put("process_private_dirty_kb", processMemory.getTotalPrivateDirty());

            if (activity != null) {
                ActivityManager manager = (ActivityManager) activity.getSystemService(Context.ACTIVITY_SERVICE);
                if (manager != null) {
                    ActivityManager.MemoryInfo systemMemory = new ActivityManager.MemoryInfo();
                    manager.getMemoryInfo(systemMemory);
                    result.put("system_total_ram_bytes", systemMemory.totalMem);
                    result.put("system_available_ram_bytes", systemMemory.availMem);
                    result.put("system_memory_threshold_bytes", systemMemory.threshold);
                    result.put("system_low_memory", systemMemory.lowMemory);
                }
            }
            readProcValues(result, "/proc/meminfo", true);
            readProcValues(result, "/proc/self/status", false);
        } catch (Exception exception) {
            Log.w(TAG, "Partial memory snapshot; unavailable fields remain null.", exception);
            try { result.put("snapshot_error", exception.getClass().getSimpleName()); }
            catch (JSONException ignored) { }
        }
        return result.toString();
    }

    private static void readProcValues(JSONObject result, String path, boolean system) {
        try (BufferedReader reader = new BufferedReader(new FileReader(path))) {
            String line;
            while ((line = reader.readLine()) != null) {
                int colon = line.indexOf(':');
                if (colon <= 0) continue;
                String key = line.substring(0, colon).trim();
                String[] values = line.substring(colon + 1).trim().split("\\s+");
                if (values.length == 0) continue;
                long value = Long.parseLong(values[0]);
                if (system && "MemAvailable".equals(key)) result.put("system_mem_available_kb", value);
                else if (system && "SwapTotal".equals(key)) result.put("system_swap_total_kb", value);
                else if (system && "SwapFree".equals(key)) {
                    result.put("system_swap_free_kb", value);
                    result.put("proc_meminfo_readable", true);
                } else if (!system && "VmRSS".equals(key)) result.put("process_vm_rss_kb", value);
                else if (!system && "VmSwap".equals(key)) result.put("process_vm_swap_kb", value);
            }
        } catch (Exception exception) {
            Log.d(TAG, "Optional proc metric unavailable for " + path + ": " + exception.getMessage());
        }
    }

    @UsedByGodot
    public boolean writeOutputJson(String content) {
        if (content == null) return false;
        Activity activity = getActivity();
        if (activity == null) return false;
        if (outputUri.isEmpty()) return writeFallback(activity, content);
        try {
            Uri uri = Uri.parse(outputUri);
            try (OutputStream stream = activity.getContentResolver().openOutputStream(uri, "wt")) {
                if (stream == null) return false;
                stream.write(content.getBytes(StandardCharsets.UTF_8));
                stream.flush();
            }
            Log.i(TAG, "GTA_GHIBLI_GAME_LOOP_OUTPUT_WRITTEN path=" + uri.getEncodedPath());
            return true;
        } catch (Exception exception) {
            Log.e(TAG, "Firebase Test Lab Game Loop output write failed.", exception);
            return false;
        }
    }

    private static boolean writeFallback(Activity activity, String content) {
        File file = new File(activity.getFilesDir(), "gta_ghibli_game_loop_result.json");
        try (FileOutputStream stream = new FileOutputStream(file, false)) {
            stream.write(content.getBytes(StandardCharsets.UTF_8));
            stream.flush();
            Log.i(TAG, "GTA_GHIBLI_GAME_LOOP_FALLBACK=" + file.getAbsolutePath());
            return true;
        } catch (Exception exception) {
            Log.e(TAG, "Local Game Loop output write failed.", exception);
            return false;
        }
    }

    @UsedByGodot
    public void finishGameLoop() {
        Activity activity = getActivity();
        if (activity != null) activity.runOnUiThread(activity::finish);
    }
}
