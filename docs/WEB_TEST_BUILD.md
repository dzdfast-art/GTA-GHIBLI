# GTA GHIBLI Web test build

This is a browser export of the existing Godot prototype. It is a testing build, not a finished game and not a replacement for the Android export.

## What the build does

- Uses Godot 4.7 and the separate `Web Preview` export preset.
- Keeps both Android presets unchanged.
- Exports HTML5/WebAssembly with thread support disabled, so ordinary static hosting does not need cross-origin-isolation headers.
- Runs on desktop browsers with keyboard/mouse and on supported mobile browsers with touch controls.
- Uploads a downloadable `GTA-GHIBLI-Web-Preview` artifact for pull requests and workflow runs.

## Publish the browser link

Before the first publication, open the repository's **Settings → Pages** and set **Build and deployment → Source** to **GitHub Actions**.

Then merge the Web preview pull request into `main`. The `GTA GHIBLI Web preview` workflow builds the project and publishes it to GitHub Pages. The deployment job reports the exact public URL.

Expected URL format:

`https://dzdfast-art.github.io/GTA-GHIBLI/`

The URL is only valid after GitHub Pages has been enabled and the deployment job succeeds.

## Current prototype limits

The current repository describes an early gameplay prototype. The Web build is intended to inspect the existing village, player movement, camera, interaction prompt, starter car/bicycle and prototype mission systems. It does not turn placeholder models or unfinished systems into production content.

A successful export confirms that Godot generated the browser package. A successful Pages deployment confirms hosting. Actual gameplay still needs runtime browser testing, including movement, camera, vehicles, controls, audio, and mobile performance. The web build is not proof of Android touch or device performance.
