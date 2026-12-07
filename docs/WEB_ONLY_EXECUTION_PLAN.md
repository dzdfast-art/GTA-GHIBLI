# GTA GHIBLI — Browser-First Game Loop Execution Plan

**Date:** 2026-12-07  
**Target:** the standalone Godot 4.7 Web Edition in a Chromium browser.  
**Working branch:** `work/browser-touch-evidence-20261207`  
**Base branch:** `feat/browser-game-loop-28` at `db9fd778982502c4694b282a7d32807cc4acffef`  
**Protected scope:** no changes to `main`, no merge, no Android APK acceptance gate, no Android emulator, no Infinix-device acceptance gate.

## Purpose and scope

The agreed direction is to use the browser itself as the execution and test environment. The web edition is the target under test. Browser viewport profiles and Chromium touch emulation are used to exercise the mobile-style controls. This is not an Android virtual device and does not reproduce Android framework APIs.

Android-only requirements are replaced with web equivalents when an equivalent exists. Where no trustworthy browser equivalent exists, the result must be `NOT_APPLICABLE` or `NOT_VERIFIABLE`; it must never be reported as a browser PASS.

The native Android application and its Firebase Manifest/Intent workflow are outside this browser-first acceptance path. The standalone `web-edition/` project remains the target.

## Evidence vocabulary

- `PASS`: the current run executed the assertion and emitted evidence.
- `FAIL`: the current run executed the assertion and it did not meet its acceptance condition.
- `NOT_VERIFIABLE`: the browser/CI environment does not expose a trustworthy measurement.
- `NOT_APPLICABLE`: the original requirement is specific to Android/Firebase and is intentionally not part of browser acceptance.
- `NOT_RUN`: no result exists for the current code/run.

A previous green run is historical evidence only. It cannot prove a later code revision. Every accepted result must identify the exact commit and Actions run.

## Mapping of the original 28 requirements to browser acceptance

| Original # | Original subject | Browser-first replacement / acceptance rule |
|---:|---|---|
| 1 | Android export platform detection | Detect and report the browser target, local HTTP origin, Godot Web runtime, and active WebGL2 context. Android platform detection is `NOT_APPLICABLE`. |
| 2 | Add Game Loop activity to Android Manifest | Publish live Godot player/camera/region telemetry to the browser test bridge. Android Activity injection is `NOT_APPLICABLE`. |
| 3 | Firebase Test Lab Manifest intent/MIME/metadata | Use a documented browser launch contract: HTTP 200, visible WebGL2 canvas, and ready telemetry. Android Intent/MIME/meta-data are `NOT_APPLICABLE`. |
| 4 | Verify custom Android APK Manifest | Verify non-empty Web export HTML, JavaScript loader, WebAssembly module and PCK data. |
| 5 | Upload APK artifact | Preserve the browser JSON report, Web ZIP, runner log and screenshots as a GitHub Actions artifact. |
| 6 | APK SHA-256 | Calculate Web ZIP byte size and SHA-256 and record both in the JSON report and Actions log. |
| 7 | Prove Android player movement | Prove movement in the live Web game through browser input events; mobile joystick touch events are the primary movement proof. |
| 8 | Four joystick directions | Independently test forward/backward/left/right through Chromium mobile touch events and project player displacement onto the live camera-relative axes. |
| 9 | Four camera directions | Test left/right yaw and up/down pitch using the right-side mobile touch camera region. |
| 10 | Avoid synthetic direct handler calls | Dispatch touch events through Chromium's input pipeline; do not invoke Godot `_input`/`_unhandled_input` methods directly. |
| 11 | Simultaneous movement and camera touches | Use two concurrent touch pointers in a mobile Chromium context; assert independent ownership and clean release. This is emulated browser touch, not a physical finger test. |
| 12 | Different Android screen sizes | Verify the game canvas at 320×568, 390×844, 768×1024 and 1280×720 viewports. |
| 13 | DPR, ratios and safe area | Record viewport dimensions, aspect ratio, DPR and CSS `env(safe-area-inset-*)` values with units. These are browser profile values, not Android Display APIs. |
| 14 | Android RAM limits | Apply a 512 MiB JavaScript heap ceiling when Chromium exposes `performance.memory`; unavailable values remain `NOT_VERIFIABLE`. WebAssembly linear memory is a separate measurement and must not be fabricated from JS heap. |
| 15 | Android Swap limit | Record Linux CI host Swap through a separate Node/procfs sidecar, explicitly scoped to the whole CI host. It is not browser-page memory or user-device Swap. No phone Swap claim is allowed. |
| 16 | Swap field naming | Keep metric names and units explicit. Do not mislabel frame count as memory. The Firebase-specific `nb_swap` meaning is out of scope here; browser metrics use their own names. |
| 17 | Android PSS | Record browser-native JavaScript heap only when available. Android PSS is `NOT_APPLICABLE` to this test target. |
| 18 | Missing `/proc/meminfo` handling | Represent unavailable browser/host measurements as `null` plus `NOT_VERIFIABLE`; never substitute zero. |
| 19 | FPS calculation | Count `requestAnimationFrame` callbacks and divide by measured elapsed wall time. |
| 20 | Frame-time/stutter detail | Record P50/P95/P99/maximum frame time in milliseconds. Also report a separate 30 FPS / 50 ms P95 interactive quality target. |
| 21 | Memory through four regions | Take available browser JS-heap samples at each observed region. Enforce the 64 MiB range only when all required measurements exist; otherwise report `NOT_VERIFIABLE`. |
| 22 | Fail on missing/out-of-order regions | Walk the actual game world and require exact order: Harbor City → Sapphire Coast → Pine Highlands → Amber Valley. Missing, out-of-order or stalled traversal fails. |
| 23 | Firebase Test Lab execution | Run Browser Game Loop in local Chromium against the exported Web build. Firebase Test Lab is `NOT_APPLICABLE`. |
| 24 | Firebase Intent reception | Replace the Android Intent contract with local HTTP 200 + visible WebGL2 canvas + ready live telemetry. |
| 25 | Firebase `logFile` output | Write a structured Browser Game Loop JSON report and persist it as a workflow artifact. Android `logFile` URI is `NOT_APPLICABLE`. |
| 26 | AndroidRuntime/Activity failure report | Fail closed on missing Web export files, canvas, WebGL2, startup telemetry, failed requests or JavaScript runtime errors; preserve a failure report when possible. |
| 27 | Actual Firebase JSON reports | Persist browser JSON containing movement, camera, touch, regions, memory, performance, package and evidence references. |
| 28 | Infinix SMART 8 device test | Record Chromium version, user agent, platform, locale, viewport, DPR, touch capabilities and mobile-emulation profile. This does not certify an Infinix or physical-device browser. |

