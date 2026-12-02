# GTA GHIBLI — Fresh Web Edition

This is a **new, independent Godot 4.7 project** rooted in this directory. It is not copied from the older project/prototype files in the repository. It currently contains only original source written for this clean Web foundation; no legacy scenes, scripts, imported assets or add-ons are referenced.

## Current target

- Godot 4.7.
- WebAssembly export, single-threaded.
- Compatibility renderer / WebGL 2.
- Modern desktop browser with WebAssembly and WebGL 2.
- Keyboard and mouse controls; no phone, APK or physical-device test is required for this delivery.

## Run locally

Open this directory as a project in Godot 4.7, then run the main scene.

Controls:
- **W / A / S / D** — walk and steer.
- **Shift** — sprint.
- **Space** — jump.
- **E** — interact / enter or exit the starter sedan.
- **Right mouse button + drag** — orbit the third-person camera.
- **Mouse wheel** — zoom camera.
- **M** — open or close the interactive world map.
- **Map** — click a point-of-interest marker to set a waypoint; use the mouse wheel to zoom and right-drag to pan.
- **Ctrl** — brake the starter sedan.

For a Web export, select the `Web` preset and export to `build/web/index.html`. Serve the exported folder over HTTP(S); do not launch it through `file://`.

## Current playable foundation

- Four named region blockouts connected by one continuous ground strip, a main east-west arterial, and a connected grid of north-south streets and cross streets in the four regions.
- Provisional Marsa Al-Noor lighthouse landmark in Harbor City.
- Original temporary placeholder representations for Leo, Claire, Mia and Nora.
- Five linked original provisional mission slices: Mission 001 (Claire → Nora, $250), Mission 002 (Nora → Harbor Market noticeboard → Nora, $300), Mission 003 (buy water at Harbor Market → deliver to Claire, $150), Mission 004 (buy a fruit basket → follow a reachable road GPS route in the starter sedan → deliver it at Sapphire Coast Cafe, $200), and Mission 005 (synchronize physical signal relays at Marsa Al-Noor, Pine Highlands and Amber Valley in order, then return to Nora for $350). Mission 003–004 use real shop transactions; Mission 005 uses three collision-backed in-world relay cabinets, existing reachable GPS markers, a saved 180-second reserve, ordered activation, timeout failure and a restart-from-Nora retry. A reusable world-repair registry records each cabinet as OFFLINE, POWERED or DAMAGED; visible lamp and label states are stored in the live autosave and restored after browser reload.
- A first functional sedan with basic acceleration, steering, reverse and braking. Collision impacts reduce a validated durability state, severe damage disables propulsion, and the live condition is included in autosaves.
- A Harbor Auto Service vehicle bay plus a separate walk-in reception interior with floor/wall collision, a doorway, entry/exit interactions, a physical reception desk, parts rack and service terminal. Enter on foot, park the sedan so its entire yaw-projected footprint fits inside the marked bay with clearance from every edge, then use E at the terminal inside reception; repair cost is based on missing durability, insufficient funds leave the car untouched, and repeat service does not charge for a fully repaired vehicle.
- An enterable Harbor Market room with floor/wall collision, entry and exit interactions, a visible counter and a clickable buy/sell panel. The procedural catalog contains bottled water, fruit baskets and first-aid kits; purchases change wallet, stock and player inventory, while sales return half the listed price.
- Gameplay HUD, region label, live minimap and interactive world map with nine original points of interest, including Claire Bennett, the Harbor Market mission noticeboard and Harbor Auto Service. A starter road graph connects the main corridor to these locations; A* produces a road-following route and route distance for the HUD, full map and minimap. The HUD also shows the next left/right turn and its remaining distance when a turn exists on the current route. A route-progress evaluator projects the player onto the current route polyline, calculates remaining road distance and cross-track distance, and detects arrival inside a configurable radius; arrival guidance and a one-time arrival notification are wired into the game root. The route planner supports one-way edges, runtime edge closures, and junction turn restrictions (`no` and `only`) keyed by the incoming road, junction node, and permitted/prohibited outgoing road. Its A* search state includes the incoming edge so a route cannot evade a turn restriction by revisiting a junction from a different approach; it chooses legal open detours where possible and reports unreachable routes otherwise.

## Important limitations

The four opening missions are provisional story proposals with text-only dialogue; they are not the complete campaign and do not include Arabic voice acting. Mission 004 has a tested vehicle-arrival checkpoint and one-time delivery reward, but no fail/retry timer or cinematic branch. The region geometry and character/vehicle models are blockout placeholders, not finished art. The A* GPS graph now includes a small connected street grid and nine short access spurs to the registered points of interest; it is still a prototype rather than a complete city road network. The authored in-world road network is still small: the route planner supports one-way edges, runtime closures and turn restrictions in graph-level tests, but full-scale roadworks and dynamic closure events have not yet been authored across the city. Closing the only corridor/access edge can still make some destinations unreachable. Pedestrian-only paths, lane guidance, step-by-step instructions for every segment and voice prompts remain unimplemented. Turn restrictions are currently graph-level rules and are not yet authored for a fully expanded in-world street grid. The nearest-node snap is bounded; destinations outside that bound are reported as unreachable. This milestone contains two procedural blockout interiors (Harbor Market and Harbor Auto Service reception), but does not yet contain the full open world, a complete road/GPS network, detailed interiors across the other buildings, a final rig/animation set, weapon combat, traffic/police simulation, all vehicle classes, a complete mission campaign, weather, original music or verified Arabic voice performances. Those requirements are tracked in `../docs/WEB_EDITION_MASTER_SPEC.md` and `../docs/WEB_EDITION_STATUS.md`.

CI exports the Web build, records its exact size and SHA-256 in the job log, then deletes the temporary build directory. It does not upload or retain a downloadable Actions artifact.
