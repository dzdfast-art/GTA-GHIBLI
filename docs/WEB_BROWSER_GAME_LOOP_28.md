# GTA GHIBLI — Browser Game Loop audit (28 checks)

**Target under test:** the Godot Web Edition running in a browser. The browser is the device-under-test; there is no Android emulator, Firebase Test Lab, APK, or Infinix-device acceptance gate.

**Implementation branch:** `feat/browser-game-loop-28`  
**Branch base:** `main` at `e302ff023955d6019fbdb7df68ecbeb56eee7c9b`  
**Merge policy:** branch only; no merge and no changes to `main`.

## Status vocabulary

- `PASS`: the current test run measured the behavior and emitted evidence.
- `FAIL`: a required behavior did not meet its assertion.
- `NOT_VERIFIABLE`: the browser does not expose a trustworthy equivalent metric; no zero value or fabricated PASS is allowed.
- `NOT_RUN`: no test result exists yet.

A green check requires an actual successful assertion. Purple evidence IDs point to a JSON report line, screenshot, or Actions log from the same commit/run. A test run on a previous commit cannot be reused as proof for a later code change.

## The 28 checks

| # | Group | Browser-target check | Required evidence | Initial implementation state |
|---:|---|---|---|---|
| 1 | Build & integration | Detect browser as the runtime target | Browser identity + local HTTP origin | Implemented; pending CI |
| 2 | Build & integration | Integrate Game Loop telemetry with the live Godot scene | Live player, camera, region and engine-state telemetry | Implemented; pending CI |
| 3 | Build & integration | Run a local Browser Game Loop test harness | Local Node server + Playwright Chromium runner | Implemented; pending CI |
| 4 | Build & integration | Validate the Web export package | Non-empty HTML, JavaScript, WebAssembly and PCK | Existing export gate + new runner; pending CI |
| 5 | Build & integration | Produce local browser evidence instead of an APK | JSON report and screenshots in the ephemeral build directory | Implemented; pending CI |
| 6 | Build & integration | Calculate a reproducible Web package SHA-256 | ZIP byte count and SHA-256 | Implemented; pending CI |
| 7 | Movement & camera | Prove player movement from browser input | Before/after world position | Implemented; pending CI |
| 8 | Movement & camera | Prove forward/back/left/right separately | Four camera-relative movement projections | Implemented; pending CI |
| 9 | Movement & camera | Prove camera movement in four directions | Horizontal yaw and vertical pitch deltas | Implemented; pending CI |
| 10 | Movement & camera | Use browser input events, not direct engine-handler calls | Playwright keyboard/mouse event path | Implemented; pending CI |
| 11 | Movement & camera | Isolate simultaneous touch pointers | Left movement pointer + right camera pointer + clean release | Implemented for Chromium touch emulation; physical browser/device remains unverified |
| 12 | Movement & camera | Test at least four viewport sizes | 320×568, 390×844, 768×1024, 1280×720 | Implemented; pending CI |
| 13 | Movement & camera | Record DPR, aspect ratio and safe-area insets | Browser profile and CSS safe-area values with units | Implemented; pending CI |
| 14 | Memory & performance | Apply a browser-native memory threshold | Chromium JS heap ≤ 512 MiB when that metric is exposed | Capability-gated; pending CI |
| 15 | Memory & performance | Replace Android Swap with an honest browser equivalent | Browser API capability record; OS Swap remains unavailable | `NOT_VERIFIABLE` for OS Swap |
| 16 | Memory & performance | Use correct metric fields and units | Typed JSON fields, bytes and metric source | Implemented; pending CI |
| 17 | Memory & performance | Use browser memory metrics rather than Android PSS | JS heap / UA memory where exposed; Android PSS not fabricated | Browser metric capability-gated; Android PSS `NOT_VERIFIABLE` |
| 18 | Memory & performance | Mark unavailable metrics honestly | Null + `NOT_VERIFIABLE`, never zero/PASS | Implemented; pending CI |
| 19 | Memory & performance | Measure FPS using elapsed time | requestAnimationFrame count ÷ measured elapsed time | Implemented; pending CI |
| 20 | Memory & performance | Measure frame time and stutter | p50/p95/p99/max frame time in milliseconds | Implemented; pending CI |
| 21 | Memory & performance | Observe memory during four region transitions | One memory sample per region where available | Region transition test implemented; memory stability may be `NOT_VERIFIABLE` |
| 22 | Memory & performance | Fail when a region is missing or out of order | Exact sequence: Harbor City → Sapphire Coast → Pine Highlands → Amber Valley | Implemented; pending CI |
| 23 | Execution & reporting | Run Browser Game Loop instead of Firebase Test Lab | Local browser process; no Android testing service | Implemented; pending CI |
| 24 | Execution & reporting | Replace Android Intent with a browser launch contract | HTTP 200, WebGL2 canvas, Godot telemetry ready | Implemented; pending CI |
| 25 | Execution & reporting | Emit a structured JSON report locally | `browser-game-loop-28-report.json` | Implemented; pending CI |
| 26 | Execution & reporting | Fail on WebAssembly/page/WebGL startup failure | Closed gates for missing files, canvas, WebGL2 and runtime errors | Implemented; pending CI |
| 27 | Execution & reporting | Report movement/camera/memory/performance evidence | Structured report + evidence IDs | Implemented; pending CI |
| 28 | Execution & reporting | Record the browser environment profile | Browser version, UA, platform, locale, DPR, viewports, touch mode | Implemented; pending CI |

