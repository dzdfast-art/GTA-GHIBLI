# Android Game Loop memory soak

This is a separate ARM64 QA export. It does not replace the normal ARM64 APK or the existing x86_64 emulator QA export.

## Scenario 1

Firebase Test Lab launches the game with the Android action com.google.intent.action.TEST_LOOP and scenario 1.
The custom Godot 4.7 Android activity waits for Godot's main loop, allows a 10-second warm-up,
then observes the foreground game for 120 seconds. This QA export uses the existing Harbor City
terrain-memory spawn so the runtime terrain streamer operates near the player.

Every five seconds the Android host records app PSS, private/shared dirty memory, app total Swap,
system MemTotal/MemAvailable/SwapTotal/SwapFree, ActivityManager available memory and low-memory
state, device model, and Android API level. Records are written incrementally as newline-delimited
JSON (NDJSON) to the Test Lab output URI supplied in the Game Loop launch intent.

## Reference values

The instrumentation reports values already documented in docs/ANDROID_MEMORY_VALIDATION.md:
750,000 KB max app PSS, 500,000 KB max app total Swap, 196,608 KB min system MemAvailable,
and 189,928 KB min system SwapFree. System-wide headroom values are environmental indicators;
a low value on a physical phone is not, by itself, proof of a game regression.

## Scope

- This is an idle foreground gameplay and terrain-streaming memory soak. It does not drive the joystick,
  camera, vehicle, or missions.
- A complete 120-second metrics file means collection completed; it is not a blanket stability PASS.
  Review the metrics and Test Lab crash/ANR artifacts separately.
- It does not prove Infinix SMART 8 compatibility unless that exact device is selected and tested.
- Existing prebuilt-template Android exports remain unchanged. Only the new Game Loop preset uses Gradle.

## Build and run

The Android CI job installs the Godot 4.7 Gradle template, patches android/build, and exports
the Android Game Loop (ARM64) preset. Upload GTA-GHIBLI-gameloop-arm64.apk to Firebase Test Lab,
select Game Loop, and run scenario 1 on a physical ARM64 device. Download the logFile artifact
from the Test Lab run to review the NDJSON samples.
