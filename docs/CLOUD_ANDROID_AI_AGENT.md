# Cloud Android AI Agent QA

## Purpose
Build current-branch ARM64 and x86_64 Android debug APKs from the same source revision. Install the x86_64 APK on a disposable GitHub-hosted Android emulator. Primary gameplay PASS/FAIL decisions are made by deterministic ADB actions plus in-game Godot telemetry; Gemini is a supplemental visual reviewer only.

This does not connect to, control, or test the owner's physical phone.

## APK identity
The workflow verifies the original ARM64 reference release:
- Package: `org.gtaghibli.game`
- Size: `250768178` bytes
- SHA-256: `87b29d90e464da970ac390e487374a2dc107a7ac59b0424ccbadf9810d201b6c`

It then builds fresh ARM64 and x86_64 APKs from `feat/cloud-ai-android-agent`. Both builds must pass archive, package, native architecture, and sensitive-permission checks. The APKs and fingerprints are uploaded as a separate Actions artifact. The x86_64 build is installed in the cloud emulator.

The new ARM64 APK is a branch QA build and does not replace the original reference release automatically.

## Source fixes
- Cinematic letterbox bars and text labels use `MOUSE_FILTER_IGNORE`; cinematic touch input is captured in `_input` and marked handled so it advances the story without triggering gameplay controls.
- The cinematic emits `GTA_GHIBLI_CINEMATIC_FINISHED` only after restoring player physics and camera parenting.
- The third-person camera pivot is top-level, follows the player's position after physics, and keeps yaw/pitch in world space independently of player facing.
- Debug builds emit actual player input/world-position telemetry, camera yaw/pitch telemetry, and the joystick center/viewport dimensions.

## Tests
- `tests/test_cloud_android_agent.py`: Python unit coverage for coordinate scaling, telemetry parsing, joystick/camera zones, verified movement displacement, camera rotation, and strict PASS criteria.
- `tests/cinematic_touch_regression_test.gd`: overlay controls do not consume touches; touch advances the intro; finishing restores player physics and camera parenting.
- `tests/mobile_controls_regression_test.gd`: UP, DOWN, LEFT, RIGHT activation and world displacement; release behavior; camera follow position; camera stability during walking; far-right camera look.
- `tools/cloud_android_deterministic_qa.py`: installed-app gameplay test using real ADB gestures and Godot runtime telemetry. It dismisses the Android full-screen notice if present, skips the intro, verifies the rendered world, performs each joystick direction separately, verifies player displacement along the expected camera-relative vector, checks joystick release, checks camera rotation, and checks the Android process remains alive.

## Deterministic PASS requirements
The deterministic report is the authoritative gameplay result. It records separate statuses for system notice, intro, visible world, UP, DOWN, LEFT, RIGHT, camera, and stability.
- Each joystick test requires that the exact touch begins at the measured joystick center, the in-game input vector matches the requested direction, and the player moves at least 0.06 world units along that expected direction.
- Each direction also requires the joystick to return to neutral after release.
- Camera PASS requires a touch beginning in the far-right camera capture zone and a recorded change in world-space yaw or pitch.
- Intro PASS requires the explicit cinematic-finished marker after all story lines are advanced.
- World visibility is checked from a saved gameplay screenshot's central rendered area.
- Stability requires the Android app process to remain alive after the tests.
- The deterministic script exits successfully only when every required category is PASS. A failed or missing measurement stops the workflow with a failure and uploads the report and screenshots.
- Gemini's own PASS claims cannot override deterministic results. Gemini is supplemental; quota exhaustion does not negate an already completed deterministic report.

## Build setup
The workflow downloads the official Godot 4.7 Linux editor binary, verifies its SHA-512 checksum, then installs the official standalone Godot Android Debug Perfetto template into the versioned Godot export-template directory. It builds both current-branch architectures before installing the x86_64 APK on a matching x86_64 emulator.

## Gemini quota and cost
Gemini requests are spaced by at least 6.2 seconds by default, with bounded retries for temporary HTTP 429/5xx/network failures. Free-tier quotas vary by model, project, and account. Unlimited free use is not promised; do not enable billing if zero cost is required.

## Evidence and limitations
Evidence includes:
- numbered screenshots and `deterministic-qa-report.json`
- supplemental `agent-report.json`
- emulator ABI, logcat, APK badging/permissions, size, and SHA-256
- installable ARM64 and x86_64 branch APK artifacts

Artifacts are retained for 14 days. Read the deterministic JSON and screenshots; do not rely on the GitHub job color alone. Cloud emulator success is not proof of performance or touch behavior on a physical Infinix SMART 8. This workflow tests sequential gestures, not simultaneous multi-touch.

No `main` changes, PR creation, or merge are part of this workflow.
