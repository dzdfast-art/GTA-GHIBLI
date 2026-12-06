# Cloud Android AI Agent QA

## Purpose
Build the current branch's ARM64 and x86_64 Android debug APKs from the same source revision, then run the x86_64 APK on a disposable GitHub-hosted Android emulator. Gemini proposes bounded UI actions; the controller checks screenshot changes, camera touch-zone eligibility, cinematic completion, and Android process state before accepting PASS claims.

This does not connect to, control, or test the owner's physical phone.

## APK identity
The workflow first verifies the original ARM64 reference release:
- Package: `org.gtaghibli.game`
- Size: `250768178` bytes
- SHA-256: `87b29d90e464da970ac390e487374a2dc107a7ac59b0424ccbadf9810d201b6c`

It then builds fresh ARM64 and x86_64 APKs from the checked-out `feat/cloud-ai-android-agent` source. Both new APKs must pass archive, package, native architecture, and sensitive-permission checks. The current-branch APKs are uploaded as a separate Actions artifact; the x86_64 build is installed in the cloud emulator.

The new ARM64 APK is a branch QA build and does not replace the original reference release automatically.

## Source fixes and regression tests
- The cinematic letterbox bars and text labels use `MOUSE_FILTER_IGNORE`, and the cinematic consumes touch input in `_input` so a tap can skip the introduction instead of being intercepted by the overlay.
- The cinematic emits `GTA_GHIBLI_CINEMATIC_FINISHED` only after it restores the player's physics processing.
- `tests/cinematic_touch_regression_test.gd` verifies that cinematic overlay controls do not consume touches and that tapping advances through every opening line and finishes the sequence.
- `tests/mobile_controls_regression_test.gd` tests UP, DOWN, LEFT, and RIGHT joystick input, actual player displacement, release behavior, camera stability while walking, rejection of left/middle camera touches, and far-right camera look.

## Screenshot evidence gates
- Model coordinates are normalized from 0 to 1000 and converted to exact screenshot pixels.
- A directional PASS requires the preceding applied swipe to match that direction and at least `0.3%` of downsampled screenshot pixels to change.
- A camera PASS requires the preceding swipe to start at or beyond 72% of screen width (the game's camera capture zone) and the screenshot to change visibly.
- An intro PASS requires the explicit `GTA_GHIBLI_CINEMATIC_FINISHED` log marker.
- A stability PASS requires the Android app process to still be running.
- Model self-reports that fail these checks are downgraded to `NOT_VERIFIABLE`.
- Workflow success requires all seven categories (`intro`, `up`, `down`, `left`, `right`, `camera`, `stability`) to be `PASS`.

## Gemini quota and cost
- Requests are spaced by at least 6.2 seconds by default and temporary HTTP 429/5xx/network failures receive bounded retries.
- Free-tier quotas vary by model, project, and account. No unlimited free use is promised. Do not enable billing if zero cost is required.

## Evidence and limitations
- Evidence includes numbered screenshots, `agent-report.json`, logcat, the original ARM64 reference identity, both current-branch APK fingerprints, and the APK build artifact.
- Evidence artifacts are retained for 14 days.
- A green workflow must be corroborated by the JSON report and screenshots; the job status alone is insufficient.
- Cloud emulator results do not prove performance or touch behavior on a physical Infinix SMART 8.
- The emulator test uses sequential gestures, not simultaneous multi-touch.
- No repository `main` changes, PR creation, or merge are part of this workflow.
