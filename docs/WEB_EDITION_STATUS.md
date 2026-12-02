# GTA GHIBLI Web Edition — Verified Status Ledger

Updated: 2026-12-02 — Harbor Auto Service reception interior verified on Godot 4.7 and Chromium  
Current game root: `web-edition/` — Godot 4.7, single-threaded WebAssembly, Compatibility renderer / WebGL 2


## Verified increment — PR #128 — Harbor Auto Service walk-in reception — 2026-12-02

- Repository: `dzdfast-art/GTA-GHIBLI`; `main` remained at `e302ff023955d6019fbdb7df68ecbeb56eee7c9b`. No write to `main` was made.
- PR #128: https://github.com/dzdfast-art/GTA-GHIBLI/pull/128 — Draft/open/unmerged. Branch `feature/web-harbor-service-reception-20261202`; current docs-updated head `a9943ed2d4c7d4e9c25f31d0dfb149fa91a9d68b`, implementation code head `ffbf10cdfb6f261fd7f1d8e146c9aade22520f0f`.
- PR #128 is stacked on PR #126 at exact base head `ff514de0ec240c65fc8d6865d09119030d7e7043`. PR #126 and its parent chain remain Draft/open/unmerged. Do not merge this child independently.
- The first Web CI attempt [run 46856456316](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46856456316) failed at the new test's GDScript parse step because `vehicle_position` was inferred from an untyped `Node`. The test now declares `vehicle_position: Vector3`; the failure was fixed rather than bypassed.
- Web CI push [run 46856669131](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46856669131): **PASS**. Web CI pull request [run 46856677921](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46856677921): **PASS**. Security Audit [run 46856677824](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46856677824): **PASS**. All three successful runs tested the exact code head `ffbf10cdfb6f261fd7f1d8e146c9aade22520f0f`.
- Godot 4.7 import, JSON/research-helper checks, all **67 GDScript regression tests**, WebAssembly export and HTML/JavaScript/WASM/PCK verification passed.
- The new reception regression checks the collision-backed floor and wall/doorway collision nodes, on-foot entry and exit, forced save and restoration of the interior player position, and rejection when the player is driving. The live service regression also proves that the terminal rejects an exterior player; the existing yaw-projected full-footprint, $30 repair, insufficient-funds and no-double-charge checks still pass.
- Chromium served the export from `127.0.0.1`, initialized a 1280×720 WebGL 2 canvas, received WASD/right-mouse/map input and reported no runtime errors or external requests.
- Browser page reload, same-profile Chromium process restart and controlled IndexedDB-unavailable tests passed. Important boundary: the new reception position is directly save/restored by the GDScript regression, but the browser probe does not specifically move into the reception before its process-restart test; reception-specific browser persistence remains **NOT VERIFIED**.
- Exact measurements from successful PR Web CI run 46856677921:

| Measurement | Result |
|---|---:|
| Tracked `web-edition/` files | 150 |
| Tracked source bytes | 415,204 bytes |
| Unique source contents / bytes | 150 / 415,204 bytes |
| Uncompressed Web export | 40,057,088 bytes (38.201 MiB) |
| Export files | 8 |
| Compressed Web ZIP | 10,341,852 bytes (9.863 MiB) |
| ZIP SHA-256 | `a128efffaa2d19f79ca57ac90ff199b2e53df8de03f511d2ca437e70a20b7497` |
| Per-run ZIP repeat check | **PASS** | Two archives built from the same export inside one CI job had identical SHA-256; this does not prove cross-run export determinism |

- Documentation-only follow-up head `a9943ed2d4c7d4e9c25f31d0dfb149fa91a9d68b` also passed Web CI push [run 46857323060](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46857323060), Web CI PR [run 46857330986](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46857330986) and Security Audit [run 46857330999](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46857330999). It again ran all 67 GDScript tests and the Chromium/WebGL2/save checks.
- On that same docs-only head, both independent Web CI runs measured 150 tracked Web files / 415,204 unique source bytes and 40,057,088 uncompressed export bytes across eight files. Both ZIPs were 10,341,853 bytes, but their SHA-256 values differed: push run `0c9b0afeb16a2186a408292750cc145a5126e0fc94000bf716415b584f5470b8`; PR run `28641c64bf3db98eca90e0eda7b0d8d6fdcca45a2ff216b58955145e5bc3181e`. The per-run double-pack check passed, but **cross-run byte-for-byte export reproducibility is NOT VERIFIED**; the differing one-byte-level package content needs a future per-file-hash investigation.
- Web CI artifact lists for all successful runs were empty. The export and ZIP were measured on ephemeral runners and deleted. The Security Audit retained only its 6,772-byte `gitleaks-results.sarif` diagnostic report; it is not a game artifact.
- Current classification: reception blockout geometry and collision-node structure **IMPLEMENTED — TESTED**; on-foot transitions and GDScript save/restore **TESTED**; exterior terminal restriction **TESTED**; final architecture/art, full workshop simulation, manual visual review, reception-specific browser process-restart persistence and other building interiors **NOT VERIFIED / PLANNED**. Firefox and Safari remain **NOT VERIFIED**.
- The 4 GB genuine-content target remains **NOT REACHED**. These measurements include the Godot Web runtime in the export and must not be represented as 40 MB of unique authored assets.

## Verified increment — PR #124 — repair-station state and persistent relay lamps — 2026-11-30

- Repository `dzdfast-art/GTA-GHIBLI` remains public. Current `main` is `e302ff023955d6019fbdb7df68ecbeb56eee7c9b`; this increment did not write to or merge `main`.
- PR #35 was already closed and merged on 2026-11-22. The old clean-start branch `web/standalone-from-empty-2026-11-22` remains at `9cdcec813aa874532e9c4c5d3113f967a9a0a26a`; it is not the active review head.
- PR #124: https://github.com/dzdfast-art/GTA-GHIBLI/pull/124 — Draft/open/unmerged. Branch `feature/web-repair-station-persistence-20261129`, head `7494f1ae41795c2ba0c421056a9d5bcf42be947e`, stacked on PR #123 head `d079178cbae201aac20fb4b331008369105ee546`.
- Web CI [run 46397816564](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46397816564): **PASS** on the exact head above. Security audit [run 46397816538](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46397816538): **PASS**. The Web CI artifact list is empty.
- Godot 4.7 import, JSON/research-helper validation, all **64 GDScript regression tests**, WebAssembly export, HTML/JavaScript/WASM/PCK verification and Chromium/WebGL2 smoke all passed. Chromium initialized 1280×720 WebGL 2, received WASD/right-mouse/map input, and reported no runtime errors or external network requests.
- The reusable `world_repair_registry` stores three stable relay IDs with validated `offline`, `powered` and `damaged` states. The three physical Mission 005 relay cabinets display state lamps/labels; state is included in the live-game autosave, restored on page reload and restored after Chromium process restart with the same persistent profile. Mission 005 retry resets the relays; completion retains the powered state.
- The browser save probe also verifies selected player, mission, vehicle, inventory, NPC and world state. With IndexedDB removed before Godot startup, the WebGL2 game still starts, saves are readable only within the active page session, and the HUD makes no durable-storage claim. This is a controlled API-unavailable simulation, not full private-mode or quota-exhaustion coverage.
- The save-reload assertion was corrected to account for the live Mission 005 countdown. The prior test required exactly 120.00 seconds after reload, despite the timer continuing while the game runs. The revised check requires the restored timer to remain positive and no greater than the 120-second saved value, while independently checking mission stage and wallet. The diagnostic helper now surfaces a game-reported failure code instead of hiding it behind a 90-second timeout.
- Exact measurements from successful Web CI run 46397816564:

| Measurement | Bytes | Decimal MB | MiB |
|---|---:|---:|---:|
| Tracked `web-edition/` source | 377,548 | 0.378 | 0.360 |
| Deduplicated unique source content | 377,548 | 0.378 | 0.360 |
| Uncompressed Web export | 40,041,284 | 40.041 | 38.186 |
| Compressed Web ZIP | 10,326,557 | 10.327 | 9.848 |

- Tracked Web source files: **146**; unique content blobs: **146**; exported files: **8**.
- ZIP SHA-256: `717658effe550d44190679eab32beed7ac9fc2e4ce085a6a5bef2b37e71f7197`.
- Export and ZIP were created only on the ephemeral Actions runner, measured and deleted. No Web build artifact was uploaded. The 4 GB real-content target remains **NOT REACHED**; the export includes the Godot runtime and is not 40 MB of unique authored assets.
- Status: repair registry and relay-state serialization **TESTED**; Mission 005 remains an early provisional mission; full campaign, detailed environment, final character rigs, complete traffic/police simulation, combat integration, original audio and expressive Arabic voice acting remain incomplete. Chromium is the only browser acceptance runner; Firefox/Safari remain **NOT VERIFIED**.

