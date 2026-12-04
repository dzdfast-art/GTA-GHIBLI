# Android Game Loop test build

The normal Android ARM64 and x86_64 QA presets remain prebuilt-template exports with gradle_build/use_gradle_build=false. The Game Loop path is a third, isolated x86_64 test preset that uses a customized Godot 4.7 Android Gradle source template.

## Why a separate Gradle path exists

Firebase Test Lab Game Loop launches the app with the Android action com.google.intent.action.TEST_LOOP and a JavaScript MIME type. A GDScript-only test cannot receive this Android Intent. The dedicated Gradle template adds an exported activity alias for this action and registers a small Godot Android plugin that reads the scenario and writes the result JSON to the output URI supplied by Test Lab.

The regular launcher activity remains the Godot-provided activity alias. The normal ARM64 APK preset and normal x86_64 QA preset retain their original prebuilt-template configuration. The Game Loop APK uses a separate package identity so it can be installed alongside the ordinary QA APK without replacing it.

## Build and emulator test

1. Install Godot 4.7 export templates, Android SDK Platform 36, Build Tools 36.1.0, NDK 29.0.14206865 and Java 17.
2. Run the template preparation script with the installed android_source.zip as input. It creates build/android-game-loop-source.zip and does not modify the installed Godot template.
3. Export the Android Game Loop (x86_64) preset.
4. Run the Android emulator test script against the exported Game Loop APK.

The GitHub Actions workflow performs these steps and uploads the Game Loop APK and logcat evidence as build artifacts.

## Included scenarios

- Scenario 1 verifies that the game world, player, camera and movement joystick have reached the running scene.
- Scenario 2 samples frame rate, static memory and render-object count during a 12-second foreground interval.

When Test Lab supplies an output URI, the Android bridge writes the same JSON result to that URI. The bridge then finishes the activity so Test Lab can advance to the next loop. Local emulator tests do not receive a Firebase output URI, so they assert the JSON output from logcat instead.

## Verification boundary

A successful emulator test proves that the custom APK builds, the exported Android alias accepts the TEST_LOOP action and JavaScript MIME type, the native bridge receives the scenario extra, and both GDScript scenarios complete. It does not by itself prove behavior across Firebase's physical-device catalog; run a Firebase Test Lab Game Loop matrix for that device-specific evidence.