## Performance interpretation

The previous successful baseline run `47758891280` on commit `db9fd778982502c4694b282a7d32807cc4acffef` reported 28 PASS checks. Its measured Chromium software-renderer performance was approximately 4.61 FPS with P95 frame time around 250 ms. This is a poor result for interactive gameplay, even though the prior runner only checked that a frame metric existed.

The updated runner records the WebGL renderer and adds a separate quality gate:
- Target: at least 30 FPS.
- Target: P95 frame time no higher than 50 ms.
- If the runner uses SwiftShader, llvmpipe or another software renderer, the quality gate is `NOT_VERIFIABLE` for hardware gameplay quality. The observed FPS/frame times remain in the report and must not be hidden.
- If a hardware/unknown renderer is in use and the targets are missed, the quality gate is `FAIL`.

A PASS for metric collection is not the same as meeting the performance target.

## Evidence retention

The Web CI must upload, before cleanup:
- `web-edition/build/GTA-GHIBLI-Web.zip`
- `web-edition/build/browser-game-loop-28-report.json`
- `web-edition/build/browser-game-loop-28.log`
- `web-edition/build/browser-game-loop-evidence/` screenshots

Artifact retention target: 30 days. Upload uses `if: always()` so reports/screenshots are retained on failed runs too, when the files were produced.

## Work plan — 12 implementation stages

1. Establish isolated browser-first branch and preserve `main`.
2. Audit the standalone Web project, export workflow and current Browser Game Loop.
3. Map all 28 Android-focused requirements to valid browser equivalents.
4. Verify Web export/startup, WebGL2, WebAssembly/PCK and runtime error gates.
5. Prove the visible mobile joystick in four directions using browser touch events.
6. Prove camera movement in four touch directions and verify simultaneous two-pointer ownership.
7. Test four viewport sizes and record DPR/aspect/safe-area data.
8. Measure browser heap and label unsupported system memory metrics honestly.
9. Measure elapsed-time FPS and frame-time percentiles; apply renderer-aware quality gate.
10. Traverse the four actual named regions in order and measure region memory where supported.
11. Produce structured JSON, screenshots, logs, Web package ZIP and SHA-256; retain artifacts on success or failure.
12. Re-run the entire workflow on the final branch head, inspect the exact report and logs, then issue the evidence-based 28-item status.

## Current implementation status on this branch

- Isolated working branch created from the existing Browser Game Loop branch.
- Updated browser runner to exercise all four joystick directions through Chromium mobile touch events.
- Updated browser runner to exercise all four camera touch directions.
- Original keyboard/mouse tests remain as supplementary checks, not the primary mobile joystick/camera proof.
- Added WebGL renderer identification and a separate interactive performance quality gate.
- Updated Web CI to trigger on this branch and persist the Web package, JSON report, log and screenshots before cleanup.
- These changes are **not yet verified by a workflow run on this branch**. The next Actions run is required before any newly changed checks can be marked PASS.

## Known boundaries and limitations

- Chromium CDP touch emulation validates the browser event-to-Godot input path. It is not a physical finger/device test.
- CI host Swap is whole-host data; it is not attributable to Chromium or the game process.
- Browser JavaScript cannot read Android PSS or the user's OS Swap.
- A software-rendered CI run can demonstrate code correctness and produce metrics, but cannot certify hardware gameplay FPS.
- The existing Web edition is a standalone project and must not silently be described as the native Android app.
- No edits to `main`, no merge and no deployment to public GitHub Pages are part of this task.

## Current known baseline evidence

- Historical baseline Actions run: [47758891280](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/47758891280)
- Historical baseline branch: `feat/browser-game-loop-28`
- Historical baseline commit: `db9fd778982502c4694b282a7d32807cc4acffef`
- Baseline report line in Actions logs: `BROWSER_GAME_LOOP_28_RESULT={"pass":28,"not_verifiable":0,"fail":0,...}`
- Baseline SHA-256: `dcdbfaa2e594fd0a2db4d4fd0574723a693dc10583f0df63f4eb68171031b1be`
- Baseline output was ephemeral and not uploaded as an artifact. The updated workflow corrects that evidence-retention gap.