---
## Historical verified increment — PR #114 — 2026-11-26

- PR #114: https://github.com/dzdfast-art/GTA-GHIBLI/pull/114 — Draft/open/unmerged; branch `fix/web-indexeddb-blocked-session-only-20261126`, stacked on PR #111 branch `feature/web-save-persistence-warning-20261125`.
- Tested functional-code head: `ebf6b01ad4e01b201838cfbb07fa750980d18613`; base head: `2c62e183ef6c05e1398bac8e483a4a9245d9c849`.
- Web CI [run 45796853793](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45796853793): **PASS**. Security audit [run 45796853567](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45796853567): **PASS** — Gitleaks found no leaked secrets.
- The functional change set at the tested code head comprised three files: the CI-only Chromium blocked-storage helper, its Web CI step/path filter, and the CI-only probe mode in `web-edition/tests/web_save_probe.gd`. No legacy game scenes, scripts or assets were changed. This ledger/spec refresh adds documentation only.
- Godot 4.7 import, JSON/research-helper checks, all **61 GDScript regression tests**, WebAssembly export, HTML/JavaScript/WASM/PCK verification, normal Chromium smoke, live-game page-reload persistence and the new blocked-IndexedDB test all passed.
- The blocked-storage test removed `window.indexedDB` before the Godot runtime started. Chromium still initialized the 1280×720 WebGL 2 canvas. Godot reported `user://` as non-persistent. A successful write was readable again in the same active page session and the HUD displayed **SESSION ONLY — allow browser storage**; it did not claim durable browser storage. No external requests or browser runtime errors were observed.
- The normal Chromium context still passed the separate full-page reload test for the selected live-game fields. The two tests cover different storage states and must not be conflated.
- First CI attempt [run 45796460729](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45796460729) failed before executing the new test because the helper contained escaped JavaScript template-literal delimiters. The helper was corrected in `ebf6b01`; the subsequent complete Web CI run passed.
- Exact measurements from successful run 45796853793:

| Measurement | Bytes | Decimal MB | MiB |
|---|---:|---:|---:|
| Tracked `web-edition/` source | 262,378 | 0.262 | 0.250 |
| Deduplicated unique source content | 262,378 | 0.262 | 0.250 |
| Uncompressed Web export | 39,995,840 | 39.996 | 38.143 |
| Compressed Web ZIP | 10,377,709 | 10.378 | 9.897 |

- Tracked Web source files: **138**; unique content blobs: **138**; exported files: **8**.
- ZIP SHA-256: `0ce749defaffd66370f375ef75f6f36450fbc1e1b9842169070784f76bcd893d`.
- Web export and ZIP were created only on the ephemeral Actions runner, measured and deleted. The artifact list for run 45796853793 was empty. No Android/APK workflow ran for PR #114.
- The 4 GB real-content target is **NOT REACHED**. The 40 MB export includes the Godot Web runtime and current game pack; it must not be described as 40 MB of unique authored game assets.
- Remaining boundaries: this test removes the IndexedDB API in Chromium; it is not a full private-browsing, quota-exhaustion or browser-policy test. Browser close/reopen, Firefox/Safari, visual review and complete game acceptance remain unverified.

---

## Repository and review state

- `main`: `e4c26a0e4e9d6945233b3032ed6966a7356103ab`; unchanged by this increment.
- PR #35 was closed and merged on 2026-11-22 at 13:56:51 UTC. The original clean-start branch `web/standalone-from-empty-2026-11-22` currently points to `9cdcec813aa874532e9c4c5d3113f967a9a0a26a`; it is no longer the active review head.
- The earlier PR #105 → #108 → #109 → #111 save-persistence chain is historical. The current mission/save review sequence is PR #115 → #116 → #117 → [PR #118](https://github.com/dzdfast-art/GTA-GHIBLI/pull/118); all remain Draft/open/unmerged. PR #118 is stacked on PR #117's Mission 004 branch. PR #114 is closed without merge; its branch remains in the ancestry of PR #115.
- PR #111 is Draft/open/unmerged. Branch: `feature/web-save-persistence-warning-20261125`. Code changes were introduced at `fb16cf06a3d6d03404bb7e58900d4b38de4f90aa`; the last fully verified PR head before this ledger refresh was `24ed445c5edc48d97692e91e62abe0015471dbfe`.
- PR #111 is stacked on PR #109 branch `feature/web-browser-save-reload-20261125` at `bbf4959b43fd768798bdba706b592ae5dccf2925`. No merge or approval was performed.
- The original PR #35 state supplied in the earlier request is historical, not current. No changes from this increment were written to `main`.
- All game-code and regression-test changes in PR #111 are under `web-edition/**`; the only outside code change is the local Chromium save/reload CI helper. No Android/APK build, public deployment, Pages/Vercel hosting or public Web download was created.

## Current save-persistence status

| System | Status | Evidence and boundary |
|---|---|---|
| Versioned `user://` save-slot backend | **TESTED** | JSON envelope v1, SHA-256 integrity, safe slot IDs, atomic replacement, backup recovery and schema migration |
| Native process-restart fixture | **TESTED** | A separate Godot writer and reader process restore nested save data |
| Live-game state capture/restore | **PARTIALLY IMPLEMENTED — TESTED for selected fields** | Chromium probe verifies player transform, Mission 001 stage/wallet, health/stamina, time/weather, weapon inventory, one activity, landmark discovery, NPC relationship, wanted level, mission objective/reward, language setting, vehicle transform and active-vehicle state |
| Chromium page-reload persistence | **TESTED — same browser context and origin** | CI writes through the actual game scene, reloads the page, then checks that the same selected live-game state is restored |
| User-visible storage status | **TESTED** | HUD distinguishes browser storage, session-only storage and write failure; English and Arabic warning strings are covered by GDScript regression tests |
| Godot `OS.is_userfs_persistent()` signal | **TESTED as a status hint** | The Chromium probe reports `true` before and after page reload in the normal CI context; Godot documents that this method can produce false positives |
| IndexedDB API unavailable in Chromium | **TESTED — controlled simulation** | PR #114 removes `window.indexedDB` before Godot starts; WebGL 2 initializes, Godot reports non-persistent storage, a successful save is readable in the active page, and the HUD says session-only; not a full private-mode/quota/policy test |
| Private browsing, storage quotas and browser policy restrictions | **NOT VERIFIED** | No separate full private-mode, quota-exhaustion or enterprise-policy test has been run |
| Browser process close/reopen with the same persistent profile | **TESTED — selected live-game state** | PR #118 closes Chromium and relaunches it with the same profile; selected player, mission, vehicle, inventory, NPC and world state restore. A fresh profile/context is not tested |
| Complete save/restore of all gameplay systems and Missions 001–004 | **PARTIALLY IMPLEMENTED** | The live serializer covers multiple registries, but the current reload probe verifies selected fields only; not every future entity/system is integrated or proven |

### User-facing storage behavior

- If Godot reports browser persistence, the HUD says that browser storage is available but may still be cleared by the browser.
- If Godot reports that `user://` is not persistent, the HUD warns that saves are session-only and asks the player to allow browser storage.
- A failed save write produces an explicit save-error message.
- Arabic and English status messages are implemented.
- `OS.is_userfs_persistent()` is not treated as proof by itself. Godot's documentation explicitly warns that it can give false positives. Actual page-reload restoration remains a separate CI check.
- Godot's Web export documentation says IndexedDB must be allowed for `user://` persistence. PR #114 now verifies a controlled Chromium API-unavailable simulation; full private-browsing, quota and enterprise-policy behavior remains unverified. See [Godot 4.7 Web export — data persistence](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html#using-cookies-for-data-persistence).

## Verification — tested PR head `24ed445`

- Web CI push [run 45600494780](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45600494780): **PASS**.
- Web CI pull-request [run 45600505696](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45600505696): **PASS**.
- Security audit [run 45600505678](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45600505678): **PASS** — Gitleaks found no leaked secrets.
- Godot 4.7 import, project JSON and research-helper validation passed.
- **61 GDScript regression tests** ran with detection for `ERROR:`, parse errors, failed assertions and invalid calls. The new storage-status test passed.
- WebAssembly export and HTML/JavaScript/WebAssembly/PCK verification passed.
- Chromium initialized a 1280×720 WebGL 2 canvas, delivered keyboard/mouse/map input, and reported no browser runtime errors or external network requests.
- The save-reload probe confirmed IndexedDB availability, read Godot's `user://` persistence flag as true before and after page reload, saved selected live-game state, reloaded the same local origin, restored the tested values, and removed its temporary autosave slot.
- This is a repeatable Chromium page-reload test, not proof of browser-restart persistence, private/blocked-storage behavior, Firefox/Safari support, visual quality or full-game acceptance.