## Browser metric boundaries

Browser JavaScript cannot read Android `/proc/meminfo`, Android PSS, host OS Swap, free physical RAM or reliable system-wide memory pressure. `performance.memory` is Chromium-specific and reports the JavaScript heap; it does **not** include the complete Godot WebAssembly linear-memory allocation. `performance.measureUserAgentSpecificMemory()` is experimental and can be unavailable due browser policy or origin isolation. These data sources are kept separate and unavailable measurements are recorded as `NOT_VERIFIABLE`.

The two-finger test uses Chromium's CDP touch-event emulation. This proves the browser event path and pointer ownership in that test browser. It does not prove touch feel or compatibility on every physical mobile device. Firefox, Safari and other browsers also remain separate gates until they have real runs.

## Proof and run rules

1. Run the workflow on this branch and use the exact head commit and Actions run ID in the report.
2. Treat only checks marked `PASS` in that run as green.
3. Treat `NOT_VERIFIABLE` as purple/explicitly unverified, never green.
4. The workflow writes the report, screenshots, ZIP and SHA-256 on the temporary runner, prints evidence paths and deletes `web-edition/build` afterward. It does not retain or publish the playable game as a GitHub artifact.
5. A green Browser Game Loop run proves only the 28 listed browser checks against the current Web foundation. It does not claim the finished open-world game, all gameplay systems, cross-browser coverage, PWA offline launch, or physical-device compatibility are complete.

## Separate PWA/offline note

An earlier PWA/offline smoke attempt on another branch failed at offline page reload with `net::ERR_FAILED`. That result is a failure, not a pass, and is not concealed by this 28-check runner. PWA/offline caching must be fixed and verified as a separate acceptance gate before claiming offline delivery.

## Latest verified run — region traversal repair

**Browser Game Loop result:** PASS  
**GitHub Actions run:** [#47713759594](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/47713759594)  
**Tested code commit:** `03fb7b60a91185439225e9bbfa25ed076449aa7d`  
**Run outcome:** 27 `PASS`, 1 `NOT_VERIFIABLE`, 0 `FAIL`.

### Failed check #22 — repaired and verified

The earlier run #47713034801 failed because the player reached Harbor City, Sapphire Coast and Pine Highlands but did not cross into Amber Valley during the route assertion.

The repair changed the world collision layout:
- Replaced four adjacent per-region collision floor bodies with one `ContinuousWorldFloor` collider.
- The continuous floor spans 256 metres across the four region blockouts, removing the collision seam at the Pine Highlands / Amber Valley boundary (`x = 64)).
- Kept each region's visual ground mesh separate, so the district color treatment remains intact.
- Added a Godot foundation regression assertion that the continuous collision floor exists and covers at least 256 × 64 metres.
- Updated the browser route test to sprint through the real player input and physics path, record position/velocity/region samples, detect stalls, and assert that the player's world X coordinate physically crosses `64.0`.

**Evidence from the successful run:**
- Godot printed: `PASS: all four regions share one continuous 256m collision floor without a seam at x=64.`
- Browser check `BGL28-E22` printed `[PASS]`: all four regions were observed in the required order.
- Browser check `BGL28-E21` printed `[PASS]`: memory was sampled at all four region visits.
- The route assertion only passes when the observed sequence exactly matches Harbor City → Sapphire Coast → Pine Highlands → Amber Valley, and the final player X coordinate is at least 64.

### Exact evidence and boundaries from run #47713759594

- Checks `01–14`, `16–28` were `PASS`.
- Check `15` (host operating-system Swap / system memory pressure) was `NOT_VERIFIABLE`; page JavaScript has no standards-based access to that host OS metric. It is not counted as a failure or a green PASS.
- FPS on the Chromium software-rendered runner was 4.74, with p95 frame time 233.3 ms. This is a measured CI-browser performance result, not a claim that the game currently meets a smooth-play target on user hardware.
- Temporary Web package: 10,278,794 bytes.
- SHA-256: `c928426b5ad632e768cb58e7800ff00df1f53212e28a31e35d51163a838f865f`.
- The test report and screenshots were created on the ephemeral runner and then removed by the workflow. The exact check results, evidence IDs and package hash remain in the Actions log; no persistent cloud artifact was uploaded.

This result proves the 28-check browser loop against the current Web foundation on the pinned Chromium runner. It does not prove the entire open-world game is complete, nor physical-device touch feel, Firefox/Safari compatibility, or offline PWA launch.
