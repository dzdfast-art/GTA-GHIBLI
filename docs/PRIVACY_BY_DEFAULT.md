# GTA GHIBLI — Privacy by Default

**Product decision:** GTA GHIBLI does not need access to a player's personal photos, videos, messages, contacts, microphone, camera, or general file storage to play the game. These are not game features and must not be added as background collection.

## Binding development rules

1. Do not request Android permissions for camera, microphone/audio recording, photos/media, broad or legacy storage, contacts, location, SMS, call logs, or phone state.
2. Do not scan, index, upload, back up, or inspect the player's personal files or media.
3. Do not add background file watchers or automatic device discovery.
4. Do not access the camera or microphone. If a genuinely necessary future feature is proposed, it must be optional, clearly explained, user-initiated, and separately reviewed before implementation.
5. Keep saves in the app's private Godot user-data directory (for example, `user://`). Do not export saves or diagnostics without the player's explicit action.
6. Do not add analytics, advertising SDKs, telemetry, or third-party plugins that collect personal/device data without a separately reviewed privacy decision and clear disclosure.
7. Never put personal files, credentials, signing keys, or private tokens in the public GitHub repository.
8. Any future import feature must use Android's system document picker / Storage Access Framework so the player selects the exact file. No broad media-library permission and no automatic folder scan.

## Current project status

- The checked-in `project.godot` contains no Android permission declarations.
- There is currently no checked-in Android export preset or custom Android manifest.
- A CI privacy audit checks the repository-side project/export/manifest configuration for sensitive permission declarations.
- This source-level check is not proof about a future APK. Godot export templates and Android plugins can contribute permissions during packaging.

## Optional external voice provider

Remote voice downloads are a separate, player-controlled feature:

- External voice downloads are **disabled by default**.
- The player must enable **Allow external voice downloads** in the in-game Settings page before the game may request remote voice audio.
- When enabled, the game requests the selected voice file over HTTPS from `resource2.heygen.ai`. The provider can receive the player's IP address and ordinary network/request metadata.
- The game does not use the microphone for this feature and does not send photos, contacts, messages, or microphone recordings to the voice provider.
- Existing packaged/local dialogue audio and already-cached audio remain usable when remote downloads are disabled.
- The player can turn the setting off again at any time. The preference is stored locally in `user://gta_ghibli_settings.cfg`.

The in-game Settings page displays this disclosure in Arabic and English beside the opt-in control. The preference is checked by both voice-download clients immediately before any remote HTTP request.

### Provider privacy review

HeyGen's published Privacy Policy (last updated 2026-10-15) applies to its Services, including APIs, and says automatically collected usage data may include device type, operating system, unique device identifier, IP address, approximate location based on IP, timestamps, browser type and interaction data. The policy says data is retained as long as needed for service purposes and describes a 60-day disaster-recovery backup period after account/data deletion requests. This general policy does **not** state an exact retention period or processing details specifically for the public voice asset endpoint at resource2.heygen.ai; that endpoint's separate handling has not been independently confirmed. See https://www.heygen.com/privacy.

The in-game disclosure therefore makes the known network boundary clear without claiming that the provider receives no metadata or that its storage period is known. The game's implementation sends the selected voice URL request; it does not intentionally attach player photos, contacts, messages, or microphone recordings.

## Mandatory release gate for Android

Before sharing any APK/AAB:
- Inspect the **merged manifest inside the actual build** (including permissions added by Godot and every plugin).
- Confirm it contains no camera, record-audio, photo/video/media, broad storage, contacts, location, SMS, call-log, or phone-state permissions.
- Review every third-party Android plugin and its manifest.
- Install on a test device and verify Android Settings → Apps → GTA GHIBLI → Permissions shows no unnecessary permissions.
- If an unexpected permission appears, stop release and remove its source before distributing the build.

## Honest limitation

This policy and CI check reduce the risk of accidental permission requests. They do not prove that a future third-party plugin or exported build is safe; every release must pass the merged-manifest review. The game does not have permission to inspect a phone merely because it is installed.