## Exact size measurements from Web CI run 45600505696

| Measurement | Bytes | Decimal MB | MiB |
|---|---:|---:|---:|
| Tracked `web-edition/` source | 260,667 | 0.261 | 0.249 |
| Deduplicated unique source content | 260,667 | 0.261 | 0.249 |
| Uncompressed Web export | 39,995,840 | 39.996 | 38.143 |
| Compressed Web ZIP | 10,377,709 | 10.378 | 9.897 |

- Tracked source files: **138**; unique content blobs: **138**.
- Export files: **8**.
- ZIP SHA-256: `bc58102daffa0199b04f4f5014a04fe4db688d00f34d0d9a9b29d6643a696ca3`.
- Web export and ZIP were created on the ephemeral runner, measured and deleted. The Web CI artifact list for run 45600505696 was empty. The security workflow produced only its 6,772-byte Gitleaks SARIF report, not a game export.
- The 4 GB real-content target is **NOT REACHED**. Source bytes remain small; the Web export includes the Godot runtime and current game pack and must not be described as 40 MB of unique authored game content.

## Next technical steps

1. **Completed in PR #114:** Chromium test with the IndexedDB API unavailable before Godot startup; it verifies session-only readback or explicit save failure, no durable-storage claim, no runtime errors and no external requests.
2. **Completed in PR #118:** close the Chromium process and relaunch it with the same persistent profile; restore selected live-game state and verify deletion of the autosave and `.bak`, `.tmp`, `.recover` sidecars. A fresh profile, private mode, quota exhaustion and other browsers remain unverified.
3. Continue integrating every mission, player, NPC, vehicle, inventory, activity and world-state owner into the live save/restore contract, with per-system restart assertions.
4. Continue expanding original world geometry, interiors, roads, character rigs/animations, real mission content and locally bundled audio. The current foundation systems are not a finished game.
5. Add Firefox and Safari jobs only when suitable runners are available; do not claim cross-browser support before those jobs pass.

---


---

## Verified navigation baseline — PR #41 passed — 2026-11-23

- PR #41: https://github.com/dzdfast-art/GTA-GHIBLI/pull/41 — Draft/open/unmerged; stacked on PR #40.
- Tested branch-head run: https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45230635607 — PASS.
- Security audit: https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45230669321 — PASS.
- Tested PR #41 head: ba9396d61c0e72491c7fdc10a8e31d914b647ce0.
- Godot import, JSON/research checks, foundation gameplay regression, WebAssembly export, export-file verification, Chromium/WebGL2 smoke test, package measurement and cleanup all passed.
- Added regression evidence: GPS turns identified left/right on a controlled graph; the lighthouse route shows the expected right-turn prompt and HUD displays the next turn with remaining distance.
- Chromium reported a 1280x720 Godot canvas with WebGL2, keyboard/mouse/map input delivered, no runtime errors and no external requests. This is not full-game or cross-browser acceptance.
- PR #41 Web ZIP: 10,297,171 bytes (10.297 MB decimal / 9.820 MiB); uncompressed export: 39,893,174 bytes (38.045 MiB); seven files; SHA-256 d7e6bb4bde4868214c98639dd89bf8e3d3c7b40638a4f5f363dfe5af62a0c823.
- CI artifact list for run 45230635607 was empty; temporary Web export directory was removed after measurement.

## Next increment — PR #42 road closures and one-way edges — CI pending

- PR #42 candidate branch: feature/web-gps-road-closures-20261123, stacked on PR #41 branch feature/web-gps-turn-guidance-20261123.
- Route graph validation now supports bidirectional, forward-only and reverse-only edges; duplicate IDs and unsupported direction values are rejected.
- The planner supports runtime edge blocking/unblocking. A* skips blocked edges and recalculates from the current position; the game root exposes set_road_edge_blocked for gameplay/world systems.
- Regression coverage added for a live closure clearing the active HUD/map route, reopening restoring it, a synthetic alternate path selected after a closure, unreachable status when all paths close, and enforcement of a one-way edge.
- The current actual world remains a single starter corridor with six access spurs and has no alternate street grid/closure simulation. The alternate-route test uses a controlled graph until the world topology grows.
- PR #42 code is IMPLEMENTED — CI NOT YET VERIFIED.

---

## Verified navigation baseline — PR #40 passed — 2026-11-23

- PR #40: https://github.com/dzdfast-art/GTA-GHIBLI/pull/40 — Draft/open/unmerged, stacked on PR #39.
- Tested PR #40 merge-ref run: https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45229951546 — PASS.
- Security audit: https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45229951201 — PASS.
- Tested PR #40 head: 1b84a1e5cdb06b8180ab49d017546ff667b7e0ab.
- Godot import, foundation regression, WebAssembly export, export-file verification, Chromium/WebGL2 localhost smoke, size/hash measurement and temporary build cleanup all passed.
- Foundation regression specifically confirms all six POIs reachable on the starter road graph, out-of-range snap rejected, road distance and route geometry updated on full map/minimap, player movement, sedan entry/drive/exit, Mission 001 reward idempotency and mission-stage/wallet restoration.
- Chromium confirms a 1280x720 WebGL2 canvas, keyboard/mouse/map event delivery, no runtime errors and no external requests. This is a smoke test, not complete-game or cross-browser acceptance.
- PR #40 measured Web ZIP 10,294,008 bytes (10.294 MB decimal / 9.817 MiB); uncompressed export 39,889,958 bytes (38.042 MiB); seven export files; ZIP SHA-256 b697d7c4c1ed810299757a5b3ca28581d1842185117e97db1dd670c2220f4b11.
- CI artifact listing for PR #40 returned no artifacts; the export folder was deleted on the runner after measurement.

## Next increment — PR #41 basic turn guidance — CI pending

- PR #41: https://github.com/dzdfast-art/GTA-GHIBLI/pull/41 — draft branch feature/web-gps-turn-guidance-20261123, stacked on PR #40.
- Added route-derived left/right maneuver data to the A* result, excluding near-straight and near-reversal bends.
- The gameplay HUD now displays the next turn instruction and its remaining distance; when the route has no remaining turn, it displays continuation guidance. Unreachable routes produce a no-connected-road-route message.
- Regression coverage added for left and right turns in an isolated three-node graph, the lighthouse route's right turn and HUD instruction/distance.
- This increment is IMPLEMENTED — CI NOT YET VERIFIED. It is only basic turn guidance on the tiny starter corridor/access-spur graph, not full navigation voice prompts or comprehensive step-by-step guidance.

---

## Authoritative status update — 2026-11-23 — PR #40 road-graph GPS (CI pending)

This section is the current status snapshot for the Web Edition. Older entries below are retained as historical records and may describe earlier branches, CI runs or delivery rules.

### Current branch and review stack
- PR #39: [Add interactive world map and selectable waypoints](https://github.com/dzdfast-art/GTA-GHIBLI/pull/39), open, Draft, unmerged; head 5f3a8dd5e135feb2af0cd09c426a007cc11185d4.
- PR #40 candidate branch: feature/web-road-graph-gps-20261123, based on the PR #39 head. PR #40 is intended to stack on PR #39 rather than repeat its entire diff against main.
- main has not been edited or merged by this work.
- Godot/Web edition only. No Android export or phone acceptance is included.

### Verified previous baseline
- PR #39 Web CI: [run 45221217715](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45221217715) — PASS.
- The completed Chromium localhost step reported WebGL 2 initialisation, delivery of keyboard/mouse/map input, no browser runtime errors and no external requests.
- The same run reported a 10,284,365-byte Web ZIP (10.284 MB decimal), an uncompressed export of 39,880,082 bytes (38.033 MiB), and ZIP SHA-256 43286ecfabf9905a519eab051bf3a4f128739a9883ad22d015796fae81590202.
- Security audit: [run 45221217828](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45221217828) — PASS.
- These are PR #39 measurements, not measurements for PR #40.

### Navigation increment — implemented, awaiting CI
- Added web-edition/scripts/world/route_planner.gd: a small A* route planner with graph validation, bounded nearest-node snapping, road-edge costs, reconstructed route geometry, route distance and explicit unreachable results.
- Added road graph data in world_builder.gd: a bidirectional east-west starter corridor plus six point-of-interest access spurs.
- Added visible access-road strips from the corridor to the six current points of interest.
- Connected waypoint selection and player movement to route recalculation, with route geometry drawn on the full map and minimap.
- HUD distance now identifies a road route rather than a straight-line distance.
- Expanded web_foundation_test.gd to check graph completeness, reachability of all six points of interest, bounded-snap rejection, route distance beyond direct distance for the lighthouse route, and route propagation to both maps.
- These code changes are IMPLEMENTED — CI NOT YET VERIFIED at the time of this status entry. Do not describe the new GPS as tested until PR #40 CI completes successfully.

