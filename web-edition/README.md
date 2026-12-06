# GTA GHIBLI — Fresh Web Edition

This is a **new, independent Godot 4.7 project** rooted in this directory. It is not copied from the older project/prototype files in the repository. It currently contains only original source written for this clean Web foundation; no legacy scenes, scripts, imported assets or add-ons are referenced.

## Current target

- Godot 4.7.
- WebAssembly export, single-threaded.
- Compatibility renderer / WebGL 2.
- Modern desktop and mobile browsers with WebAssembly and WebGL 2.
- Desktop keyboard/mouse controls plus responsive mobile-browser touch controls.
- Browser-only delivery; no Android APK or physical Infinix test is required.
- No paid APIs, subscription, cloud gaming, hosted game backend, cloud save, ads or analytics dependency.

## Run locally

Open this directory as a project in Godot 4.7, then run the main scene.

Controls:
- **W / A / S / D** — walk and steer.
- **Shift** — sprint.
- **Space** — jump.
- **E** — interact / enter or exit the starter sedan.
- **Right mouse button + drag** — orbit the third-person camera.
- **Mouse wheel** — zoom camera.
- **M** — open or close the map overlay.
- **Ctrl** — brake the starter sedan.

For a Web export, select the `Web` preset and export to `build/web/index.html`. Serve the exported folder from a local HTTP server/localhost or a secure HTTPS origin; do not launch it through `file://`. A local server only serves files on the player's device and is not a cloud game server.

### Offline play target

The finished delivery must be installable as a PWA and cache its complete game files on the first successful load. After that first cache step, single-player gameplay must work with the device disconnected from the internet. Keep the original exported package as a local backup because browsers may clear service-worker caches. Godot Web exports are multi-file web applications and require a valid HTTP(S)/localhost origin; they cannot be assumed to run by opening the ZIP or HTML directly from arbitrary file storage. Offline/PWA behavior is **not yet verified** in the current foundation until the CI offline-reload test passes.

## Current playable foundation

- Four named region blockouts connected by one continuous ground strip and a main road corridor.
- Provisional Marsa Al-Noor lighthouse landmark in Harbor City.
- Original temporary placeholder representations for Leo, Claire, Mia and Nora.
- A first text-only mission with two interactive stages, a $250 reward and a local save file.
- A first functional sedan with basic acceleration, steering, reverse and braking.
- Basic HUD, region label and a preliminary map overlay.

## Important limitations

The region geometry and character/vehicle models are blockout placeholders, not finished art. This milestone does not yet contain the full open world, a complete road/GPS network, detailed interiors, a final rig/animation set, weapon combat, traffic/police simulation, all vehicle classes, a complete mission campaign, weather, original music or verified Arabic voice performances. Those requirements are tracked in `../docs/WEB_EDITION_MASTER_SPEC.md` and `../docs/WEB_EDITION_STATUS.md`.

CI is only a developer verification environment. It runs browser checks against a localhost server, does not host the playable game, and must not retain or publish the exported game as a cloud artifact. The game runtime itself must make zero external network requests.
