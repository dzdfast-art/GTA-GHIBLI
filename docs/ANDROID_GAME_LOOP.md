# GTA GHIBLI — Android Game Loop QA

Dedicated Firebase Test Lab Game Loop support for the ARM64 QA export.

| Scenario | Checks | Target duration |
| --- | --- | ---: |
| 1 | Real joystick movement and camera touch response in all four directions | ~15 seconds |
| 2 | 90-second scripted gameplay and memory soak | 90 seconds |
| 3 | 90-second terrain-streaming and memory soak at the QA Harbor City spawn | 90 seconds |

The native bridge reads the Test Lab scenario number and output URI from the
dedicated `com.google.intent.action.TEST_LOOP` launch intent. The game then
runs its own in-engine scenario and writes JSON metrics to the URI supplied
by Test Lab.

## Metrics

Android bridge (reported when available):
- Process PSS and swapped-out PSS (KB).
- Native heap allocated/size/free bytes.
- Total and available system RAM, Android low-memory threshold and flag.
- `/proc/meminfo` MemAvailable, SwapTotal and SwapFree.
- `/proc/self/status` VmRSS and VmSwap.

Godot runner:
- Static allocator current and peak bytes.
- Frame time windows, frame counts, average FPS and maximum frame time.
- Measured player displacement and directional alignment for each joystick direction.
- Camera yaw/pitch rotation changes for each screen-drag direction.
- Active terrain tile counts.

Inaccessible metrics are JSON null, never zero-filled. Test Lab transports and
collects the app-generated JSON; it does not calculate these custom metrics.

## Build

CI builds the AAR with Java 17 and Gradle 8.13, installs the official Godot 4.7
Android Gradle template, and exports `Android Game Loop QA (ARM64)`:

```sh
gradle --no-daemon -p tools/android-game-loop-plugin :game-loop-plugin:assembleDebug
mkdir -p addons/gta_ghibli_game_loop/bin/debug
cp tools/android-game-loop-plugin/game-loop-plugin/build/outputs/aar/game-loop-plugin-debug.aar addons/gta_ghibli_game_loop/bin/debug/
godot --headless --editor --path . --quit
godot --headless --path . --install-android-build-template --export-debug "Android Game Loop QA (ARM64)" build/GTA-GHIBLI-game-loop-qa.apk
```

## Run

Firebase Console → Test Lab → Run a test → Game Loop → upload
`GTA-GHIBLI-game-loop-qa.apk` → select physical Android devices → choose
scenario 1, 2, or 3 → Start Tests.

Game Loop defaults to a three-minute timeout; soak loops are 90 seconds.
Inspect the JSON `status`, `failures`, device model, PSS/swap metrics, frame
stats and terrain counters. A Test Lab PASS means the app completed without
transport-level crash/timeout; it does not override a JSON assertion failure.

## Limitations

- This is a QA-only APK with the `qa_terrain_memory` spawn feature, not the standard game APK.
- Infinix SMART 8 must still be tested on that physical model or via the local Test Loop Manager if unavailable in Test Lab.
- Android may restrict `/proc` metrics; these remain null if inaccessible.
- The soak duration does not prove stability beyond the measured period.
- No Firebase SDK, analytics SDK, network upload, or new Android permission is added.
