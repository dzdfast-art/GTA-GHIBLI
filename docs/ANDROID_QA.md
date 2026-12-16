# GTA GHIBLI — Android QA on current main

This workflow restores an isolated Android QA path without merging historical PR #119 or publishing an APK publicly.

## Scope

- ARM64 debug APK: device-installable test build.
- x86_64 debug APK: emulator-only QA build.
- Package identity must remain `org.gtaghibli.game`.
- Both APKs are checked as ZIP archives and inspected for the expected package ID and sensitive permissions.
- APKs and evidence are uploaded only as GitHub Actions artifacts with a 14-day retention period. No GitHub Release or public pre-release is created.

## Emulator acceptance

The x86_64 APK is installed on an Android API 35 x86_64 emulator. The helper waits for Android boot, installs and launches the game, handles the first-run immersive-mode confirmation if present, confirms the app is foregrounded, and verifies that the same process remains alive for 120 seconds.

The helper saves the screenshot, app-scoped Logcat, install/launch output, activity state, ABI, and result summary. The warning `W HWUI: Failed to initialize 101010-2 format, error = EGL_SUCCESS` is retained in the evidence but is not treated as a crash. Fatal Android signals, process death/restart, Godot script/parser failures, loss of foreground activity, and unrecognized shader errors remain failures.

## Mobile control regression

The Godot regression suite checks four-way joystick mapping on four viewport sizes (720×1280, 1080×2400, 1440×2560, and 1600×720), actual player displacement, touch-zone isolation, camera look, simultaneous movement and camera input, and camera independence from player yaw. A negative-control run injects an 8-degree camera drift and must fail on the expected assertion.

## Limits

A passing x86_64 emulator run is not a physical-device test. An ARM64 APK build is not proof that the APK runs on physical hardware. Record device model, Android version, APK SHA-256, test date, and results separately when a real device is tested.

The workflow is intentionally read-only (`contents: read`), does not publish Releases, does not deploy Production, and does not modify repository settings.
