# Android QA acceptance gate

When this workflow file is included in `main`, it runs for matching pull requests targeting `main` and for pushes to isolated `fix/android-qa-*` repair branches. It deliberately has no push trigger for `main`. It does not publish GitHub Releases, change Pages, or request repository write permissions. Build and emulator evidence remains in short-lived Actions artifacts.

## Automated gates

1. Godot 4.7 imports project resources and fails on import/script errors.
2. The mobile regression test checks four joystick directions at 720×1280, 1080×2400, 1440×2560, and 1600×720; actual 3D player movement; left/middle/right touch ownership; camera stability; and simultaneous movement plus camera look.
3. A negative control injects an 8-degree camera yaw drift and requires the same regression assertion to fail.
4. Python unit tests prove that only the exact HWUI 10-bit-format diagnostic ending in `EGL_SUCCESS` is treated as non-fatal. Android fatal exceptions, process death, ANR, Godot script/parser errors, shader failures, and hard EGL/GL errors remain fatal.
5. Godot exports both the current ARM64 device-testing preset and the current x86_64 emulator preset. APK package identity, archive integrity, sensitive permissions, sizes, and SHA-256 values are recorded.
6. The x86_64 API 35 emulator installs and launches the APK, verifies the app stays in the foreground, and observes the same process for 120 seconds. Screenshot, Logcat, process, activity, and gate reports are uploaded as short-lived Actions artifacts.

## Explicit limitations

- A successful x86_64 emulator run is not proof of ARM64 execution on a physical phone.
- A 120-second smoke test is not a long-duration stability, thermal, battery, or touch/GPU test on Infinix SMART 8.
- Artifacts are retained for 14 days and are not published as public releases.
- The workflow has `contents: read` only. It does not merge pull requests or modify repository branches.
