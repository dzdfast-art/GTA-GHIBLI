# GTA GHIBLI — Firebase Game Loop QA

This is an isolated Android QA export. It does not replace the normal ARM64 APK export preset and does not change the default APK template settings.

## Scenarios

- Scenario 1: executes the in-engine mobile-control path. It injects joystick touch events, measures actual player displacement against the camera-relative requested direction, checks that movement releases, then measures camera-pivot yaw/pitch changes for left, right, up, and down drags.
- Scenario 2: observes four districts for 20 seconds each (four samples per district, five seconds apart). It records Godot static memory/object count, Android process PSS when readable, /proc/meminfo MemAvailable/SwapTotal/SwapFree when readable, FPS estimated from observed frame intervals, and active terrain/collision counts.

Scenario 2 is an observation run, not an automatic memory pass/fail gate. It deliberately does not impose arbitrary RAM or Swap thresholds before a baseline is collected on the target physical phone. Unreadable metrics are written as JSON null, never as zero.

## Privacy and activation

The runner is loaded only when the export feature qa_android_game_loop is present and the Android activity is launched with com.google.intent.action.TEST_LOOP. It does not send analytics or telemetry. It writes its JSON report only to the logFile content URI provided by Firebase Test Lab. If no writable URI is supplied (for example, a local launch without Test Lab), it prints the JSON report to logcat and exits.

The QA APK uses the isolated package ID org.gtaghibli.game.qa with QA version code 2 and version name 0.1.2-qa. This lets Android install the QA build alongside the regular app using org.gtaghibli.game, without uninstalling or replacing the existing game. The regular ARM64 production export preset is unchanged.

## Build artifact

Open the GitHub Actions workflow named Firebase Game Loop QA APK on branch feat/firebase-game-loop-qa-20261204. Download the artifact GTA-GHIBLI-GameLoop-Android-QA. The build workflow verifies the merged APK manifest contains the dedicated Test Lab intent filter and that the package ID and sensitive-permission audit pass.

## Run in Firebase Test Lab

1. Open Firebase Console → Test Lab → Run a Test.
2. Select Game Loop as the test type.
3. Upload GTA-GHIBLI-game-loop-qa.apk.
4. Select scenario 1 for controls or scenario 2 for memory/terrain observation (or both).
5. Select physical Android devices. Prefer the target physical device; virtual devices are not recommended for graphics-performance measurements.
6. Start the test and inspect the Game Loop JSON artifact in the Test Lab results.

Test Lab triggers the scenario and collects custom output; the game itself performs the assertions and measurements. Test Lab does not calculate RAM, Swap, FPS, or game-specific input correctness automatically.

The Firebase Spark plan has a limited daily Test Lab quota. Do not upgrade or add billing details just to run this QA workflow.
