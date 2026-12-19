# Daily Web engineering update — 2026-12-16

## Source-of-truth reconciliation

- Repository: `dzdfast-art/GTA-GHIBLI`; repository visibility is still **public**. No visibility or repository setting was changed.
- Current `main` SHA read directly from GitHub: `464f5dbb2a3cd0a7cc6e4f9bbdf4fe8073e6c21b`. No write to `main`.
- Web branch: `web/standalone-from-empty-2026-11-22`; exact head at audit time: `ab9977c10baf2f134a21af270118a1c5c0638a8c`.
- Historical PR #35 is **CLOSED and MERGED**, merge commit `4b9c657d21870d0e2e947c041db8c2abd3ad7bdf`, merged 2026-11-22. It is not Draft/open; no PR state change was attempted.
- The branch's latest commits are `7e828be6fc7b4f219997dd294d2eb812012ec7c9` (road collision source), `ad12bc5a5c3b683736bbc3ea52c72c2238c13001` (initial collision regression), `154d8ae249f816518f46e09daf85e64caf1fd514` (test lookup corrected), and `ab9977c10baf2f134a21af270118a1c5c0638a8c` (documentation evidence correction).
- Road surfaces are authored as `StaticBody3D` with a `BoxShape3D` collider matching the visible `BoxMesh` dimensions. The foundation test locates the mesh by node type and checks the collider geometry. This proves structural scene setup under the regression test, not vehicle traversal over every road or collision-aware GPS endpoint connectors.

## Exact-head CI evidence