### Navigation limits that remain
- This graph models only the existing straight east-west corridor and six simple access spurs.
- Full local streets, intersections, junction turn restrictions, one-way roads, closures, alternate routes, dynamic obstacles, pedestrian paths, voice guidance and turn-by-turn instructions remain unimplemented.
- The current bounded nearest-node snap is 36 world units for gameplay route updates. A distant start or destination can be correctly reported as unreachable; this is not a complete GPS for the eventual open world.

### CI package privacy correction
- PR #39 run 45221217715 created Actions artifact ID 14839509383, named GTA-GHIBLI-Web-Edition, size 10,284,845 bytes, with recorded expiry 2026-12-07T16:53:58Z. Because the repository is public, it must be treated as downloadable by the public until expiry.
- The available GitHub actions in this session expose artifact listing and download, but not artifact deletion. The existing PR #39 artifact has therefore NOT been deleted; no claim of deletion is made.
- PR #40 updates the workflow to stop uploading Actions artifacts and to remove the temporary Web export directory on the runner after measurement. This correction applies to subsequent workflow runs; it does not retroactively remove artifact ID 14839509383.
- No Pages, Vercel or other public game deployment was created.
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

## Authoritative Web development update — 2026-11-26 — Mission 002 first playable pass

### Repository and PR state at this run
- `main` was observed at `e4c26a0e4e9d6945233b3032ed6966a7356103ab` and was not modified by this run.
- The original clean-project branch `web/standalone-from-empty-2026-11-22` still exists at `9cdcec813aa874532e9c4c5d3113f967a9a0a26a`.
- PR #35 is **closed and merged** (2026-11-22 13:56:51 UTC); it is not an open Draft. This merge predates this run.
- PR #114 remains Draft/open and supplies the tested Web save-persistence foundation.
- PR #115 is Draft/open, stacked on PR #114, and contains this Mission 002 slice. Current source commit before this status-only follow-up: `8f2f20d4360c027fb21f3753309e68f9da867127`.
- No PR was merged or closed by this run. No changes were made to `main`, repository visibility or repository settings.

### What was implemented
- Added structured `web-edition/data/missions/mission_002.json` for the provisional original chapter `إشعار السوق`.
- Added a visible procedural Harbor Market noticeboard with a real `market_notice` interaction and a seventh point-of-interest/mission marker.
- Extended the playable mission state machine to stages 0–5:
  - Mission 001: Claire → Nora, $250.
  - Mission 002: Nora → inspect the Harbor Market noticeboard → Nora, $300.
- Added explicit mission-step and mission-completed signals, mission objective progress, prerequisite completion, idempotent reward settlement, automatic mission waypoint selection, and stage/wallet persistence.
- Added reset handling so a new game clears mission objective, reward and prerequisite registries.
- Replaced the previous text-based inference of mission objective progress with explicit step IDs.
- The road graph originally rejected the new board point because `-75.0` and `-74.8` rounded to the same node ID. The final implementation assigns stable index-based road node IDs and has a regression assertion that the two nearby coordinates remain distinct.
- Updated this master specification, the Web README, the asset provenance register and CI JSON validation.

