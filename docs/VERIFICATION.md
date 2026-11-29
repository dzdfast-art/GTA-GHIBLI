# GTA GHIBLI — Android and mobile-control verification

This document describes the automated evidence produced for the PR #1 follow-up repair branch. It is a verification plan and an evidence index; it does not itself claim that a build, emulator launch, or real-device test has passed. Always inspect the check runs attached to the exact commit SHA being evaluated.

## Repository history

- Original PR: [#1](https://github.com/dzdfast-art/GTA-GHIBLI/pull/1)
- Original PR merge: squash merge, merge commit `115d18820bdd0b464488564b7a04518d78fc6523`, merged on 2026-11-15.
- Current repair base: `e4c26a0e4e9d6945233b3032ed6966a7356103ab` (the current `main` tip when this repair branch was created).
- Repair branch: `fix/pr1-full-success-20261128`.

Because PR #1 used squash merging, its original topic-branch commits are not expected to appear as individual ancestors of `main`. The squash merge commit is the integration point. Do not treat the original branch's ahead/behind count as proof that its changes are missing.

## Automated Android build evidence

The Android workflow produces two separate exports:

1. `GTA-GHIBLI-debug.apk`: ARM64 device build. The existing `Android Debug (ARM64)` preset remains unchanged in architecture selection and package ID.
2. `GTA-GHIBLI-qa-x86_64.apk`: x86_64-only build for the GitHub-hosted Android emulator. This is a QA preset, not the release/device preset.

The build validates that both APKs are non-empty ZIP archives and that the package identifier is `org.gtaghibli.game`. It records the ARM64 APK's exact byte size, SHA-256 digest, Android badging, and declared permissions. The privacy audit rejects unexpected sensitive permissions, including camera, microphone, media-library, contacts, location, SMS, and call-log permissions.

A trusted branch push or manual workflow run publishes the ARM64 APK and its verification metadata as a public GitHub pre-release. The publish job is skipped for `pull_request` events. Its verification step downloads the asset without authentication, checks the HTTP response, and compares the downloaded bytes and SHA-256 digest against the locally built APK. The workflow also retains the ordinary Actions artifact as a separate CI artifact.

## Emulator smoke test

The `emulator-smoke` job uses the x86_64 QA APK on an Android API 35 Google APIs emulator with a Pixel 5 profile and a pinned landscape orientation. The reusable `tools/android_emulator_smoke_test.sh` helper must:
- verify that the emulator has completed booting and reports the x86_64 ABI;
- install the package using `adb install -r`;
- launch it using Android's monkey launcher (not the timeout-prone `am start -W`);
- detect and dismiss Android's one-time immersive-mode confirmation dialog, then verify that it is gone;
- confirm that the package process remains alive for at least 20 seconds and that the game is the resumed foreground activity;
- capture `screenshot.png`, process-filtered `app-logcat.txt`, install/launch output, and device/activity metadata;
- fail on app crashes, fatal Android signals, Godot script/parser errors, or shader failures not explicitly classified below.

The evidence is uploaded as the `emulator-evidence` Actions artifact even when the smoke-test step fails, so the failure can be diagnosed. The script records a specific known Google SwiftShader backend warning separately: Godot 4.7 may log `Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)` on the Android emulator's SwiftShader driver. Only this exact signature, when the log also identifies SwiftShader, is non-fatal to the emulator process check. Other shader compile/link failures remain fatal, and the known warning is not reported as a clean graphics result. This emulator-backend exception does not certify the rendering behavior of physical devices.

## Mobile joystick and camera regression coverage

The Godot regression test reads the real action mapping from `scripts/ui/mobile_controls.gd`. The tested movement actions are `ui_up`, `ui_down`, `ui_left`, and `ui_right`. It checks all four directions at each of these viewport sizes:

- 720 × 1280
- 1080 × 2400
- 1440 × 2560
- 1600 × 720

For each layout it verifies that the joystick remains in the visible viewport, each drag activates only the expected movement action, and the resulting input vector has the expected direction. It also advances the actual player physics and checks displacement in the expected world-space direction.

Camera tests verify that a left-side joystick touch and the reserved middle band do not start camera look, that the far-right touch region does rotate the camera, and that moving while deliberately dragging the camera preserves the user's camera input. Turning the player body must not rotate the camera's world-space yaw by itself.

### Negative-control / mutation test

The same regression test supports the test-only environment variable `GTA_GHIBLI_TEST_MUTATE_CAMERA=1`. When enabled, it injects an 8-degree camera yaw drift during forward joystick movement. The Godot validation workflow runs this mode in a separate step and expects a non-zero exit plus the specific camera-drift assertion message. A zero exit, or a failure for an unrelated reason, fails the CI step. This demonstrates that the regression assertion can detect a deliberately introduced fault; it is not a change to runtime gameplay code.

## Limits of automated evidence

An emulator install/launch is stronger evidence than a headless parse test, but it is not the same as testing on a physical Android phone. It does not certify every GPU driver, touch digitizer, aspect ratio, manufacturer skin, thermal profile, or performance level. The x86_64 QA export is not a replacement for installing the ARM64 APK on a real device.

Do not claim that touch controls, camera feel, performance, or the final player experience are fully verified on physical Android hardware until the ARM64 build has been installed and manually exercised on one or more real devices. Record the device model, Android version, APK SHA-256, test date, and observed result when that manual test is performed.

## Acceptance and review rule

Do not merge the repair PR until the exact final head SHA has successful Godot validation, successful ARM64 and x86_64 APK builds, a successful Android emulator smoke test with screenshot and logcat evidence, a publicly downloadable ARM64 Release asset whose digest matches the build, and a passing negative-control step. Also inspect all checks on the PR head SHA and obtain a genuine human review or a clearly recorded maintainer sign-off. A passing workflow on an earlier commit does not prove the final commit.