- Web CI run [#49513425779](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/49513425779) tested exact head `ab9977c10baf2f134a21af270118a1c5c0638a8c` and concluded **SUCCESS** on 2026-12-15.
- Its job [Godot 4.7 Web export and Chromium validation](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/49513425779/job/152433850271) passed JSON validation, research/helper validation, Godot import, gameplay foundation regression, WebAssembly export, export-file verification, Chromium localhost/WebGL 2 smoke, and temporary size/hash measurement/cleanup steps.
- The prior failure [#49513107398](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/49513107398) was on older exact head `ad12bc5a5c3b683736bbc3ea52c72c2238c13001`; its test incorrectly assumed a default mesh child name. The corrected lookup was committed in `154d8ae249f816518f46e09daf85e64caf1fd514`. The successful #49513425779 run supersedes that failure for the current head.
- Actions artifacts for #49513425779: **0**. The workflow records export measurement and cleanup; no public download artifact was uploaded. The numeric export size and ZIP SHA-256 were not present in the API evidence retrieved during this audit, so no new size/hash is asserted here.
- CI success is a Web smoke/regression result, not full-game acceptance or proof of manually reviewed visuals. Chromium only; Firefox/Safari remain NOT VERIFIED.

## Current status and blockers

- Road surface collision geometry: **IMPLEMENTED**; regression and Godot/Web/Chromium pipeline: **TESTED** at exact head `ab9977c10baf2f134a21af270118a1c5c0638a8c`.
- GPS road-graph routing: **PARTIALLY IMPLEMENTED**. Dijkstra, directed-edge handling, bounded endpoint snapping, detours and unreachable destinations are covered by the foundation regression. Physics-space obstruction checks for start/destination connectors against buildings, terrain and water are **NOT VERIFIED / PLANNED**.
- Full detailed four-region world, interiors, terrain transitions/bridges/streaming, final character rigs/animations, campaign, unified process-restart persistence, expanded vehicle classes, combat, pedestrian/traffic/police AI, weather, complete menus and Arabic RTL, bundled original audio and human Arabic voice acting remain **PLANNED / PARTIALLY IMPLEMENTED** as applicable; the project remains an early playable blockout foundation.
- Genuine 4 GB unique-content target: **NOT ACHIEVED**. Do not inflate with filler or duplicates; no current exact-head numeric size/hash is claimed.
- Publication-policy conflict remains: `main` includes PR #155's Pages-related workflow history, and the repository is public. This run did not deploy, change Pages settings, modify workflows, or alter repository visibility. Keep future exports ephemeral/local-only as instructed.

## Next engineering gate

Add deterministic physics-space tests for route endpoint connectors: clear road access, building obstruction, terrain/water obstruction, valid detour and fully blocked destination. Do not call GPS physically reachable until these tests pass. No main, PR, publication or repository-setting changes were made in this audit.

---

# Daily Web engineering update — 2026-12-15

- Repository: `dzdfast-art/GTA-GHIBLI`; main read-only SHA: `464f5dbb2a3cd0a7cc6e4f9bbdf4fe8073e6c21b`.
- Development branch: `web/standalone-from-empty-2026-11-22`; starting SHA: `26d620a35558dd00230edc9b03b75792cf53d06d`.
- Historical PR #35 remains CLOSED and MERGED (merge commit `4b9c657d21870d0e2e947c041db8c2abd3ad7bdf`). No PR state, main ref, repository settings or publication settings were changed.
- Changes on the Web branch:
  - `web-edition/scripts/world/world_builder.gd`: each generated road surface is now a `StaticBody3D`; the visible `BoxMesh` is paired with a `CollisionShape3D` using a `BoxShape3D` with identical dimensions and transform. This adds physical road collision geometry; it does **not** yet prove collision-safe GPS endpoint connectors, road continuity at junctions, or vehicle traversal across every edge.
  - `web-edition/tests/web_foundation_test.gd`: regression assertions require the main arterial road to be a `StaticBody3D`, contain both its visible mesh and a `BoxShape3D` collider, and match mesh/collider dimensions.
- Commits: source `7e828be6fc7b4f219997dd294d2eb812012ec7c9`; regression test / branch head `ad12bc5a5c3b683736bbc3ea52c72c2238c13001`.
- CI run [#49513107398](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/49513107398) tested exact head `ad12bc5a5c3b683736bbc3ea52c72c2238c13001` and **FAILED** at the gameplay foundation regression. Godot 4.7 setup, JSON validation, Python helper tests and project import passed; export and Chromium steps were skipped. The first regression assertion incorrectly assumed a default child node name for the road mesh. The test was corrected to locate children by type.
- Corrected test commit: `154d8ae249f816518f46e09daf85e64caf1fd514`. Exact-head rerun [#49513308022](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/49513308022) was still **IN PROGRESS** at the time of this update. No success, browser result, export size or hash is claimed for the corrected head.
- Validation status for the road collision change: **NOT VERIFIED pending exact-head rerun**. The first failure was a test lookup defect, not evidence that the collider itself is missing; only the corrected rerun can establish that the new assertion and downstream Web checks pass.
- Existing route planning still uses graph Dijkstra and bounded nearest-node snapping. Collision-aware start/destination connectors and physics obstruction tests for buildings/water/terrain remain **PLANNED / NOT VERIFIED**. Road body collision geometry is implemented in source but its in-engine behavior remains pending CI.
- The 4 GB genuine unique-content milestone remains **NOT ACHIEVED**. No source-size or export-size measurement is claimed for this new head yet.
- Main still contains a Pages-related merge in its history; this branch update creates no deployment and does not alter Pages settings/workflows on main.
- Next gate: obtain the exact-head CI result, then add deterministic physics-space tests for unobstructed and obstructed route connectors before describing GPS as physically reachable.

---

# Daily Web audit — 2026-12-14 (GitHub source-of-truth)

- Repository: `dzdfast-art/GTA-GHIBLI`, public; default branch `main`.
- Exact current `main` SHA read from GitHub: `464f5dbb2a3cd0a7cc6e4f9bbdf4fe8073e6c21b`. No write to main was made.
- Exact Web branch SHA before this documentation audit: `065d697a1880d17c5a084cc24ea0bbcaecea45c9`.
- Branch comparison: **27 commits ahead, 110 behind; diverged**. Merge base: `fd9c6cbdf85fd804bfcbeed27b7e26fe5c486d6c`. No merge, rebase, reset or force-push was performed.
- Historical PR #35 is **CLOSED and MERGED**, not Draft/open. GitHub reports merge commit `4b9c657d21870d0e2e947c041db8c2abd3ad7bdf`, merged at `2026-11-22T13:56:51Z`. No PR state change was attempted.
- Exact-head Web CI run [#703](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/49095419913) tested `065d697a1880d17c5a084cc24ea0bbcaecea45c9` and concluded **SUCCESS**. All 14 job steps passed: checkout, Godot 4.7 + templates, JSON/research/helper validation, import, gameplay foundation regression, WebAssembly export, HTML/JS/WASM/PCK checks, Chromium localhost/WebGL 2 smoke, temporary measurement and cleanup.
- Browser evidence from run #703: Chromium 140; local `127.0.0.1`; 1280×720 canvas; WebGL 2 initialized; WASD/right-mouse drag/map-key events delivered; no external requests and no runtime errors. This is smoke/regression evidence, not full visual, full-game or cross-browser acceptance.
- Exact run #703 measurements: uncompressed Web export `39,890,050` bytes (`38.042 MiB`, 7 files); ZIP `10,289,062` bytes (`10.289 MB`, `9.812 MiB`); ZIP SHA-256 `6032163900eb86996ae796cf7f15c34ea1d8e0d5732c31b250b6605f35199afe`. The job log confirms export and ZIP were deleted and no Actions artifact was uploaded. These totals include the Godot runtime and current game pack; they do not represent 4 GB of unique authored content.
- Actions artifacts for run #703: **none**.
- Road-network source, full world-builder source, road graph JSON and foundation regression were inspected. The road graph explicitly documents that start/destination endpoints connect to nearest nodes using straight connectors and that this is not obstacle-aware. Road surfaces are generated as `MeshInstance3D` geometry; the current road builder does not attach a road collision body/shape. Existing tests verify graph connectivity, direction, snapping radius, same-node routing, closed-edge detours and unreachable graph destinations, but do not test physical obstruction or drivable road collision. Therefore GPS remains **PARTIALLY IMPLEMENTED / NOT VERIFIED for physical reachability**, and road collision remains **NOT VERIFIED**. No code was changed because a physics-aware implementation could not be safely validated in this run with Godot/browser execution; do not claim it fixed.
- **Publication-policy conflict on main:** current main contains merge commit `464f5dbb2a3cd0a7cc6e4f9bbdf4fe8073e6c21b`, titled “Separate Web Edition build and GitHub Pages deployment jobs” (PR #155). The repository's current Web workflow on main is named “GTA GHIBLI Fresh Web Edition CI (no public build artifact)”, but the main commit history explicitly records a Pages deployment workflow. This conflicts with the current no-publication instruction. This run did not modify main, Pages settings, deployments or workflows. The isolated Web branch workflow inspected here has no deploy job and only ephemeral local export/cleanup.
- The Web branch is substantially behind current main. No attempt was made to merge or rebase it, since that would violate the isolation/no-merge boundary and could import unrelated legacy changes. Its branch and CI remain independently testable.
- No gameplay source, scene, data, asset, workflow, repository setting or PR state was changed in this run. This entry records a source-of-truth audit only.
- Next engineering gate: introduce collision-backed road surfaces and physics-validated endpoint connectors, with deterministic regressions for clear route, building obstruction, terrain/water obstruction, valid detour and fully blocked route. Only then may GPS be described as physically validated.

---

# Daily Web audit — 2026-12-13 (GitHub source-of-truth)

- Repository: `dzdfast-art/GTA-GHIBLI`, public, default branch `main`.
- Exact `main` SHA from GitHub compare: `bc763b2f7479b8675f26ec29bc3d5b0eff940292`. No main write was performed.
- Web branch `web/standalone-from-empty-2026-11-22` exact tested ref before this documentation update: `d09169e62541a8416aff40eebb4020dca80d1206`.
- Branch comparison before this update: **25 commits ahead, 47 behind; diverged**. Merge base: `fd9c6cbdf85fd804bfcbeed27b7e26fe5c486d6c`. No merge, rebase, force-push or branch reset was performed.
- Historical PR #35 is **CLOSED and MERGED**, merged at `2026-11-22T13:56:51Z` with merge commit `4b9c657d21870d0e2e947c041db8c2abd3ad7bdf`. It is not Draft/open and was not altered.
- Exact-head Web CI run [#628](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48957169108) tested `d09169e62541a8416aff40eebb4020dca80d1206` and concluded **SUCCESS**. Its single job completed Godot 4.7 setup/import, JSON validation, research registry/helper validation, gameplay foundation regression, WebAssembly export, export-file checks, Chromium installation, localhost browser smoke, package measurement and cleanup.
- Foundation regression passed: four-region coordinate mapping; minimap coordinate conversion/live player marker; 16-node/16-edge graph and road geometry; one-way traversal/reverse rejection; same-node route retains shared graph node; off-network start/destination rejection; duplicate-edge rejection with stale-graph clearing; Nora route, closed-edge detour and unreachable route when lighthouse access is closed; route delivery to minimap; keyboard movement; sedan enter/drive/exit; Claire/Nora Mission 001 and idempotent $250 reward; mission stage and $600 wallet restoration in a new manager instance.
- Chromium 140: local `127.0.0.1` export, 1280×720 canvas, WebGL 2 initialized, WASD/right-mouse drag/map-key events delivered, no external requests and no browser runtime errors. This is a smoke test, not full-game or cross-browser acceptance.
- Exact temporary package measurement from run #628: uncompressed export `39,890,050` bytes (`38.042 MiB`, 7 files); ZIP `10,289,063` bytes (`10.289 MB`, `9.812 MiB`); ZIP SHA-256 `8670bb3199d157f7ad3e1394ab717e8907f262467abe4773115e38cc42fd214b`. CI log confirms temporary outputs were deleted and no Actions artifact was uploaded. These totals include the Godot runtime and current small game pack, not 4 GB of unique authored content.
- Actions artifacts for run #628: **none**.
- Road-network source and foundation test were inspected. GPS still uses bounded nearest-node snapping and straight endpoint connectors; it does not perform physics-space collision checks against buildings, cliffs, water or terrain. Obstructed endpoint connectors are not covered. Collision-aware GPS remains **PLANNED / NOT VERIFIED**.
- The game remains a playable foundation/blockout, not a complete open world. Detailed buildings/interiors/terrain/bridges/streaming, finished character rigs/animations, complete campaign, unified world persistence, additional vehicle classes, combat, pedestrian/traffic/police AI, weather, complete menus/Arabic RTL, original bundled audio and expressive Arabic voice acting remain incomplete.
- The 4 GB genuine unique-content milestone is **NOT ACHIEVED**. No filler or duplicate assets should be used.
- Publication boundary: prior audit identified main-history commit `4169be439d8bb34f299b6bb900166a1b13327002` associated with GitHub Pages publication. This run created no deployment and did not change Pages settings or workflows. Future Web exports remain ephemeral/local-only.
- Changes: documentation only. No gameplay source, scene, data, asset, workflow, repository setting, PR state or main ref was changed.
- Next engineering gate: inspect actual world collision layers and road surfaces, then implement collision-aware endpoint projection/connectors with deterministic tests for clear road, building obstruction, terrain/water obstruction, valid detour and fully blocked route. Do not mark GPS collision-safe until these pass.

---

# Daily Web audit — 2026-12-12 (GitHub source-of-truth)

- Repository default branch `main`: `bc763b2f7479b8675f26ec29bc3d5b0eff940292` (read directly from the GitHub branch API; commit dated 2026-12-11).
- Web development branch `web/standalone-from-empty-2026-11-22`: `032af80942a77cb027b8d3e330e068c1bc5c1098`.
- Historical PR #35 is **CLOSED and MERGED** at `2026-11-22T13:56:51Z`; it is not Draft/open. No PR action was taken.
- Branch comparison against current main is **diverged**: Web branch is 24 commits ahead and 47 behind. No merge, rebase, force-push or main update was performed. Do not merge main into this branch without a reviewed isolation plan.
- Latest Web CI for the exact Web branch SHA is run [#575](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48752329108), event `push`, head SHA `032af80942a77cb027b8d3e330e068c1bc5c1098`, conclusion SUCCESS. All 14 job steps passed: Godot 4.7 setup/import, JSON/research validation, gameplay foundation regression, WebAssembly export, export-file checks, Chromium localhost/WebGL2 smoke, temporary size/hash measurement and cleanup.
- Chromium evidence in the run log: canvas 1280×720, WebGL2 initialized; no external network requests and no browser runtime errors.
- Exact temporary package measurements from run #575: ZIP `10,289,061` bytes (10.289 MB decimal; 9.812 MiB); uncompressed export `39,890,050` bytes (38.042 MiB). The run log confirms temporary export and ZIP deleted and no Actions artifact uploaded. **SHA-256 was not printed in the retrieved log excerpt, so it is NOT VERIFIED for this run.** Do not reuse a hash from a previous run.
- The inspected `road_network.gd` still computes graph routes and endpoint snaps only. It does not perform physics/collision queries against buildings, terrain, cliffs or water; route segments from endpoints to snapped graph nodes can still be off-road. Existing regression tests cover directed edges, bounded endpoint snapping, same-node routing, closed-edge detours and unreachable routes, but not physical obstruction. Collision-aware GPS remains PLANNED / NOT VERIFIED.
- Project scope remains a prototype foundation: blockout regions, first sedan, placeholder actors, introductory mission and basic minimap. Full world geometry/interiors/streaming, final character rigs, full campaign, unified persistence, combat, traffic/pedestrian AI, weather, complete UI and local original audio/Arabic voice acting remain incomplete. The 4 GB genuine-content goal is not met.
- **Publishing-policy observation:** Git history on main contains commit `4169be439d8bb34f299b6bb900166a1b13327002` titled “Publish the tested Fresh Web Edition from main to GitHub Pages” (PR #137). This conflicts with the current no-publication instruction. This audit did not modify Pages settings, deployments, main, or any workflow. Further publication must remain disabled/avoided by future changes; repository-level remediation would require a separately authorized settings/workflow decision.
- No game source, scene, data or asset file was changed in this run. Only this status ledger is updated.

---

# Current repository audit — 2026-12-07 (authoritative correction)

- Current default branch `main`: `e302ff023955d6019fbdb7df68ecbeb56eee7c9b` (read directly from GitHub).
- Web development branch: `web/standalone-from-empty-2026-11-22`; latest audited commit: `05d68a8106039f15e4ba7258104b04f0acbb1eab`.
- Historical PR #35 is **CLOSED and MERGED**, not Draft/open. GitHub reports merge commit `4b9c657d21870d0e2e947c041db8c2abd3ad7bdf`, base SHA `c9fc82936a43b80af0e3c25eef41c9fee59e47b7`, and merged state. This cannot truthfully be reported as open or Draft. No PR state change was made in this audit.
- The latest verified run for the audited branch commit is Web CI run [#514](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/47631648952), exact tested SHA `05d68a8106039f15e4ba7258104b04f0acbb1eab`, conclusion SUCCESS. Its single job completed all 12 steps successfully: Godot 4.7 setup/import, JSON and research helper checks, gameplay foundation regression, Web export, HTML/JS/WASM/PCK checks, Chromium localhost/WebGL 2/input smoke, and temporary size/hash measurement.
- Chromium evidence: 1280×720 WebGL 2 canvas; WASD, right-mouse drag and M delivered; no browser runtime errors and no external requests.
- Exact run #514 measurements: uncompressed export 39,889,538 bytes (38.042 MiB; 7 files); ZIP 10,288,579 bytes (10.289 MB decimal / 9.812 MiB); SHA-256 `b19b2b20e2b229eb9675cca009fd4f7edadf4492a311a20a97b1509b9a79ea13`. CI log confirms temporary export and ZIP deleted and no Actions artifact uploaded.
- No new gameplay source change was made in this audit. Existing GPS coverage remains a prototype: nearest-node snap bounded to 24 horizontal meters; connectors are still straight, with no collision-aware projection around buildings, water or cliffs. Do not claim collision-safe GPS.
- No Firefox/Safari validation, complete-world acceptance, finished assets, full campaign, complete persistence, combat/AI/weather/audio, or 4 GB genuine-content milestone is established by this run.

---

# GTA GHIBLI Web Edition — Verified Status Ledger

Updated: 2026-11-22 — minimap milestone under CI verification from `28d3c9acb133f8a2bd9255dd0f500433e2bd05c3`  
New project root: `web-edition/`  
Development branch: `web/standalone-from-empty-2026-11-22`  
Base: `main` at `c9fc82936a43b80af0e3c25eef41c9fee59e47b7`

## Platform and isolation

- **Current platform:** Web only.
- **Engine target:** Godot 4.7.
- **Web renderer:** Compatibility / WebGL 2.
- **Export:** single-threaded WebAssembly.
- **Clean start:** the new project is authored inside a fresh `web-edition/` directory. It has no references to old project scripts, scenes, assets, add-ons or imported files.
- **Android/APK/phone testing:** excluded from current delivery and acceptance. No physical phone is requested or required.
- **Publishing:** no public hosting or download artifact is authorized. CI exports are temporary and local to the runner.

## Current first playable foundation

| System | Current status | Evidence / limit |
|---|---|---|
| Godot project + main scene | **TESTED** | Godot 4.7 import and scene startup passed in Web CI #18 |
| Four named regions | **TESTED — blockout only** | Coordinate assertions passed for all four; one connecting road corridor, not a finished open world |
| Marsa Al-Noor | Provisional landmark | Lighthouse blockout in Harbor City; final map/story placement not approved |
| Leo Bennett | Placeholder player | Capsule-based temporary visual; no final rig or animation |
| Claire / Mia / Nora | Placeholder interactive characters | Names and confirmed family relationships preserved; not final character models |
| Walking / sprinting / jumping | **TESTED** | WASD movement assertion passed; Shift/Space bindings exist but their animations/visual transitions are not final |
| Camera orbit / zoom | IMPLEMENTED; input delivery smoke-tested | Chromium delivered right-mouse drag; exact camera transform/zoom behavior has not yet been asserted by an automated test |
| Character / vehicle interaction | **PARTIALLY TESTED** | Claire/Nora actor signals drive the mission; proximity vehicle-entry/exit handler passes. Actual browser E press end-to-end assertion remains to be added |
| Sedan | **TESTED — first pass** | Nearby entry, acceleration/movement and exit passed; advanced handling, suspension, damage, audio and extra vehicle classes absent |
| Mission 001 | **TESTED — introductory mission only** | Claire signal -> Nora signal -> $250 reward; duplicate payout rejected |
| Local save | **PARTIALLY TESTED** | A new MissionManager instance restored Mission 001 stage and $600 wallet; world/player/NPC/vehicle-wide persistence is not implemented |
| HUD | First implementation; visual review pending | Objective, region, wallet, prompt and dialogue elements exist; visual layout has not had a human screenshot review |
| Map / minimap | **PARTIALLY IMPLEMENTED — new minimap awaiting CI** | New top-right minimap draws the four region bands, east-west starter road, Marsa Al-Noor lighthouse and a live player marker/heading. Coordinate conversion and player-position update have regression assertions. No GPS routing, destination selection, minimap rotation or route-following guidance yet |
| Browser audio | Not implemented | No placeholder/silent audio used; Arabic voice acting remains unverified/not included |
| CI Web export / Chromium | **PASS** | Web CI #18 on `e50cdc`; WebGL 2 canvas, keyboard/mouse event delivery, no runtime errors or external requests |

## Not yet implemented / not claimed

- Full detailed world, final district geometry, complete road/interior/bridge/tunnel network, terrain streaming and GPS route navigation.
- Finished human character models, rig, facial expressions and complete animations.
- Complete campaign and all mission stages, failure states, cinematic scenes and full restart recovery.
- Motorcycle, truck, bus, boat, airplane, helicopter, cart and trailer systems.
- Weapons, combat, aiming, firing, hit detection and contextual weapon HUD.
- Pedestrian/traffic route AI, obstacle avoidance, police and pursuit systems.
- Full time-of-day cycle, rain, clouds and regional weather.
- Complete title/menu/settings/pause/save-load system and final Arabic RTL typography.
- Original music, ambience banks, vehicle sound, SFX and expressive Arabic voice acting.
- Final visual parity with the requested painterly anime-inspired direction.
- 4 GB content milestone; no size target is claimed as reached.

## Latest verified Web foundation — 2026-11-22

**Source commit:** `e50cdcdd1cf7a99fa0d00768ca6b640500bcfea9`  
**Draft PR:** [#35](https://github.com/dzdfast-art/GTA-GHIBLI/pull/35)  
**Web CI #18:** [PASS](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45021272226)  
**Security Audit #776:** [PASS](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45021272233)

The CI log confirms:
- Godot 4.7 clean import and project startup.
- Region/cast/mission JSON validation.
- End-to-end foundation test: WASD movement; Claire/Nora world-signal interaction; Mission 001 reward paid once; nearby E interaction enters the starter sedan; the sedan moves; E exits; a fresh mission-manager instance restores Mission 001 and the $600 balance.
- Web export completed with non-empty HTML, JavaScript, WebAssembly and PCK.
- Chromium initialized a 1280×720 Godot canvas with WebGL 2.
- Browser delivered WASD, right-mouse drag and M-key events.
- No JavaScript/runtime errors and no external network requests.

### Exact temporary Web export measurement

| Measurement | Bytes | Decimal MB | MiB |
|---|---:|---:|---:|
| Uncompressed Web export folder | 39,865,354 | 39.865 | 38.019 |
| Compressed Web ZIP | 10,270,137 | 10.270 | 9.794 |

- Export files: **7**
- ZIP SHA-256: `0af14cc871ecf9315886287297072f4fc2e68733b786d5fd02ad15762b1ec3d1`
- The export and ZIP were created only on the ephemeral GitHub Actions runner, measured, and deleted. No artifact or public download link was uploaded.
- These bytes include the Godot Web runtime, loader and current small game pack. They are not 10 MB of unique authored game art. The long-term 4 GB genuine-content milestone is **NOT REACHED**.

### Remaining major requirements

The foundation is not the complete game. Still incomplete: detailed connected four-region world and Marsa Al-Noor story role; finished Leo/Claire/Mia/Nora models, rigs and animations; full campaign and restart coverage; real roads/interiors/bridges/streaming/GPS/minimap; motorcycles/trucks/boats/aircraft/helicopters; weapons and combat; pedestrian/traffic/police AI; day/night/weather; final menu/settings/Arabic RTL UI; original music/ambience/SFX; expressive Arabic voice performances; asset provenance/expanded inventory; cross-browser validation beyond Chromium; and meaningful original content growth toward 4 GB.

A green CI foundation run proves only the cases above. It does not prove full-game acceptance, final visual quality, cross-browser compatibility, or completion of the full specification.




---

## Authoritative update — forensic research package and current CI boundary

Updated: 2026-11-22. This block supersedes earlier statements in this file that described the live minimap as awaiting CI.

### Current repository state
- Web development branch: `web/standalone-from-empty-2026-11-22`.
- Current PR #35 head at the time this ledger update was authored: latest research/documentation commits are being added sequentially to this branch; verify the PR head and Actions run before describing the documentation commit as CI-passed.
- PR #35 remains Draft/open and unmerged.
- Base `main` remains `c9fc82936a43b80af0e3c25eef41c9fee59e47b7`; do not merge automatically.
- No public deployment or retained export artifact has been created.

### Latest executable foundation checks verified before research-file additions
- Web CI #25: PASS — https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45022089816
- Web CI #26: PASS — https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45022091816
- Security Audit #776: PASS — https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45022091822
- Tested commit: `9dd7fd2cc8da2a8beee7affe6895c80f223a8016`.
- Covered: Godot 4.7 import, current JSON data validation, foundation gameplay test (player movement, sedan entry/drive/exit, Claire/Nora mission/reward idempotency and mission-manager wallet/stage restoration), WebAssembly export file check, Chromium localhost WebGL2 startup, input-event delivery, no browser runtime errors and no external requests.
- These runs predate the handbook/registry/helper additions; they do not certify those added files until a later CI run validates the newer branch head.
- No full visual/manual UI audit, Firefox/Safari test or complete-game acceptance is claimed.

### Research deliverables added to the Web branch
- `docs/GTASA_RESEARCH_HANDBOOK.md`: sourced partial history, version-scope notes, technical testimony, production-role sample, research trail, engineering design, proposed physics, event ordering, starter character records, Windows CMD usage and exact coverage audit.
- `docs/research/gtasa_registry.json`: machine-readable source register and CORE/GFX/EXTRA/PHY/CHAR registries.
- `web-edition/tools/research_helper.py`: local-only Python 3.10+ helper to import local JSON/text notes, search the registry, export JSON/CSV and validate IDs/counts/references. It does not browse the web or guarantee exhaustive research. Plain .txt/.md import only; PDF/DOCX extraction is not included.

### Exact literal registry audit in the added package
| Registry | Required | Actual | Missing |
|---|---:|---:|---:|
| CORE parent details | 50 | 50 | 0 |
| CORE substantive elements | 2,250 | 50 (one per parent) | 2,200 |
| GFX parent details | 50 | 50 | 0 |
| GFX substantive elements | 2,250 | 50 (one per parent) | 2,200 |
| EXTRA-D | 100 | 20 | 80 |
| EXTRA-E | 100 | 20 | 80 |
| Physics records | no fixed cap | 19 proposed systems | Historical implementation details and full test matrix still missing |
| Character records | evidence-complete census requested | 4 named manual-listed individuals | Voice-only, mentioned-only, mission-role, ambient archetype, cut/disputed and exhaustive story census missing |
| Verified overflow | as required | 0 | None admitted without additional sourced evidence |

- Actual numbered total for the four fixed registries: **140 / 4,700**.
- Missing numbered IDs: each `CORE-01` through `CORE-50` lacks `.02`–`.45` (2,200); each `GFX-01` through `GFX-50` lacks `.02`–`.45` (2,200); `EXTRA-D-021`–`EXTRA-D-100` (80); `EXTRA-E-021`–`EXTRA-E-100` (80).
- Automated ID/count checking does not prove semantic uniqueness or historical truth. Editorial and build-scope review remain required.
- Character subset is sourced to the official PS2 manual; it is not the complete character census.

### Historical research boundaries
- Primary/official artifacts used: Rockstar/Take-Two 2004 PS2 announcement, Rockstar-hosted PS2 manual, official December 2004 PC/Xbox announcement.
- Attributable developer material used: GameSpot 2006 Q&A (PC-framed context; developers discuss world streaming/object limits/map extent) and GTABase 2024 interview with former technical director Obbe Vermeij (RenderWare recollection).
- Secondary material used: GamesRadar 2024 report about the discarded early separate-city-map proposal; GTA-SanAndreas.com credits transcription; GTADb multi-platform catalogue as context only, not PS2-only count evidence.
- PS2 manual text was inspected; screenshot extraction failed because the PDF exceeded the screenshot service's size limit. MobyGames credits page returned 403. Rockstar current page body was not extractable; its search-result synopsis was used as such.
- No PS2 disc image, executable, hardware/emulator capture, proprietary source code, original asset package or private studio tools were accessed.

### Measurement and package size
- Existing previous foundation measurement (from the earlier baseline run, not the newly expanded documentation head): uncompressed Web export 39,865,354 bytes; ZIP 10,270,137 bytes; seven files; ZIP SHA-256 `0af14cc871ecf9315886287297072f4fc2e68733b786d5fd02ad15762b1ec3d1`.
- This earlier measurement is not a current-head build-size result and is not proof of 4 GB content. The export contained runtime/loader/current game pack and very little authored content. The latest documentation additions have no new export-size measurement yet.

### Immediate runtime gaps
GPS road routing/destination selection, complete roads/interiors/sector streaming, finished player and character rigs/animations, expanded campaign with fail/retry, full-state persistence, safe vehicle exit reservations, traffic/pedestrian/police AI, other vehicle classes, weapons/combat, activities/collectibles/economy/property systems, day/night/weather, original audio/radio/Arabic voice performance, final menus/settings/RTL audit, full asset provenance, browser performance budgets, Firefox/Safari validation and complete research registries remain incomplete or unverified.

This is an intentional partial delivery record. Do not represent the 140 fixed-registry entries or current playable foundation as the completed encyclopaedia or final open-world game.



---

## CI result and fresh Web package measurement — 2026-11-22

Tested branch head: `e743cc23b6ced0dff1e87a7903e6be294f80f530`  
PR #35: https://github.com/dzdfast-art/GTA-GHIBLI/pull/35

- Web CI run **#45025430985: PASS** — https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45025430985
- Security Audit run **#45025431054: PASS** — https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45025431054
- The research validation CI step passed: JSON parsing, Python bytecode compilation, and all 3 local research-helper CLI tests.
- Godot 4.7 import passed.
- The existing gameplay foundation regression test passed.
- WebAssembly export and HTML/JS/WASM/PCK validation passed.
- Chromium started a 1280×720 Godot canvas with WebGL 2; WASD, right-mouse drag and map input were delivered; no browser runtime errors and no external network requests were reported.
- Temporary export and ZIP were deleted after measurement; no GitHub artifact was uploaded.

### Exact package measurement from run #45025430985

| Measurement | Bytes | Decimal MB | MiB |
|---|---:|---:|---:|
| Uncompressed Web export | 39,868,954 | 39.869 | 38.022 |
| Compressed Web ZIP | 10,273,661 | 10.274 | 9.798 |

- Export files: 7.
- ZIP SHA-256: `9bffd8bf660f18bee7bdb67a59631a1fcb59a175273376f132de3bb10b9f0885`.
- The ZIP contains the existing Godot Web runtime and small foundation game pack, not 10.274 MB of unique authored gameplay assets.
- This measurement is for tested head `e743cc...`; it is not a 4 GB milestone. No current 4 GB claim is made.

### Helper use documentation
- `docs/research/RESEARCH_HELPER_README.md` now contains Windows CMD setup, an end-to-end workflow, commands, limits and expected incomplete validator exit code.
- `docs/research/sample_source_note.md` is a sample note explicitly marked `USER_NOTE_NOT_VERIFIED`; it must not be cited as historical evidence.
- These two added documentation/sample files were committed after the tested head. They do not alter the Godot project or CI scripts. The tested head still includes the helper code, its automated tests and the CI validation step.

### Final current boundary
This release is a playable Web foundation with a researched implementation reference package—not the finished San Andreas-scale open world and not a completed 4,700-entry historical encyclopedia. The four required research registries remain at 140 / 4,700 actual numbered entries, the physics registry has 19 proposed systems and the character subset has four named PS2-manual entries. The exact gaps above remain open.


---

## Daily development update — 2026-11-23: first road graph and mission GPS

### Repository state audited before this change
- main: 0e166bbd3041adbed838e8436a0eecb73da9746b.
- Web development branch before this change: fd9c6cbdf85fd804bfcbeed27b7e26fe5c486d6c.
- PR #35 was already closed and merged at 4b9c657d21870d0e2e947c041db8c2abd3ad7bdf by the previous session. This update does not attempt to rewrite or reverse main.
- PR #36 was also merged into main; it changed Web CI to retain a downloadable Actions artifact. That behavior is not copied into this development branch because the current delivery rule requires temporary export, measurement and deletion.
- PR #35 cannot be kept Draft/open after its recorded merge. No new PR is created by this update.

### Work added on the Web development branch
- Added web-edition/data/world/road_graph.json: 16 nodes and 16 edges across the four blockout regions, including the east-west arterial, four location-access spurs and a coastal bypass.
- Added web-edition/scripts/world/road_network.gd: graph validation, nearest-node endpoint selection, Dijkstra shortest path, closed-edge exclusion, unreachable-route reporting and route geometry output.
- Updated the world builder to create road surfaces from the graph instead of one hard-coded road strip.
- Updated the HUD/minimap to draw the active route and destination marker.
- The introductory mission now guides the player to Claire at stage 0 and Nora at stage 1; the route clears after the introductory mission is complete.
- Added regression cases for graph counts, road geometry, Nora routing, bypassing a closed road edge, unreachable lighthouse access and minimap route state.
- Added CI JSON validation for the road graph. No external runtime assets, remote services or public hosting are introduced.

### Status before CI result
| System | Status | Boundary |
|---|---|---|
| Road graph data | IMPLEMENTED | 16 nodes / 16 edges; prototype coverage only |
| Road surface generation | IMPLEMENTED | Visual blockout strips over the existing collidable regional ground |
| Shortest-path routing | IMPLEMENTED — awaiting CI | Dijkstra by horizontal segment length; closed edge IDs can be excluded |
| Mission-aware GPS overlay | IMPLEMENTED — awaiting CI | Introductory Claire/Nora objectives only |
| Full GPS destination selection | PLANNED | No user-selected destinations, turn-by-turn prompts or road snapping to the full world |
| Pedestrian/path navigation | PLANNED | Current graph is for roads only; endpoint connectors are straight and not obstacle-aware |
| Full road network / traffic lanes | PLANNED | Not a finished street system; traffic simulation is not implemented |
| Four-region world | PARTIALLY IMPLEMENTED | Region and building geometry remain blockout placeholders |

### Validation boundary
- Godot is not installed in the working container; no local Godot parse/import or Web export is claimed.
- The GitHub Web CI triggered by this branch update must be used to establish Godot 4.7 import, gameplay regression, Web export and Chromium/WebGL 2 results.
- Existing successful run #45025650263 tested the earlier branch head fd9c6cb, not this road-network change.
- No current export size or SHA-256 is claimed for this change until the new CI run reports them.
- No Actions artifact is requested or uploaded by the Web development workflow.


---

## Authoritative daily result — 2026-11-23: road graph milestone verified

This section supersedes the immediately preceding "Status before CI result" block.

### Repository state after this work
- main remains at 0e166bbd3041adbed838e8436a0eecb73da9746b; this run did not modify main.
- Web development branch: web/standalone-from-empty-2026-11-22; gameplay implementation commit: 63e158d7b3178bc102cb478dc9b62185348f2675; documentation-only evidence update: 40e130b902b43e7f479812e3719379e98cfac9ea. The branch link below resolves the live head.
- New development commit: https://github.com/dzdfast-art/GTA-GHIBLI/commit/63e158d7b3178bc102cb478dc9b62185348f2675.
- PR #35 is already closed and merged at 4b9c657d21870d0e2e947c041db8c2abd3ad7bdf from the previous session; it cannot truthfully be described as Draft/open. This update did not rewrite or reverse main and did not create or merge another PR.
- PR #36 is merged on main and its Web CI upload step left an existing Actions artifact: artifact ID 14757749108, 10,274,141 bytes, created by run #45033114459, scheduled to expire 2026-12-06. This branch does not copy that upload behavior. The current GitHub connector exposes artifact listing/download but not artifact deletion, so this update did not claim to remove that pre-existing artifact.
- The branch is diverged from current main: one commit ahead and two commits behind. No merge/rebase was performed.
- No PR #31 or legacy B1–B16 project files were used as a source or modified.

### CI and executable validation
- Web CI run #45159757563 (workflow run number 42): PASS on this exact commit.
- Godot 4.7 project import: PASS.
- JSON validation, including road_graph.json: PASS.
- Research registry/helper validation: PASS.
- Gameplay regression: PASS, including all pre-existing foundation checks and the new 16-node/16-edge road graph checks.
- WebAssembly export and HTML/JS/WASM/PCK presence checks: PASS.
- Chromium 140.0.7339.16 at 1280×720 with WebGL 2: PASS.
- Browser delivered WASD, right-mouse drag and M key events; no browser runtime errors and no external network requests were reported.
- Temporary export and ZIP were measured and deleted on the runner. The run produced no Actions artifact.
- No separate security-audit run was triggered for this branch commit. The latest main security audit #45033114458 passed on main commit 0e166bb, but that is not a security audit of this new branch head.

### Exact package and source measurements
| Measurement | Before this milestone | After this milestone |
|---|---:|---:|
| Tracked web-edition source files | 18 files / 60,025 bytes | 20 files / 81,801 bytes |
| Tracked source growth | — | +2 files / +21,776 bytes |
| Uncompressed Web export | 39,868,954 bytes | 39,887,794 bytes |
| Compressed Web ZIP | 10,273,661 bytes | 10,286,847 bytes |

- Current uncompressed export: 39.888 MB decimal / 38.040 MiB.
- Current compressed ZIP: 10.287 MB decimal / 9.810 MiB.
- Export files: 7.
- ZIP SHA-256: 934015e0ae6213d0d1d009b7d20c8c04a789ac5651e73b8b614af6f31644cb4b.
- The 21,776-byte source increase is code/JSON/documentation, not a new binary art/audio asset pack. The 4 GB unique-content goal remains NOT REACHED.

### Final status classification for this milestone
| System | Status | Exact boundary |
|---|---|---|
| Road graph data | TESTED | 16 stable nodes / 16 edges across the four blockout regions |
| Generated road strips | TESTED | Visible arterial, access roads and coastal bypass over the existing collidable ground |
| Dijkstra shortest path | TESTED | Segment-length weighting; excludes supplied closed edge IDs |
| Detour selection | TESTED | Coastal bypass selected when the tested arterial edge is closed |
| Unreachable reporting | TESTED | Nora's route is reported unreachable when its only lighthouse access edge is closed |
| Mission-aware minimap route | TESTED | Claire for stage 0, Nora for stage 1; route polyline and destination marker delivered to HUD |
| Full GPS | PARTIALLY IMPLEMENTED | No player-selected destinations, turn-by-turn guidance, obstacle-aware endpoint connectors or complete road coverage |
| Full world / interiors / streaming | PLANNED or PARTIALLY IMPLEMENTED | Region geometry remains blockout; this road graph is not a finished world |
| Traffic, pedestrian and police navigation | PLANNED | No traffic lane simulation or NPC pathfinding is added in this milestone |
| 4 GB real content | NOT REACHED | No filler or duplicate assets were added |

### Links
- Web CI #45159757563: https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45159757563
- Tested commit: https://github.com/dzdfast-art/GTA-GHIBLI/commit/63e158d7b3178bc102cb478dc9b62185348f2675
- Web development branch: https://github.com/dzdfast-art/GTA-GHIBLI/tree/web/standalone-from-empty-2026-11-22

- Documentation-only follow-up commit 40e130b902b43e7f479812e3719379e98cfac9ea recorded the test evidence; it did not change gameplay code. Web CI #45160613726 was triggered for that docs commit and was still running at the time of the original status entry. The gameplay commit 63e158d7b3178bc102cb478dc9b62185348f2675 passed the full Web gate in run #45159757563. This ledger correction is documentation-only and does not alter the tested game code.


---

## Daily development report — 2026-12-04

### Repository state checked before this update
- Repository: dzdfast-art/GTA-GHIBLI.
- main: e302ff023955d6019fbdb7df68ecbeb56eee7c9b; this work did not update main.
- Web branch: web/standalone-from-empty-2026-11-22; starting head for this run: eeb7bb4073b40ee677b8195074e3743399757552.
- Branch comparison against main: 6 commits ahead / 35 behind, merge base fd9c6cbdf85fd804bfcbeed27b7e26fe5c486d6c. No merge or rebase was performed.
- PR #35 is closed and merged, merge commit 4b9c657d21870d0e2e947c041db8c2abd3ad7bdf (2026-11-22). It is not Draft/open and cannot be represented as such. This run did not alter the PR or main.
- The branch still exists independently and remains the target for this work. No PR #31 or legacy B1–B16 files were used.

### Changes in this run
- Added regression coverage to web-edition/tests/web_foundation_test.gd for a directed three-node graph: route succeeds in the permitted direction of a one-way edge; reverse traversal is unreachable; duplicate edge ID is rejected and failed loading clears the prior graph.
- Confirmed web-edition/README.md already accurately states that CI deletes the temporary export and does not retain a public downloadable artifact.
- Added the road-graph validation contract to the master specification.
- No game assets were added, so no asset/licence registry entry was required.

### Validation state
- Test commits: 2f5e38cee4640856924c15e7f15e38e2255d2f4d and eeb7bb4073b40ee677b8195074e3743399757552.
- The two test-only commits 2f5e38cee4640856924c15e7f15e38e2255d2f4d and eeb7bb4073b40ee677b8195074e3743399757552 had no individual run/status. After the documentation updates, Web CI run #47310312857 (run 508) was queued for current branch head 4681398396dd02c81d5cebdf37c1f573ed17fb25 and is still pending at report time. Godot 4.7 import, GDScript parse, regression execution, Web export, Chromium/WebGL 2 and package measurement remain NOT VERIFIED until that run completes.
- Last road-graph gameplay validation remains commit 63e158d7b3178bc102cb478dc9b62185348f2675, Web CI #45159757563: PASS. That run predates the new one-way regression cases and must not be used to claim they passed.
- Web CI #45025655652 passed the earlier foundation/research-helper head fd9c6cbdf85fd804bfcbeed27b7e26fe5c486d6c; it does not test the later road graph or this run's tests.
- Current main has a separate legacy GTA GHIBLI Web preview failure, run #46241740413 on e302ff..., at the Chromium smoke-test step. Its workflow is not the standalone web-edition acceptance workflow and must not be substituted for it. The same main commit's Godot validation #46241740429 and security audit #46241740367 passed.
- No fresh Web export size or SHA-256 is claimed for this run. The last measured road-graph export remains the earlier exact record: uncompressed 39,887,794 bytes; ZIP 10,286,847 bytes; SHA-256 934015e0ae6213d0d1d009b7d20c8c04a789ac5651e73b8b614af6f31644cb4b, on the tested gameplay commit above.
- The 4 GB real unique-content goal remains NOT REACHED. No public artifact or deployment was created by this run.

### Current system classifications
| System | Status | Boundary |
|---|---|---|
| Four-region geography | PARTIALLY IMPLEMENTED | Four connected blockout regions, not a detailed open world |
| Road graph and Dijkstra routing | TESTED | 16 nodes / 16 edges; prototype roads and nearest-node straight connectors |
| One-way edge regression | NOT VERIFIED | Test added; no CI result for the new test commit |
| Duplicate-edge rejection regression | NOT VERIFIED | Test added; no CI result for the new test commit |
| Mission-aware minimap route | TESTED | Introductory Claire/Nora route only |
| Full GPS / destination selection | PLANNED | No user-selected destination or turn-by-turn guidance |
| Complete roads, interiors and streaming | PLANNED | Not implemented |
| Full campaign / world persistence | PARTIALLY IMPLEMENTED | Mission 001 stage and wallet only |
| Final characters, rigs and animation | PLANNED | Placeholder geometry |
| Other vehicle classes / combat / AI / weather / audio | PLANNED | Not implemented |
| Web packaging | PARTIALLY IMPLEMENTED | Earlier ephemeral export measured; no current-head measurement |
| 4 GB unique usable content | NOT REACHED | No filler or duplicate content added |

### Next technical step
Obtain a Web CI run for the current branch head and inspect its complete job log. If the directed-edge or malformed-graph test fails, fix the root cause before adding more navigation features. Then add collision-aware endpoint connectors and reachable destination snapping as a separate tested increment.


---

## Daily development report — 2026-12-05

### Repository audit
- Repository: dzdfast-art/GTA-GHIBLI.
- main: `e302ff023955d6019fbdb7df68ecbeb56eee7c9b`.
- Web branch: `web/standalone-from-empty-2026-11-22`; starting head `4681398396dd02c81d5cebdf37c1f573ed17fb25`, updated by this run to `ae0ba04d1d0a7e76dcbfe6deec50746fca27a147`.
- Comparison against main after the code changes: 11 commits ahead / 35 behind; merge base `fd9c6cbdf85fd804bfcbeed27b7e26fe5c486d6c`. No merge or rebase was performed.
- PR #35 is **closed and merged**, merge commit `4b9c657d21870d0e2e947c041db8c2abd3ad7bdf` (2026-11-22), according to the existing repository ledger. It is not Draft/open. This run did not modify main, alter the PR, or create another PR.
- The named Web branch exists. No PR #31 or B1–B16 legacy project content was used.

### Changes committed on the Web branch
- `60b2b67d353ba3df8058802d633441e571c5ed8b`: road graph now rejects a start or destination whose nearest road node is more than 24 horizontal meters away. The result is `unreachable`, preventing a misleading GPS route with an arbitrarily long straight off-road connector.
- `ae0ba04d1d0a7e76dcbfe6deec50746fca27a147`: regression tests cover both an off-network start and an off-network destination. Existing directed-edge and duplicate-edge tests remain in the same foundation test.
- Updated this master specification with the 24 m snap policy and its limitations.
- No new art/audio assets were added; no asset provenance entry was needed.

### Validation and evidence
- Latest successful standalone Web CI before these two code commits: [run #47310312857](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/47310312857), run 508, tested exact previous head `4681398396dd02c81d5cebdf37c1f573ed17fb25`. All 12 steps passed: Godot 4.7 setup/import, JSON/research validation, foundation regression, Web export and HTML/JS/WASM/PCK checks, Chromium localhost WebGL 2 smoke test, temporary size/hash calculation and deletion.
- This run's GitHub Actions job had no artifact: artifact list was empty. Its CI workflow exports only to the ephemeral runner and removes the export/ZIP after measuring.
- The new code commits `60b2b67` and `ae0ba04` have **no Actions run or commit status returned by GitHub at report time**. Therefore the new 24 m endpoint behavior and its regression cases are **NOT VERIFIED by Godot/CI yet**. Do not use run #47310312857 as proof of these later changes.
- No current-head Web export size, ZIP size or SHA-256 is claimed. The prior package measurement belongs to an older tested head and is not copied forward.
- No Firefox or Safari test is claimed. No full visual/manual review is claimed.

### System classifications
| System | Status | Boundary |
|---|---|---|
| Four named regions | PARTIALLY IMPLEMENTED | Four blockout regions; not a detailed streamed open world |
| Road graph / Dijkstra | TESTED on earlier head | 16 nodes / 16 edges; one-way, closure and route cases were previously covered |
| Bounded endpoint snapping | IMPLEMENTED; NOT VERIFIED | 24 m maximum; new tests await CI |
| Obstacle-aware road/path connectors | PLANNED | Current route geometry still uses straight connectors within the snap limit |
| Mission GPS / minimap | PARTIALLY IMPLEMENTED | Claire/Nora introductory route only; no destination selection or turn-by-turn guidance |
| Mission/save system | PARTIALLY IMPLEMENTED | Mission 001 stage and wallet only |
| Full characters, campaign, vehicles, combat, AI, weather, audio and Arabic RTL UI | PLANNED / NOT VERIFIED | Major production scope remains open |
| 4 GB unique usable Web content | NOT REACHED | No padding or duplicate assets; current content remains far below target |

### Next technical step
- Obtain a Web CI run for `ae0ba04` (or a later head containing it), inspect the full log, and verify the new off-road endpoint tests plus WebGL 2 runtime.
- If that passes, replace straight endpoint connectors with bounded road-edge projection and obstacle-aware walkable connectors, with collision regressions before expanding the road network.


---

## Daily verification report — 2026-12-06

### Repository state
- Audited repository: `dzdfast-art/GTA-GHIBLI`.
- `main`: `e302ff023955d6019fbdb7df68ecbeb56eee7c9b`.
- Web branch: `web/standalone-from-empty-2026-11-22`.
- Tested branch head: `9978860a8acc7fec071810073c8ccc6625c04a27`.
- Comparison: 13 commits ahead / 35 behind main; merge base `fd9c6cbdf85fd804bfcbeed27b7e26fe5c486d6c`. No merge/rebase was performed.
- PR #35 is confirmed **closed and merged** on 2026-11-22 (merge commit `4b9c657d21870d0e2e947c041db8c2abd3ad7bdf`). It is not Draft/open. This run did not reopen, edit or merge any PR and did not change main.

### Validation completed
- [Web CI run #512](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/47503483452) completed successfully on the exact tested SHA `9978860a8acc7fec071810073c8ccc6625c04a27`.
- All 12 workflow steps passed: checkout, Godot 4.7 and Web export templates, JSON validation, research/helper validation, project import, gameplay foundation regression, WebAssembly export, HTML/JS/WASM/PCK checks, pinned Chromium installation, localhost WebGL 2 smoke, temporary package measurement and cleanup.
- The 24 m endpoint snap limit and regression cases for both off-network start and destination are now **TESTED** by this run. This is bounded nearest-node snapping only; it is not obstacle-aware routing.
- Chromium confirmed a 1280×720 canvas and WebGL 2, delivered WASD/right-mouse-drag/map-key input, and reported no external requests or browser runtime errors. The workflow explicitly notes that this is not full-game or cross-browser acceptance.
- [Run jobs](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/47503483452) show the single Web validation job succeeded. The run has no Actions artifacts.

### Temporary Web package measurements
- Uncompressed export: 39,889,538 bytes = 38.042 MiB, 7 files.
- Compressed ZIP: 10,288,580 bytes = 10.289 MB decimal = 9.812 MiB.
- ZIP SHA-256: `79f83af6ca4158eb5cd63ee82272af78becba38c53ee35d042d8833c3622a28c`.
- Export and ZIP were deleted after measurement on the ephemeral runner. No artifact or public download was created.
- This remains far below the 4 GB unique usable content target; no padding or duplicate assets are counted.

### System classifications
| System | Status | Boundary |
|---|---|---|
| Godot 4.7 standalone Web import/export | TESTED | Exact head above |
| Road graph topology and Dijkstra regression | TESTED | Prototype graph only |
| 24 m endpoint snap rejection | TESTED | Off-network start and destination covered |
| Collision-aware endpoint connectors | PLANNED | Straight connectors remain possible within 24 m |
| Four regions / detailed world / streaming | PARTIALLY IMPLEMENTED | Connected blockout, not production environment |
| Intro mission and save | PARTIALLY IMPLEMENTED | Mission 001 stage and wallet only |
| Full campaign, characters, vehicles, combat, NPC/traffic/police, weather, audio, Arabic RTL | PLANNED / NOT VERIFIED | Major requirements remain incomplete |
| 4 GB unique usable Web content | NOT REACHED | Current export is about 38 MiB |

### Next technical step
Implement collision-validated road-edge projection / walkable endpoint connectors, preserving the 24 m rejection boundary. Add deterministic regressions for blocked buildings/cliffs/water and reachable alternatives before expanding road coverage. Then rerun the full Web CI and inspect its logs.


## 2026-12-08 — same-road-node GPS shortcut regression

- **Change:** when the start and destination snap to the same road-graph node, the route now retains that shared road node as an intermediate waypoint instead of returning a direct endpoint-to-endpoint segment.
- **Regression coverage:** the foundation test places both endpoints on opposite sides of the same node and asserts that the generated route contains the node and measures the two legs.
- **Validation status:** code and regression test committed; GitHub Actions validation is pending. This is not yet classified as TESTED until the run for the new branch head passes.
- **Known limitation:** this graph-level correction does not perform physics collision/raycast checks against buildings, water or terrain. Full collision-aware endpoint connectors and GPS route validation remain PLANNED / NOT VERIFIED.

---

## Scheduled audit — 2026-12-10 10:35 Africa/Algiers

- Repository state at audit start: `main` was `20406acaf606532902e1cf0db0d942aa93fd4372`; gameplay branch was `c1e936ef11757baa5e389e5b6da284d76391e9c1`. This audit then made one documentation-only commit on the Web branch: `6b843693c803e40909afedbbbf3b400916162b8e`, changing only this status ledger. No gameplay source, `main`, merge, or PR state was changed.
- Historical PR #35 is closed and merged; GitHub reports merge commit `4b9c657d21870d0e2e947c041db8c2abd3ad7bdf`. It is not Draft/open. No attempt was made to reopen, retarget or alter it.
- Exact branch validation: [Web CI run #536](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48028608031), head SHA `c1e936ef11757baa5e389e5b6da284d76391e9c1`, completed SUCCESS on 2026-12-08 09:23 UTC. All 12 substantive steps passed: checkout, Godot 4.7/templates, JSON validation, research helper validation, import, gameplay foundation regression, WebAssembly export, export-file verification, Chromium installation, localhost Chromium/WebGL2 runtime smoke, and temporary size/hash measurement/deletion.
- GPS status at this tested SHA: Dijkstra road-graph routing, directed-edge handling, bounded endpoint snap, blocked-edge detours, unreachable handling, and the same-node waypoint regression are covered by `web-edition/tests/web_foundation_test.gd`. The same-node case explicitly retains the shared road node to prevent a direct chord between endpoints. This is graph-level correctness only; endpoint connectors and road edges are not collision-validated against world geometry. **Collision-aware GPS remains PLANNED / NOT VERIFIED**, not implemented.
- The current source is a small 16-node / 16-edge prototype graph with generated blockout road geometry. Four region labels and a few primitive buildings/props remain blockout content. Full road coverage, bridge/terrain transitions, interiors, world streaming, NPC/traffic behavior and complete campaign remain incomplete.
- This scheduled audit did not run Godot locally or alter gameplay code. The verified run above is the exact available CI evidence; it must not be attributed to a newer SHA. No current export size/hash is asserted here beyond the run's own log because the complete measurement lines were not independently re-read in this audit. Export output is ephemeral by workflow design; no public artifact is expected.
- No Firefox/Safari test, manual visual review, physical-device test, full save/restart coverage, original bundled audio/Arabic human voice performance, or 4 GB genuine-content milestone is established.
- Repository-wide note: `main` has a separate recent workflow run [#48515221366](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48515221366) for the neutral Pages fallback. This is not the Web game CI and does not validate or deploy this standalone game. No Pages/Vercel action was initiated by this audit.

### Next engineering gate

Implement collision-aware road projection/endpoint connectors and segment validation against actual drivable road surfaces and blocking collision geometry, with positive/negative regression fixtures. Keep graph topology routing separate from geometric validation; return a clear invalid/unreachable result when a start or destination cannot be safely connected. Then rerun the full Web CI and Chromium smoke on the resulting exact commit before changing this ledger to TESTED.


---

## Scheduled repository audit — 2026-12-11 10:14 Africa/Algiers

### Repository state (read directly from GitHub)
- Repository visibility: public; default branch: `main`.
- `main` head observed: `0515c1ec994cbfc1fc441eae0b92b97dd0aba836`.
- Web development branch: `web/standalone-from-empty-2026-11-22`, head observed: `9938a57387ddc7a104700e185ad00f853d0ded5f`.
- GitHub compare reports the Web branch is **23 commits ahead and 46 behind** `main`, with merge base `fd9c6cbdf85fd804bfcbeed27b7e26fe5c486d6c`. No merge, rebase, cherry-pick or update-branch operation was performed. The divergence is material; do not merge blindly.
- PR #35 is **closed and merged**, merge commit `4b9c657d21870d0e2e947c041db8c2abd3ad7bdf`; it is not Draft/open. This audit did not alter PR state.
- No source, workflow, settings, visibility or default-branch changes were made in this audit.

### Latest exact Web validation evidence
- Latest branch-head run found: [Web CI run #565](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/48516321111), checked out exact SHA `9938a57387ddc7a104700e185ad00f853d0ded5f`; completed SUCCESS on 2026-12-10. The run is attached to that exact commit, not to a later source revision.
- All substantive workflow steps passed: Godot 4.7/template setup, JSON validation, research helper validation, clean project import, gameplay foundation regression, WebAssembly export, HTML/JS/WASM/PCK checks, Chromium 140 localhost smoke, package measurement and cleanup.
- Chromium evidence: 1280×720 canvas, WebGL 2 initialized, WASD/right-mouse drag/M events delivered, zero browser runtime errors, zero external requests.
- Run #565 jobs: one job, completed SUCCESS. Actions artifacts: **none**.
- Temporary export measurement from the job log: 39,890,050 bytes uncompressed (38.042 MiB; 7 files). ZIP: 10,289,062 bytes (10.289 MB decimal / 9.812 MiB), SHA-256 `b6f6499df906bb52f70e2f9855c7f62e76fcbea0ab23d4cf5964dd5bdd8a15d8`. CI log confirms both temporary export and ZIP were deleted; no artifact was uploaded.
- This is a foundation smoke/regression run, not full-game acceptance and not proof of Firefox/Safari compatibility.

### GPS / world-navigation classification
- **TESTED (graph level):** Dijkstra routing, directed-edge handling, 24 m nearest-node rejection, closed-edge detours, unreachable outcomes, and the shared-node waypoint regression are present in the tested foundation test.
- **PLANNED / NOT VERIFIED:** collision-aware road-edge projection and walkable endpoint connectors. Current route points still use straight connectors from arbitrary nearby positions to snapped graph nodes. The graph contains only 16 nodes and 16 edges and does not establish obstacle-free traversal through the 3D world.
- World geometry remains blockout; buildings/interiors/bridges/terrain transitions/streaming, full campaign, complete persistent state, finished characters and vehicle classes, combat, pedestrian/traffic/police AI, weather, original bundled audio and expressive Arabic voice acting remain incomplete.
- Unique usable-content target of 4 GB: **NOT REACHED**. The current measured export is about 38 MiB; do not count runtime, cache, Git objects or filler as authored content.

### Next engineering gate
1. Inspect the actual world collision layers and road-surface geometry in the standalone project before designing the connector validator.
2. Separate graph topology from geometric endpoint validation. Reject endpoints whose connector crosses blocking collision geometry or is not on a drivable/walkable surface; do not silently fall back to a straight chord.
3. Add deterministic positive/negative fixtures for clear road access and blocked building/water/cliff access, plus alternate reachable projection.
4. Run the full Godot 4.7 + Web export + Chromium CI against the resulting exact branch SHA, inspect job logs, and only then promote collision-aware GPS from PLANNED / NOT VERIFIED.
5. Review the 23-ahead/46-behind branch divergence separately; do not merge or rebase the old PR branch automatically.


---

# Daily Web repository audit — 2026-12-17

## Authoritative repository state
- Read directly from GitHub at 2026-12-17 10:46 Africa/Algiers.
- `main`: `464f5dbb2a3cd0a7cc6e4f9bbdf4fe8073e6c21b`.
- Isolated Web branch `web/standalone-from-empty-2026-11-22`: `cb352fedcf09e03db81908eec5439b93dfba5a9a`.
- GitHub compare: **34 commits ahead / 110 behind**, diverged; merge base `fd9c6cbdf85fd804bfcbeed27b7e26fe5c486d6c`. No merge, rebase, reset, cherry-pick or force-push was performed. The branch is materially stale relative to main; do not integrate automatically because main contains unrelated legacy and publication history.
- PR #35 is **CLOSED and MERGED** at `4b9c657d21870d0e2e947c041db8c2abd3ad7bdf` (2026-11-22). No attempt was made to reopen or alter it. Continue work only on the named branch; a future delivery needs a new reviewed PR after the divergence/isolation decision is resolved.
- Repository visibility remains public. No repository settings, Pages settings, PR state or main ref were changed.

## Exact Web branch CI evidence
- Latest Web Edition workflow run for the named branch is [#49768604974](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/49768604974), exact tested SHA `cb352fedcf09e03db81908eec5439b93dfba5a9a`, completed **SUCCESS** on 2026-12-16.
- The previous gameplay validation run [#49513425779](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/49513425779) tested exact SHA `ab9977c10baf2f134a21af270118a1c5c0638a8c`; all 12 substantive steps passed, including Godot 4.7 import, JSON/research validation, foundation regression, Web export, HTML/JS/WASM/PCK checks, Chromium localhost/WebGL 2 smoke and temporary package cleanup. It had zero artifacts. This older run must not be attributed to the newer documentation-only commit as a fresh gameplay test.
- Run #49768604974 is the branch-head workflow result. It validates the workflow on the documentation commit; it does not add new gameplay feature coverage. No new numeric export size/hash is claimed for this run.
- The branch workflow inspected at this audit exports to the temporary runner, serves only localhost, calculates package size/hash and deletes export/ZIP; it does not upload an artifact or contain a deploy step.

## Navigation and game status
- `road_graph.json` still explicitly defines nearest-node straight endpoint connectors as a prototype policy, not obstacle-aware pedestrian navigation. It has 16 nodes and 16 edges. No physics-space connector validation is present in the inspected graph contract.
- Road surfaces have `StaticBody3D` / `BoxShape3D` geometry in the world builder and matching structural regression assertions. This does not prove vehicle traversal across all edges or obstacle-free GPS connectors.
- Four regions remain blockout-scale. Interiors, detailed terrain/bridges/streaming, finished character rigs/animations, full campaign, unified process-restart save model, expanded vehicle classes, combat, NPC/traffic/police AI, weather, complete Arabic RTL UI, original bundled audio and expressive human Arabic voice acting remain incomplete.
- 4 GB unique useful authored-content target: **NOT ACHIEVED**. No filler/duplicate data is acceptable. Current exact-head numeric source/export measurements were not available in the retrieved run evidence, so no new size/hash is asserted.

## Repository-wide policy observations (not changes made here)
- Current main history includes the Pages-related PR #155 merge. This conflicts with the user's no-publication boundary. This audit did not change main or Pages configuration.
- Recent repository-wide Actions artifacts include outputs from other branches/workflows, including a 260 MB Web/browser evidence artifact on `feat/gta-ghibli-free-engineering-agent` and Android artifacts on Android branches. They are **not** artifacts from the isolated Web branch's CI. No artifact was created or deleted in this audit. Future work on the named Web branch must retain the no-upload rule.
- The repository's newest push at audit time is on a separate `recovery/game-asset-source-actions-20261217` branch and runs a historical-source recovery workflow. It is not the standalone Web delivery and is not evidence for this game's Web state; no recovery artifact was accessed.

## Next engineering gate
1. Do not merge the 110-commit divergence or use PR #31/legacy project files as a base.
2. Before new navigation code, inspect world collision layers and road geometry in the isolated project, then design bounded road-edge projection and physics-validated endpoint connectors.
3. Add deterministic clear-road, building-blocked, water/terrain-blocked, alternate-detour and fully-unreachable tests.
4. Run Godot 4.7 import/regression/export and Chromium/WebGL 2 against the exact resulting SHA; inspect all job steps and confirm no artifact upload.
5. Keep this branch's master spec/status/asset provenance synchronized. No gameplay code or assets were changed in this audit because the branch divergence and lack of a safe local Godot execution environment make an unvalidated physics rewrite inappropriate.


---

# Daily Web repository audit — 2026-12-18

## Authoritative repository state
- Read directly from GitHub at 2026-12-18 10:47 Africa/Algiers.
- Repository visibility: public; default branch: `main`. No repository or deployment settings were changed.
- `main`: `464f5dbb2a3cd0a7cc6e4f9bbdf4fe8073e6c21b`.
- Isolated Web branch before this audit entry: `cbe2a30b0dfb1a4ec3e67355e85cd4aa1486fab7`.
- GitHub compare reports **35 commits ahead / 110 behind**, status `diverged`, merge base `fd9c6cbdf85fd804bfcbeed27b7e26fe5c486d6c`. No merge, rebase, reset, cherry-pick, force-push or update of `main` was performed.
- PR #35 is **CLOSED and MERGED**, merge commit `4b9c657d21870d0e2e947c041db8c2abd3ad7bdf`; it is not a Draft/open PR. No attempt was made to reopen it. No new PR was created because the branch is diverged and its merge-base relationship requires an explicit isolation review.
- PR #31 and the legacy branch were not used.

## Exact CI evidence
- Web CI run [#50024109998](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/50024109998), run number 781, tested exact SHA `cbe2a30b0dfb1a4ec3e67355e85cd4aa1486fab7`; completed **SUCCESS** on 2026-12-17.
- All substantive job steps passed: Godot 4.7 setup, JSON validation, research registry/helper validation, Godot project import, gameplay foundation regression, WebAssembly export, HTML/JS/WASM/PCK checks, pinned Chromium localhost smoke, and temporary export size/hash measurement followed by deletion.
- Chromium gate is the CI's configured 1280×720 WebGL 2 smoke test; it is not full visual acceptance or cross-browser acceptance.
- Actions artifacts for run #50024109998: **none**.
- This run tested the previous documentation commit. It is not a fresh CI result for any subsequent commit.

## Current engineering findings
- Inspected `web-edition/scripts/world/road_network.gd` at the current branch. The route planner still uses nearest-node snapping (24 m bound) and straight endpoint connectors. Its Dijkstra graph honors closed edges and one-way traversal, but endpoint connectors are not tested against physics geometry. A same-node route explicitly inserts the shared graph node, which avoids one known direct-chord shortcut but does not establish collision safety.
- World road geometry has structural collision representation in the existing builder; this is not proof of continuous drivable surfaces, obstacle-free connectors, bridges, or complete region coverage.
- The four districts remain blockout-scale. Functional interiors, detailed terrain/bridges/streaming, final character rigs/animations, complete campaign, unified process-restart persistence, expanded vehicle classes, combat, NPC/traffic/police AI, weather, complete Arabic RTL UI, original bundled audio and expressive human Arabic voice acting remain incomplete.
- The 4 GB unique usable authored-content target remains **NOT ACHIEVED**. No new source-byte, uncompressed-export, ZIP-size or SHA-256 measurement is claimed in this audit; the prior numeric baseline must not be presented as a measurement of this commit.

## Changes made in this audit
- No gameplay source, scenes, data, assets, workflow configuration, deployment configuration, PR state, or `main` files were changed.
- This entry records the exact current evidence and corrects the prior branch divergence count from 34 to 35 ahead commits. The branch's current head was verified independently against GitHub refs.
- The local Godot/Chromium toolchain and a safe checked-out working copy are not exposed in this run, so no local runtime execution or physics rewrite was attempted.

## Next engineering gate
1. Preserve the current isolated branch; do not merge its 110-commit divergence or import legacy project files.
2. Obtain a safe working copy and inspect the complete world-builder collision layers, road mesh dimensions, and coordinate transforms.
3. Implement a physics-query-based endpoint validator only after confirming collision masks and drivable/walkable surface ownership.
4. Add deterministic tests for clear road, building obstruction, water/cliff obstruction, valid alternate projection and fully unreachable endpoints.
5. Run the complete Godot 4.7 import/regression/Web export/Chromium pipeline on the exact new SHA, inspect every job step, confirm zero artifacts, and record source/export/ZIP measurements separately.


# Daily Web engineering audit — 2026-12-19

## GitHub source-of-truth (read-only inspection)

- Repository: `dzdfast-art/GTA-GHIBLI`; visibility **PUBLIC**; no repository settings or visibility were changed.
- Current `main`: `1f6b9e40634a71b00b478abe2490e699e8773e08`.
- Web branch `web/standalone-from-empty-2026-11-22`: `0a162beca897ae279d342aeaea1eff06482b05fe`.
- Branch comparison against current main: **36 commits ahead, 175 behind; DIVERGED**. Merge base: `fd9c6cbdf85fd804bfcbeed27b7e26fe5c486d6c`. No merge, rebase, reset, force-push or main write was performed.
- PR #35 is **CLOSED and MERGED**, merge commit `4b9c657d21870d0e2e947c041db8c2abd3ad7bdf`, merged 2026-11-22. This is historical GitHub state and conflicts with the earlier requested Draft/open state. It cannot truthfully be reported as Draft/open; this audit did not attempt to reverse the merge.
- Repository metadata still reports public visibility and Pages enabled. No Pages/Vercel deployment was initiated in this run and no settings were changed.

## Exact-head CI evidence

- Web CI run [#50269624738](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/50269624738), run number 786, tested exact branch head `0a162beca897ae279d342aeaea1eff06482b05fe` and concluded **SUCCESS** on 2026-12-18.
- Job [Godot 4.7 Web export and Chromium validation](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/50269624738/job/155048348640) completed all 12 substantive steps: Godot 4.7/templates setup; JSON validation; research/helper validation and Python tests; Godot import; gameplay foundation regression; WebAssembly export; HTML/JS/WASM/PCK presence checks; pinned Chromium install; localhost Chromium/WebGL 2 smoke; temporary package measurement and cleanup.
- GitHub reports **0 Actions artifacts** for this run. The workflow's final step reports the temporary export and ZIP deleted. The run/job API confirms the measurement step succeeded, but the exact numeric size and ZIP SHA-256 were not available in the retrieved run/job metadata; therefore this audit does not invent or repeat a new size/hash.
- This is exact-head CI evidence for import, foundation regression, Web export and Chromium smoke. It is not full-game acceptance, visual review of every region, or Firefox/Safari compatibility evidence.

## Source inspection and honest system state

- Inspected the full road-network source, world-builder source, road-graph JSON, foundation test and Web workflow. The road network uses Dijkstra over the authored graph, enforces one-way/blocked-edge rules and bounds endpoint snapping to 24 world units.
- The foundation test currently covers graph loading (16 nodes/16 edges), route selection/detour/closed access, off-road endpoint rejection and delivery of a route to the minimap. It does **not** perform PhysicsDirectSpaceState obstruction queries for the start/destination connector segments. Therefore a graph-valid connector is not yet proven physically clear of buildings, terrain or water.
- Road surfaces are generated as StaticBody3D with BoxShape3D matching the visible BoxMesh footprint; the regression checks structure/dimensions. Continuous junction coverage and real vehicle traversal over all road segments remain NOT VERIFIED.
- No gameplay source or asset was changed in this audit. No Godot executable or local Chromium runtime was available in this session, so no independent local execution is claimed; the cited CI run is the validation evidence.

## Status ledger

- Standalone Godot 4.7 Web foundation: **TESTED** (exact-head CI).
- Four named blockout regions and starter road graph: **PARTIALLY IMPLEMENTED**.
- Road-surface collider source and structural regression: **TESTED**; full-world road traversal: **NOT VERIFIED**.
- GPS graph routing: **PARTIALLY IMPLEMENTED**; physics-obstruction-aware connectors: **PLANNED / NOT VERIFIED**.
- Final character rigs/animations, complete campaign, unified persistent world state/process restart, expanded vehicle classes, combat, pedestrian/traffic/police AI, full weather, complete menus and Arabic RTL, original bundled audio and human Arabic voice acting: **PLANNED / PARTIALLY IMPLEMENTED** as applicable.
- Firefox/Safari: **NOT VERIFIED**.
- 4 GB of unique usable content: **NOT ACHIEVED**. No current exact-head source-byte or export-byte total is asserted.

## Next engineering gate

Implement collision-aware route endpoint validation using the active world's physics space, with deterministic regressions for a clear connector, a building-blocked connector, terrain/water obstruction, a valid graph detour and a fully unreachable destination. Keep the route status explicitly unreachable when no physically clear connector exists. Only then claim GPS reachability. Preserve the standalone Web branch and do not merge/rebase it onto main without explicit authorization.
