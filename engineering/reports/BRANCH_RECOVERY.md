# Web-first recovery and validation record

Date: 2026-12-15

## Acceptance scope

GTA-GHIBLI is being validated as a browser-first game. Android APK exports, Android emulators, and physical-phone testing are not acceptance requirements and are intentionally excluded from this remediation branch.

## Verified baseline before this remediation

- Godot project import and validation passed.
- Four isolated heavy runtime tests passed.
- Root Web export rendered a 1280x720 WebGL 2 canvas with 18,624 draw calls, 249 sampled colors, and 532 sampled pixels different from the corner.
- Root Web mobile viewport measured 360x806 with no page-level horizontal overflow.
- Standalone Web Edition foundation test passed for player movement, vehicle use, missions, minimap and world entities.
- The previous standalone Web Edition browser smoke test covered keyboard/mouse events and rendering, but did not test touch. Its player controller did not implement touchscreen movement or touch-camera input.

## Remediation added in this branch

- Add a visible virtual joystick and action buttons to the standalone Web Edition on touch-capable browsers.
- Support player movement in all four directions via actual Input actions.
- Support touch camera look from the right side of the viewport.
- Keep camera world yaw and pitch independent of the player body's facing rotation.
- Add an automated Godot runtime regression test for actual player travel in all four directions, camera look in four axes, and jump-button press/release.
- Extend Chromium smoke coverage to a touch-enabled context, deliver joystick/camera gestures, and check the 360x806 mobile page layout.
- Remove the Android APK/emulator workflow from this branch.

## Recovery/provenance limitations

The requested historical commit 965e8dd430700da216d533a7d903d8faf01c765d was not found in GitHub. Its SHA string alone cannot recreate the original Git object. The exact external Genspark 70-file archive was not accessible to this execution environment; the original file tree is therefore not claimed as restored.

## Safety

All modifications are confined to the isolated recovery branch and Draft PR #159. The main branch is not modified, no merge is performed, and no public Vercel deployment or production setting is changed.
