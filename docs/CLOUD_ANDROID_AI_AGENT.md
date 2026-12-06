# Cloud Android AI Agent QA

## Purpose
Build the current branch's ARM64 and x86_64 Android debug APKs from the same source revision, then run the x86_64 APK on a disposable GitHub-hosted Android emulator. Gemini proposes bounded UI actions; the controller independently checks in-game player movement, camera orientation, cinematic completion, and Android process state before accepting PASS claims.

This does not connect to, control, or test the owner's physical phone.

## APK identity
The workflow verifies the original ARM64 reference release:
- Package: `org.gtaghibli.game`
- Size: `250768178` bytes
- SHA-256: `87b29d90e464da970ac390e487374a2dc107a7ac59b0424ccbadf9810d201b6c`

It then builds fresh ARM64 and x86_64 APKs from the checked-out `feat/cloud-ai-android-agent` source. Both builds must pass archive, package, native architecture, and sensitive-permission checks. The current-branch APKs are uploaded as a separate Actions artifact; the x86_64 build is installed in the cloud emulator.

The new ARM64 APK is a branch QA build and does not replace the original reference release automatically.

## Source fixes
- The cinematic letterbox bars and text labels use `MOUSE_FILTER_IGNORE`; cinematic touch input is handled in `_input` and marked handled so it advances the story without activating gameplay controls.
- The cinematic emits `GTA_GHIBLI_CINEMATIC_FINISHED` only after it restores player physics.
- The third-person camera pivot is top-level, follows the player's position after physics, and keeps yaw/pitch in world space independently of player facing.
- Debug Android builds emit player input/world-position telemetry, camera yaw/pitch telemetry, and the actual virtual-joystick center. These traces are used only in debug builds to prove gameplay behavior.

## Regression tests
- `tests/cinematic_touch_regression_test.gd` verifies overlay controls do not consume touches, that touch advances every intro line, and that the sequence restores player physics and camera parenting.
- `tests/mobile_controls_regression_test.gd` tests UP, DOWN, LEFT, and RIGHT joystick input, actual 3D player displacement along each expected world direction, release behavior, camera follow position, camera stability while walking, and camera look from the far-right touch zone.
- `tests/test_cloud_android_agent.py` tests coordinate scaling, telemetry parsing, correct joystick/camera touch zones, verified movement displacement, camera rotation telemetry, and strict completion criteria.

## Runtime evidence gates
- The controller reads the exact joystick center from the running game and converts it to screenshot coordinates; it does not assume a fixed device resolution.
- A directional PASS requires the previous gesture to start at the measured joystick center, matching in-game input telemetry, and player world displacement of at least 0.06 units along the expected camera-relative direction.
- A camera PASS requires a swipe starting at or beyond 72% of screen width and a logged change in world-space camera yaw or pitch.
- An intro PASS requires the explicit `GTA_GHIBLI_CINEMATIC_FINISHED` marker.
- A stability PASS requires the Android app process to remain alive.
- Screenshot differences remain supporting evidence, not the sole proof of movement.
- Any model PASS claim that fails an independent gate is downgraded to `NOT_VERIFIABLE`.
- Workflow success requires all seven categories (`intro`, `up`, `down`, `left`, `right`, `camera`, `stability`) to be `PASS`.

## Build setup
The workflow downloads the official Godot 4.7 editor binary and verifies its SHA-512. It extracts only the Android debug template needed for the two debug export presets, rather than installing every platform's export templates.

## Gemini quota and cost
- Requests are spaced by at least 6.2 seconds by default and temporary HTTP 429/5xx/network failures receive bounded retries.
- Free-tier quotas vary by model, project, and account. No unlimited free usage is promised. Do not enable billing if zero cost is required.

## Evidence and limitations
- Evidence includes numbered screenshots, `agent-report.json`, logcat, original ARM64 reference identity, both current-branch APK fingerprints, and the installable APK build artifact.
- Evidence artifacts are retained for 14 days.
- A green workflow must be corroborated by the JSON report and screenshots; job status alone is insufficient.
- Cloud emulator results do not prove performance or touch behavior on a physical Infinix SMART 8.
- The emulator test uses sequential gestures, not simultaneous multi-touch.
- No `main` changes, PR creation, or merge are part of this workflow.