### Exact validation evidence
- Final code commit tested: `8f2f20d4360c027fb21f3753309e68f9da867127`.
- Web CI [#45801655909 — PASS](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45801655909).
- Security audit [#45801722751 — PASS](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45801722751).
- Godot 4.7 project import and JSON validation passed.
- **62 GDScript regression tests passed**, including the new two-mission campaign test and full game-root mission integration.
- WebAssembly export and required HTML/JavaScript/WASM/PCK validation passed.
- Chromium started the exported game on `127.0.0.1` with WebGL 2 at 1280×720. WASD, right-mouse drag and map-key events were delivered; no browser runtime errors or external runtime requests were observed.
- Chromium save acceptance passed for same-origin page reload and a separate browser-process restart using the same persistent profile. The tested live-game payload included player, mission, vehicle, inventory, NPC and world state.
- With IndexedDB unavailable before runtime initialization, the game retained its WebGL 2 canvas, reported non-persistent storage, kept a successful save readable in the active page session and did not claim durable browser storage.
- The earlier failed attempt [#45801411315](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45801411315) is retained in history; it detected the duplicate rounded road-node ID. It is not counted as a pass. The corrected final head above passed.

### Exact source and Web export measurements
| Measurement | Result |
|---|---:|
| Tracked Web source files | 140 |
| Tracked Web source bytes | 279,043 bytes (0.279 MB) |
| Unique tracked content items | 140 |
| Unique tracked content bytes | 279,043 bytes (0.266 MiB) |
| Temporary Web export files | 8 |
| Uncompressed Web export | 40,003,704 bytes (40.004 MB; 38.151 MiB) |
| Compressed Web ZIP | 10,384,700 bytes (10.385 MB; 9.904 MiB) |
| ZIP SHA-256 | `b103ba412f2a441d59dd4bfdcdb5296717b4efe86eb8303983394c33a9deb381` |

The export and ZIP were created only on the ephemeral runner, measured and deleted. The Actions artifact list is empty. These measurements include the Godot Web runtime and current game pack; they are not 40 MB of unique authored art. The long-term 4 GB genuine-content target is **NOT REACHED**.

### System status after this increment
| System | Status | Evidence / limit |
|---|---|---|
| Godot 4.7 import and WebAssembly export | **TESTED** | CI #45801655909 |
| Chromium WebGL 2 runtime and keyboard/mouse delivery | **TESTED** | 1280×720 local browser smoke |
| Mission 001 | **TESTED — first playable pass** | Claire → Nora; $250; objective/prerequisite/reward record |
| Mission 002 | **TESTED — first playable pass** | Nora → physical noticeboard → Nora; $300; one-time reward |
| Mission save restoration | **TESTED — selected live-game state** | Mission stage 5 and $900 wallet in GDScript; player/mission/vehicle/inventory/NPC/world in Chromium reload and process-restart probe |
| Browser storage degradation | **TESTED — controlled IndexedDB-unavailable simulation** | Session-only save remains readable in current page; no durable claim |
| World map and GPS | **PARTIALLY IMPLEMENTED** | Seven POIs and small connected prototype road graph; not a complete road network |
| Four world regions | **PARTIALLY IMPLEMENTED** | Connected blockout geometry, not final detailed terrain/interiors |
| Leo/Claire/Mia/Nora character presentation | **PARTIALLY IMPLEMENTED** | Temporary placeholders; final rigs, facial animation and acting absent |
| Vehicles | **PARTIALLY IMPLEMENTED** | One playable sedan; other classes and full handling/audio remain incomplete |
| Pedestrian, traffic and police simulation | **PARTIALLY IMPLEMENTED** | Service/controller tests exist; complete live open-world simulation is not established |
| Arabic dialogue voice acting and environmental audio | **PLANNED / NOT IMPLEMENTED** | Dialogue is text-only; no actual voice/audio asset is claimed |
| Full campaign, fail/retry, cinematics | **PLANNED** | Only the first two provisional mission slices are playable |
| 4 GB unique Web content | **NOT REACHED** | Current source/export measurements above; no filler or duplicated files counted |

### Remaining limits and next technical increment
The Mission 002 story beat is a provisional original proposal, not a maintainer-approved final narrative. It has no fail/retry branch, cinematic scene or voiced dialogue. The noticeboard interaction is tested through the Godot world-signal path, but a human visual/playthrough review is still outstanding. The world remains blockout-scale, character models remain placeholders, the road network is small, and the game is not complete. Firefox/Safari, private-browsing/storage-quota edge cases and complete visual acceptance are not verified.

Next: build a third mission slice only after the current two-mission save/waypoint flow is stable, then expand the Harbor City market block with a real enterable shop interior and persistent shop transactions, with browser reload coverage.


## Authoritative Web development update — 2026-11-27 — Mission 003 first playable pass

### Repository and review state
- `main` was observed at `e4c26a0e4e9d6945233b3032ed6966a7356103ab`; this work did not modify it.
- The original clean-project branch `web/standalone-from-empty-2026-11-22` remains at `9cdcec813aa874532e9c4c5d3113f967a9a0a26a`.
- PR #35 is closed and merged since 2026-11-22; it is not an open Draft. This run did not merge, close or retarget any PR.
- PR #114, #115 and #116 are Draft/open. PR #116 is stacked on PR #115's branch `feature/web-mission-002-harbor-market-20261126`; it remains unmerged.
- Mission 003 gameplay code first passed at `4a4ad91714b394d02139643570132dbc2002f42d`; the documentation/mission-note follow-up passed at `25e6bf932a0907e4a6ea1d3f5437c3ea136913ef`. The tested deterministic-packaging commit `51775afefc2f30107747fbbad2bea42a83af920e` passed PR Web CI #45982581835 plus Security Audit #45982581734. This status record is a documentation-only follow-up and does not change game code or export inputs.
- Earlier Web CI [#45979482404](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45979482404) failed because the market-entry interaction did not record its objective. That failure is retained as evidence and is not counted as a pass. The missing objective registration and entry-step signal were corrected.
- Corrected gameplay Web CI [#45980722964 — PASS](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45980722964) and Security Audit [#45980987636 — PASS](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45980987636) tested the mission fixes. Latest full PR Web CI [#45982581835 — PASS](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45982581835) and Security Audit [#45982581734 — PASS](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/45982581734) tested the current deterministic-packaging head.

### What changed
- Mission 003, `مؤونة الطريق`, now progresses from Nora to the physical Harbor Market interior, through a real shop purchase, and back to Claire for delivery and a one-time $150 reward.
- The market-entry step now updates the registered mission objective and is included in autosave.
- The mission can no longer advance through a raw `market_shop_purchase` interaction. The game root accepts the mission purchase only after the player is inside the shop and the inventory transaction succeeds.
- The required bottle cannot be sold while delivery is pending. A successful delivery consumes one bottle from player inventory without restoring shop stock.
- The post-delivery save records mission stage 8, wallet $1,025, zero carried mission water and seven bottles remaining in shop stock.
- Added regression checks for premature delivery, direct-purchase bypass, protected mission inventory, consumption on delivery, objective progress and autosave restoration.

### Exact validation evidence
- Godot 4.7 project import, mission/world JSON validation and research helper checks passed.
- **63 GDScript regression tests passed**, with runtime-error detection enabled. This includes the campaign, shop transaction, game-root integration, world foundation and save-state tests.
- WebAssembly export and required HTML, JavaScript, WASM and PCK checks passed. The CI-only browser save-probe scene/script were excluded from the normal game PCK.
- Chromium served the exported game from `127.0.0.1`; WebGL 2 initialized at 1280×720, keyboard/mouse events were delivered, and no browser runtime errors or external runtime requests were observed.
- The live game save passed same-origin page reload and separate Chromium process restart using the same persistent profile. The controlled IndexedDB-unavailable test retained session-only readability and did not claim durable storage.
- The CI job completed successfully and removed the temporary export and ZIP. The Actions artifact list was empty.
- The ZIP is now generated from sorted file paths with fixed timestamps and permissions. CI builds it twice and compares SHA-256; `WEB_ZIP_REPRODUCIBLE=true` passed. An earlier attempt failed on an unsupported `ZipInfo.compresslevel` attribute; that line was removed before the successful run.

### Exact source and Web export measurements
| Measurement | Result |
|---|---:|
| Tracked Web source files | 142 |
| Tracked Web source bytes | 319,060 bytes (0.319 MB) |
| Unique tracked content items | 142 |
| Unique tracked content bytes | 319,060 bytes (0.304 MiB) |
| Temporary Web export files | 8 |
| Uncompressed Web export | 40,023,216 bytes (40.023 MB; 38.169 MiB) |
| Compressed Web ZIP | 10,312,719 bytes (10.313 MB; 9.835 MiB) |
| ZIP reproducibility | **TESTED** | Two archives built in one CI run had identical SHA-256 using sorted paths and fixed timestamps/permissions |
| ZIP SHA-256 | `ca24cfb78a6c07ff34c1cbd57b0155bbc1e3665bbdc3c1d599e16dd5f985079e` |

The export and ZIP were created only on the ephemeral runner, measured and deleted. No downloadable Actions artifact was retained. These measurements include the Godot Web runtime and current game pack; they are not all unique authored art. The long-term 4 GB genuine-content target is **NOT REACHED**.

### System status after this increment
| System | Status | Evidence / limit |
|---|---|---|
| Godot 4.7 import, WebAssembly export and export-file validation | **TESTED** | CI #45980722964 |
| Chromium WebGL 2 runtime and keyboard/mouse delivery | **TESTED** | 1280×720 localhost smoke; no runtime errors/external requests |
| Mission 001 | **TESTED — first playable pass** | Claire → Nora; $250 one-time reward |
| Mission 002 | **TESTED — first playable pass** | Nora → physical noticeboard → Nora; $300 one-time reward |
| Mission 003 | **TESTED — first playable pass** | Nora → enter market → buy water → deliver to Claire; $150 one-time reward; bottle consumed |
| Harbor Market transactions | **TESTED — first playable pass** | Bounded stock, buy/sell, mission-item protection and delivery consumption |
| Mission/shop autosave | **TESTED — selected live-game state** | Mission stage 8, wallet $1,025, carried water 0, shop water stock 7 |
| Browser save persistence | **TESTED — Chromium only** | Same-origin page reload and separate browser-process restart restored player, mission, vehicle, shop inventory/stock, NPC and world state |
| Browser storage degradation | **TESTED — controlled IndexedDB-unavailable simulation** | Session-only save remains readable in active page; no durable claim |
| World map and GPS | **PARTIALLY IMPLEMENTED** | Eight POIs and connected prototype street grid; not a complete city network |
| Four world regions | **PARTIALLY IMPLEMENTED** | Connected blockout geometry, not final terrain/buildings/interiors |
| Leo/Claire/Mia/Nora presentation | **PARTIALLY IMPLEMENTED** | Placeholder models; final rigs, facial animation and acting absent |
| Vehicles | **PARTIALLY IMPLEMENTED** | One playable sedan and tested vehicle services; other classes and final handling/audio incomplete |
| Pedestrian, traffic and police simulation | **PARTIALLY IMPLEMENTED** | Individual services and regression tests exist; complete live simulation is not established |
| Arabic voice acting and regional environmental audio | **PLANNED / NOT IMPLEMENTED** | Dialogue remains text-only; no recorded voice performance is claimed |
| Full campaign, fail/retry and cinematics | **PLANNED** | Only the first three provisional mission slices are playable |
| 4 GB unique Web content | **NOT REACHED** | Exact source/export measurements above; no filler or duplicated files counted |

### Remaining limits and next technical increment
Mission 003 remains a provisional original story proposal, not a maintainer-approved final campaign chapter. It has no fail/retry branch, cinematic scene or voiced dialogue. The market is one prototype interior; the rest of the city, character art, vehicle classes and open-world simulation remain incomplete. This is foundation regression and Chromium smoke coverage, not full-game acceptance. Human visual review, Firefox/Safari, private-browsing and storage-quota edge cases remain unverified.

Next: build Mission 004 as an original vehicle-and-GPS delivery across a second region, with checkpoint/fail/retry rules and save/reload tests. Keep the mission linked to real world locations and road routes rather than a menu-only objective.


---

## Authoritative Web development update — 2026-11-28 — PR #118 save cleanup and Mission 004 documentation

### Repository and review state
- Repository: `dzdfast-art/GTA-GHIBLI`.
- `main` remained at `e4c26a0e4e9d6945233b3032ed6966a7356103ab`; no main-branch update was made in this run.
- Original clean-start branch `web/standalone-from-empty-2026-11-22` remains at `9cdcec813aa874532e9c4c5d3113f967a9a0a26a`. PR #35 was already closed and merged on 2026-11-22; this run did not merge, close, approve or retarget any PR.
- Current review head: PR #118, Draft/open/unmerged, branch `fix/web-save-cleanup-verification-20261127`, final head `bdcbd809075b382db33083f376fa8ba177f35a18`, based on PR #117's Mission 004 branch at `202c8aea37566611c5c2fd5de25c3fc303ff94ba`.
- The implementation/documentation follow-up changed six files: the Chromium restart helper, two Web save regression files, the master specification, the Web README and the asset provenance register. This status-ledger update is the seventh file. No old game scenes, old Android source or legacy assets were changed.

### What changed
- The browser cleanup probe now JSON-serializes values before placing them in DOM attributes. A JavaScript empty array previously became an empty DOM string through implicit array-to-string conversion; the browser assertion therefore could not distinguish a valid empty array from missing evidence.
- The save-slot manager regression test creates a primary save plus `.bak`, `.tmp` and `.recover` sidecars, verifies that `delete_slot` removes all four files and reports success, then verifies that a second deletion of the absent slot reports false.
- The Chromium process-restart test now requires an explicit successful deletion result and confirms that the primary autosave and all three sidecar paths are absent.
- `docs/WEB_EDITION_MASTER_SPEC.md` now documents Missions 001–004 and the process-restart/cleanup acceptance requirement.
- `web-edition/README.md` now describes four playable provisional mission slices and corrects the road-closure limitation.
- `docs/OWNERSHIP_AND_ASSET_REGISTER.md` records the original procedural Sapphire Coast Cafe counter and delivery interaction. No externally sourced model or texture was added.

### Exact validation evidence
- Web CI [run 46131072944 — PASS](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46131072944), on exact head `bdcbd809075b382db33083f376fa8ba177f35a18`.
- Security Audit [run 46131072933 — PASS](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46131072933), on the same exact head; Gitleaks found no leaked secrets.
- **63 GDScript regression tests passed** with runtime-error detection. Godot 4.7 import, JSON/research-helper validation, WebAssembly export, required HTML/JS/WASM/PCK checks and CI-only probe exclusion passed.
- Chromium served the game from `127.0.0.1`; the 1280×720 WebGL 2 canvas initialized, WASD/right-mouse/map input arrived, and no runtime errors or external requests were observed.
- The live game restored selected player, mission, vehicle, inventory, NPC and world state after a same-origin page reload and after Chromium was fully closed and relaunched with the same persistent profile.
- The process-restart probe confirmed that cleanup reported success and that the autosave, backup, temporary and recovery files were absent. The separate IndexedDB-unavailable test remained readable only within the active page session and made no durable-storage claim.
- Web CI removed the temporary export and ZIP after measurement. Its artifact list was empty. The separate security workflow retained only its 6,772-byte Gitleaks SARIF report; no Web export or game ZIP was uploaded.

### Exact measurements from Web CI run 46131072944
| Measurement | Bytes | Decimal MB | MiB |
|---|---:|---:|---:|
| Tracked `web-edition/` source | 338,843 | 0.339 | 0.323 |
| Deduplicated unique source content | 338,843 | 0.339 | 0.323 |
| Uncompressed Web export | 40,026,200 | 40.026 | 38.172 |
| Compressed Web ZIP | 10,313,996 | 10.314 | 9.836 |

- Tracked Web source files: **143**; unique content blobs: **143**; temporary export files: **8**.
- ZIP reproducibility: **TESTED** — two archives from the same run had identical hashes.
- ZIP SHA-256: `2fca994a9db84830e6c895ca8916654f0826f10945b84ff14c8236d01f37bbc8`.
- The 4 GB unique-content target is **NOT REACHED**. The export includes the Godot Web runtime and game pack; it is not 40 MB of unique authored assets.

### Current system status
| System | Status | Evidence / limit |
|---|---|---|
| Godot 4.7 import, WebAssembly export and required-file checks | **TESTED** | Web CI #46130730568 |
| Chromium WebGL 2 and keyboard/mouse input | **TESTED** | 1280×720 localhost; no runtime errors/external requests |
| Missions 001–004 | **TESTED — first playable passes** | Four provisional slices; campaign is not complete |
| Mission 004 vehicle delivery | **TESTED — first playable pass** | Real fruit-basket purchase, reachable GPS route, driven-sedan arrival, counter delivery and one-time $200 reward |
| Harbor Market transaction system | **TESTED — first playable pass** | Bounded stock, wallet/inventory mutation, protected mission items and delivery consumption |
| Chromium page-reload persistence | **TESTED — selected fields** | Same origin and persistent browser context |
| Chromium process-restart persistence | **TESTED — selected fields** | New Chromium process with the same persistent profile |
| Save-slot primary/sidecar cleanup | **TESTED** | Primary, `.bak`, `.tmp`, `.recover` absent after cleanup; repeat deletion correctly reports false |
| IndexedDB-unavailable fallback | **TESTED — controlled simulation** | Session-only readback or explicit save failure; no durable claim |
| Four regions, buildings and interiors | **PARTIALLY IMPLEMENTED** | Connected blockout and one prototype market interior, not finished world art |
| World map and road GPS | **PARTIALLY IMPLEMENTED** | Eight reachable POIs and prototype street graph; not a complete city network |
| Leo/Claire/Mia/Nora presentation | **PARTIALLY IMPLEMENTED** | Placeholder models; final rigs, facial animation and acting absent |
| Vehicles | **PARTIALLY IMPLEMENTED** | One playable sedan; other classes, final handling and audio incomplete |
| Traffic, pedestrians and police | **PARTIALLY IMPLEMENTED** | Services and regression tests exist; complete live simulation is not established |
| Arabic voice acting and regional environmental audio | **PLANNED / NOT IMPLEMENTED** | No recorded Arabic voice performance is claimed |
| Full campaign, fail/retry and cinematics | **PLANNED** | Only four provisional mission slices are playable |
| 4 GB unique Web content | **NOT REACHED** | Exact measurements above; no filler or duplicate files counted |

### Remaining limits and next technical increment
The browser process-restart test uses one persistent Chromium profile; it does not prove private-browsing, quota-exhaustion, enterprise-policy, fresh-profile or Firefox/Safari behavior. The four missions remain provisional and text-only; Mission 004 has no fail/retry timer or cinematic branch. Human visual review and full-game acceptance remain incomplete.

Next: create Mission 005 with a distinct gameplay loop rather than another shop delivery, including activation, objectives, fail/retry, one-time reward, live save/reload and a real world location. Continue expanding original world assets and roads without reusing the legacy project.


---

## Authoritative Web development update — 2026-11-29 — PR #123 Mission 005 signal relay route

### Repository and review state
- Repository: `dzdfast-art/GTA-GHIBLI`.
- Current `main`: `e302ff023955d6019fbdb7df68ecbeb56eee7c9b`. No main-branch edit, merge, PR approval, close, retarget, repository setting change or public deployment was performed in this run.
- The original clean-start branch `web/standalone-from-empty-2026-11-22` remains at `9cdcec813aa874532e9c4c5d3113f967a9a0a26a`. PR #35 was already merged on 2026-11-22; it was not merged in this run.
- Current new review: [PR #123](https://github.com/dzdfast-art/GTA-GHIBLI/pull/123), Draft/open/unmerged, branch `feature/web-mission-005-signal-route-20261129`, stacked on PR #118's head `7b5e63037997ec750080815480d7df7008614bc8`. Functional implementation head tested below: `518b31ae2cd084dc14af1a39af4b95bf115ee953`.
- PR #122, which removes the legacy public Web preview/Pages workflow, is still Draft/open. It has not been merged; therefore its protection change is not yet active on `main`. The repository was not deployed by this run.
- PR #123 changes ten files: Web mission/gameplay scripts, Web tests, Mission 005 JSON, Web CI JSON validation, Web master spec/status, Web README and original asset register. No legacy B1–B16 files, Android/APK code or old game assets were used.

### What changed
- Added **Mission 005 — إشارات الطريق**, a distinct exploration and infrastructure-repair loop rather than another shop delivery.
- Nora starts the mission with a saved 180-second reserve. The player must activate three collision-backed physical relay cabinets in strict order: Marsa Al-Noor lighthouse, Pine Highlands and Amber Valley, then return to Nora.
- Each cabinet is an original procedural 3D interactable with a collision shape, visible status lamp and floating label. Each cabinet is within 3.6 world units of its existing GPS marker; all three marker destinations are reachable on the current road graph.
- The mission state machine rejects out-of-order relay activations. Timeout enters failed stage 18, records the last checkpoint, pays no reward and routes the player to Nora. Nora restarts the sequence with a fresh 180-second reserve.
- Retry resets Mission 005 objective progress without erasing earlier mission progress. Successful completion settles $350 and two respect points once only.
- Mission stage, remaining timer, failed checkpoint, objective progress, prerequisite state and reward ledger are included in the live-game save flow.
- Added `web-edition/data/missions/mission_005.json`; Web CI validates it as JSON.
- Updated `docs/WEB_EDITION_MASTER_SPEC.md`, `web-edition/README.md` and `docs/OWNERSHIP_AND_ASSET_REGISTER.md` to describe the new first playable pass and its original procedural props.

### Exact validation evidence on implementation head `518b31ae2cd084dc14af1a39af4b95bf115ee953`
- Web CI [run 46252582170 — PASS](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46252582170).
- Security Audit [run 46252585791 — PASS](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46252585791); Gitleaks found no leaked secrets.
- **63 GDScript regression tests passed** with runtime-error detection. The game-root integration regression specifically verified: Mission 005 activation and GPS target changes; timeout after the first relay; no reward on failure; Nora retry; objective reset; ordered lighthouse → Pine → Amber relay activation; return to Nora; one-time $350 reward; and restoration of Mission 005 stage and the $1,550 game-root wallet in a new mission-manager instance.
- The world-foundation regression verified all three relay nodes, cabinet collision shapes, status lamps, proximity to existing GPS markers and road-route reachability.
- Godot 4.7 import, JSON and research-helper validation, WebAssembly export and required HTML/JavaScript/WASM/PCK checks passed.
- Chromium localhost smoke passed: WebGL 2 canvas initialized at 1280×720, WASD/right-mouse/map-key input arrived, and no browser runtime errors or external network requests were observed.
- The live-game save probe restored player, mission, vehicle, inventory, NPC and world state after same-origin page reload and after Chromium process close/relaunch with the same persistent profile.
- The IndexedDB-unavailable simulation kept the session-only save readable in the active page and made no durable-storage claim.
- Web CI removed the temporary export and ZIP after measurement. [Run 46252582170 has no retained Actions artifacts](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46252582170).

### Exact measurements from Web CI run 46252582170
| Measurement | Bytes | Decimal MB | MiB |
|---|---:|---:|---:|
| Tracked Web source files | 144 files | — | — |
| Tracked source bytes | 361,345 | 0.361 | 0.344 |
| Deduplicated unique source content | 361,345 | 0.361 | 0.344 |
| Uncompressed Web export | 40,035,456 | 40.035 | 38.181 |
| Compressed Web ZIP | 10,321,161 | 10.321 | 9.843 |

- Web export files: **8**.
- ZIP reproducibility: **TESTED** — the two archives built in the same CI run had identical hashes.
- ZIP SHA-256: `afb6b2d7bba32ea1b12256773651649815d82ce891ad3cf8b25f96bf33d459ae`.
- The temporary export and ZIP were deleted after measurement; no Web artifact was retained.
- The long-term 4 GB genuine unique-content target is **NOT REACHED**. The export includes Godot's Web runtime and current game pack; it is not all authored art or audio.

### System status after Mission 005
| System | Status | Evidence / limit |
|---|---|---|
| Godot 4.7 import, WebAssembly export and required-file validation | **TESTED** | Web CI #46252582170 |
| Chromium WebGL 2, keyboard/mouse and localhost runtime | **TESTED** | 1280×720 smoke; no runtime errors/external requests |
| Missions 001–004 | **TESTED — first playable passes** | Original provisional mission slices; full campaign not complete |
| Mission 005 timed relay route | **TESTED — first playable pass** | Three physical relays, ordered objectives, timeout, failure, retry, GPS updates, one-time reward and game-root integration |
| Mission 005 persistence | **TESTED — selected mission state** | Stage, timer, failed checkpoint, objectives and reward ledger included in versioned live save; manager restoration verified |
| World map and road GPS | **PARTIALLY IMPLEMENTED** | Eight existing POIs and connected prototype street grid; not a complete city road network |
| Four regions, terrain, buildings and interiors | **PARTIALLY IMPLEMENTED** | Connected blockout; relay props are original procedural objects; final terrain, building art and interior coverage remain incomplete |
| Leo/Claire/Mia/Nora presentation | **PARTIALLY IMPLEMENTED** | Placeholder models; final rigs, facial animation and acting absent |
| Vehicles | **PARTIALLY IMPLEMENTED** | One playable sedan and tested vehicle services; additional classes and final handling/audio incomplete |
| Pedestrian, traffic and police simulation | **PARTIALLY IMPLEMENTED** | Individual services and regression tests exist; complete live simulation is not established |
| Arabic voice acting and regional environmental audio | **PLANNED / NOT IMPLEMENTED** | Dialogue remains text-only; no recorded voice performance is claimed |
| Full campaign, cinematics and final story | **PLANNED** | Five provisional first-pass mission slices; not the complete campaign |
| Firefox/Safari and private-browsing/quota-exhaustion behavior | **NOT VERIFIED** | Chromium only; controlled IndexedDB-unavailable simulation is not full private-mode acceptance |
| 4 GB unique Web content | **NOT REACHED** | Exact measurements above; no filler or duplicated files counted |

### Remaining limits and next technical increment
Mission 005 is a first playable pass, not a finished story chapter: it uses procedural relay props, text-only dialogue, no cutscene and no Arabic voice acting. Its timer/failure/retry behavior is covered by Godot regression and game-root tests; human visual review of all three relay placements and full player-session acceptance remain unverified. The four regions, character art, building interiors, traffic simulation, other vehicle classes, combat depth, audio and the wider campaign remain incomplete.

Next: expand the physical relay stations into a reusable world-interaction/repair system with visible per-station powered state after save/reload, then add the next campaign chapter only after its world location, objectives, fail/success conditions and persistence are testable. Continue using original local assets and keep the Web export ephemeral.


---

## Authoritative Web update — 2026-11-29 — reusable repair-station persistence (PR #124; CI verification pending)

### Repository state
- Main before this change: e302ff023955d6019fbdb7df68ecbeb56eee7c9b. No direct main edit or merge was made.
- PR #35 was already merged on 2026-11-22; this run did not merge it. The clean-start branch is historical, not the current stacked development head.
- Base implementation: PR #123 Mission 005 head d079178cbae201aac20fb4b331008369105ee546, Draft/open/unmerged.
- New candidate: PR #124, branch feature/web-repair-station-persistence-20261129, stacked directly on PR #123. It remains Draft/open/unmerged.
- All game code and tests are in web-edition/**. Only Web-specific browser CI probes and Web documentation/provenance files are changed outside that directory.

### Change summary
- Added GhibliWorldRepairRegistry with stable station IDs, validated offline/powered/damaged states, deterministic snapshots, strict restore validation and reset support.
- Registered the three physical Mission 005 relay cabinets and added visible state labels and state-colored emissive lamps.
- Mission 005 ordered activation powers each cabinet. Timeout emits a typed failure signal and resets all three stations to OFFLINE; retry resets them; completion retains POWERED.
- Added world_repairs to the live-game autosave. Older saves without that field derive a safe state from Mission 005 stage.
- Added a dedicated registry test, live game-root assertions, mission-failure signal assertion, and browser save-probe coverage for page reload and process restart.

### Validation at this snapshot
- The first push CI run 46255826946 failed in game_root_runtime_systems_test.gd because the test still expected 52 runtime services and 58 health checks after adding the new registry. Godot import and JSON validation passed; the failure was a stale test expectation, not a GDScript parse failure.
- Corrected expectations are included in the current PR head; the next CI run must pass before this increment is considered tested.
- Security Audit run 46255871338 passed. Web CI run 46255871351 is in progress.
- Browser probes remain bound to 127.0.0.1 and assert no external requests or browser runtime errors. Web export remains temporary and is deleted after measurement; no Web artifact is uploaded.

### System status
| System | Status | Limit |
|---|---|---|
| Reusable repair registry | IMPLEMENTED — CI pending | Three registered signal stations only |
| Relay lamp and label state | IMPLEMENTED — CI pending | Procedural meshes/materials, not final art |
| Mission 005 failure/retry/completion state transitions | IMPLEMENTED — CI pending | First three signal stations |
| Repair-state autosave and legacy fallback | IMPLEMENTED — CI pending | Registered station state only |
| Chromium reload/process restart verification | IMPLEMENTED — CI pending | Chromium persistent profile; Firefox/Safari/private mode NOT VERIFIED |
| 4 GB unique Web content | NOT REACHED | No filler or duplicate files counted |

Next: build another original repairable world object or mission chapter only when its location, interaction, state transitions, failure/success behavior and save/reload tests are present. Continue replacing blockout art with original, licensed assets.


---

## Authoritative Web update — 2026-12-01 — vehicle damage and Harbor Auto Service (PR #125; verified)

### Repository and branch state
- Main remained at `e302ff023955d6019fbdb7df68ecbeb56eee7c9b`; this run did not write to main.
- PR #125: https://github.com/dzdfast-art/GTA-GHIBLI/pull/125 — Draft/open/unmerged. Branch `feature/web-harbor-vehicle-service-20261130`, latest verified head `064504a628a70576541a0df7fc7ee8f16ad6dd40`, stacked on PR #124 head `f9bc57098628fa55ce727e3b69866520c99d9b56`.
- PR #35 was already merged on 2026-11-22 before this run; this run did not merge it. The original clean-start branch is now a historical branch at `9cdcec813aa874532e9c4c5d3113f967a9a0a26a`.
- Gameplay changes remain under `web-edition/**`; the only non-game change in this increment is the Web CI test-isolation step.

### Change summary
- Connected the validated vehicle damage model to the actual starter sedan. Collision impacts reduce durability; zero durability disables propulsion; damage snapshots are validated and restored.
- Included the sedan damage snapshot in the live-game autosave beside its transform and active-vehicle state.
- Added the original procedural Harbor Auto Service bay, road-connected POI and in-world service terminal.
- Repair requires the player to be on foot and the entire sedan footprint to fit inside the marked bay with 0.1 m edge clearance. The implementation projects the sedan's declared 1.0 m half-width and 1.9 m half-length through its yaw. PR #126 adds integration regressions for 90-degree parking and 45-degree diagonal boundary acceptance/rejection.
- Repair costs $2 per missing durability point. Insufficient funds do not mutate the vehicle, a fully repaired car is not charged again, and a failed wallet settlement restores the previous damage snapshot.
- Added live-world coverage for successful repair, repeated service, insufficient funds, a vehicle near but outside the bay edge, a vehicle outside the bay and service rejection while the player is driving.
- Isolated each headless GDScript test's `HOME` and XDG data/config/cache roots. This prevents one test's `user://` autosave from changing another test's initial world state; the Mission/vehicle tests now run independently rather than depending on test order.
- No new external model, texture, audio or third-party asset was introduced. The garage is generated from original Godot primitive meshes/materials and remains listed in the asset register.

### Validation on the exact head SHA above
- Godot 4.7 stable import: **PASS**.
- Project/mission/cast JSON and research helper validation: **PASS**.
- GDScript regression suite: **66 tests PASS**, with runtime-error detection enabled.
- Web export: **PASS**; index.html, JavaScript, WebAssembly and PCK were present; CI-only save-probe content was excluded from the normal game PCK.
- Chromium 140.0.7339.16 on localhost: **PASS**; WebGL 2 canvas initialized at 1280×720; WASD, right-mouse drag and M input events were delivered; no external requests or browser runtime errors.
- Live-game persistence: **PASS** for same-origin page reload and separate Chromium process restart using the same persistent profile. The selected player, mission, vehicle condition/transform, inventory, NPC and world state were restored.
- IndexedDB-unavailable test: **PASS**; the game remained playable in the active page session, Godot reported non-persistent `user://`, and the HUD made no durable-save claim.
- Temporary autosave cleanup: **PASS**; primary, backup, temporary and recovery paths were verified absent after the browser tests.
- Web CI PR run [46617613777](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46617613777): **PASS** on head `064504a628a70576541a0df7fc7ee8f16ad6dd40`. Earlier push run [46616957102](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46616957102): **PASS**. Security Audit [46617613771](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46617613771): **PASS**.
- The Web CI run uploaded **no Web artifact**. The temporary export and ZIP were removed by the cleanup step. The separate security workflow retained its SARIF diagnostic report; it is not a game build or Web download.

### Exact content measurements
- Tracked `web-edition/` source: **149 files**, **401,811 bytes** total.
- Unique tracked file contents: **149**, **401,811 bytes** (**0.383 MiB**). No duplicate file contents were excluded.
- Temporary Web export: **8 files**, **40,051,840 bytes** (**40.052 MB / 38.196 MiB**).
- Deterministic compressed Web ZIP: **10,336,881 bytes** (**10.337 MB / 9.858 MiB**).
- ZIP SHA-256: `078ed784e03de5fd35ac8ce80ce4ca03838195df28805bffa3f0b05b0832d52c`.
- Reproducibility check: **PASS**; two archives created in the same CI run had identical hashes.
- The long-term 4 GB unique-content goal remains **NOT REACHED**. These measurements include only tracked Web source and the temporary Web export; they do not count APKs, Git internals, caches or public artifacts.

### System status after PR #125
| System | Status | Evidence / limit |
|---|---|---|
| Sedan collision damage and disabled state | **TESTED** | Impact threshold, damage scaling, repair, validated snapshots and live sedan condition |
| Harbor Auto Service interaction | **TESTED** | On-foot use, full vehicle-footprint bay bounds, $2/durability settlement, insufficient funds, no-charge repeat and out-of-bay rejection |
| Vehicle condition save/restore | **TESTED — selected state** | Browser page reload and same-profile process restart restore sedan damage and transform |
| Vehicle classes | **PARTIALLY IMPLEMENTED** | One starter sedan; future classes still require complete physics, handling, collision, controls, entry/exit, camera and sound |
| Four-region world, roads and interiors | **PARTIALLY IMPLEMENTED** | Small connected prototype grid and eight POIs; final terrain, bridges, streaming, complete road network and most interiors remain open |
| Chromium WebGL 2 delivery | **TESTED** | Localhost only; Firefox/Safari remain **NOT VERIFIED** |
| 4 GB unique Web content | **NOT REACHED** | Exact measurements above; no filler or duplicate files counted |

### Remaining limits and next technical increment
The workshop is a first service pass for the starter sedan, not a general multi-vehicle service network. The world still uses blockout geometry and a small road graph; final authored buildings/interiors, terrain transitions, streaming, finished character rigs, full campaign, complete traffic/police behavior, combat depth, additional vehicle classes, original audio and expressive Arabic voice acting remain incomplete. Human visual review and Firefox/Safari acceptance remain **NOT VERIFIED**.

Next: expand the actual Harbor City street/building footprint and a collision-backed enterable interior using original geometry, then connect that location to the road graph and map. Do not add another vehicle class until its handling, collision, entry/exit, camera and audio contracts have measurable regression coverage.


---

## Follow-up — yaw-aware Harbor Auto Service parking regression — 2026-12-01 (PR #126; tested)

### Branch and scope
- PR #126: https://github.com/dzdfast-art/GTA-GHIBLI/pull/126 — Draft/open/unmerged.
- Branch: `feature/web-service-rotated-parking-20261201`.
- Code/test head validated by CI: `a18e14a86446c3eccce2a71fdd8c677bed931a52`.
- Base: PR #125 branch head `064504a628a70576541a0df7fc7ee8f16ad6dd40`; PR #126 is stacked and must not be merged independently.
- No game-logic change: this increment tests the existing yaw-projected vehicle footprint calculation in the live Harbor Auto Service flow.
- The asset register's literal `\\n` formatting defect was corrected. No external asset was added.

### Regression behavior
- A sedan rotated 90 degrees at the bay center is accepted.
- At 45 degrees, a sedan offset 3.0 m toward the bay side is rejected because its projected footprint crosses the required clearance boundary; the service call leaves both durability and wallet unchanged.
- At 45 degrees, the nearby 2.8 m offset is accepted; the live terminal repairs the sedan and charges the expected $30.
- The test then re-damages the vehicle and confirms the existing off-bay and in-vehicle service rejections still work.
- README now explicitly describes diagonal parking as part of the full-footprint rule.

### Validation on the exact tested code head
- Godot 4.7 stable import: **PASS**.
- Project JSON, research registry and Python helper validation: **PASS**.
- All **66 GDScript regression tests PASS**, with runtime-error detection enabled; the updated live-world `vehicle_service_test.gd` is included.
- WebAssembly export and HTML/JavaScript/WASM/PCK presence checks: **PASS**; CI-only save probe was excluded from the normal PCK.
- Chromium WebGL 2 smoke on localhost: **PASS**, 1280×720; WASD, right-mouse drag and map-key events delivered; no external requests or browser runtime errors.
- Same-origin page reload, Chromium process restart using the same persistent profile, and controlled IndexedDB-unavailable behavior: **PASS**.
- Web CI push [46619173297](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46619173297): **PASS**.
- Web CI pull request [46619319756](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46619319756): **PASS**.
- Security Audit [46619319853](https://github.com/dzdfast-art/GTA-GHIBLI/actions/runs/46619319853): **PASS**.
- The Web CI artifact list is empty. Temporary export and ZIP were removed by the cleanup step. The security workflow produced only its Gitleaks SARIF diagnostic report, not a game build.

### Exact measurements from PR run 46619319756
- Tracked Web source: **149 files**, **403,124 bytes**; unique contents: **149**, **403,124 bytes** (**0.384 MiB**).
- Temporary Web export: **8 files**, **40,051,840 bytes** (**38.196 MiB**).
- Compressed Web ZIP: **10,336,880 bytes** (**10.337 MB / 9.858 MiB**).
- ZIP SHA-256: `dbf007455a6a4dfcdf7055fba01d4427048717cce8a498067e38e7b8a2698881`.
- Reproducibility check within the CI run: **PASS**.
- The 4 GB unique-content target remains **NOT REACHED**.

### System status and limits
- Yaw-aware Harbor Auto Service footprint check: **TESTED** for the current starter sedan and the specified 90°/45° cases.
- General multi-vehicle service support: **PLANNED**; only the starter sedan has a validated service footprint and repair integration.
- Final authored garage art, additional vehicle classes, vehicle audio, complete world/interior expansion and full-game acceptance remain **NOT VERIFIED / PLANNED** as applicable.
- This is targeted regression coverage, not manual visual review or full-game acceptance.
