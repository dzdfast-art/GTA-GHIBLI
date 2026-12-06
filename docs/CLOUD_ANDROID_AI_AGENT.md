# Cloud Android AI Agent QA

## Purpose
Build current-branch ARM64 and x86_64 Android debug APKs from the same source revision. Install the x86_64 APK on a disposable GitHub-hosted Android emulator. Primary gameplay PASS/FAIL decisions are made by deterministic ADB actions plus in-game Godot telemetry; Gemini is supplemental.

This does not connect to, control, or test the owner's physical phone.

## Renderer and Android export
The base and mobile rendering methods are both explicitly `gl_compatibility`. This project targets low-end Android hardware and uses OpenGL ES rather than the Vulkan Mobile renderer. The game logs `RenderingServer.get_current_rendering_method()` at runtime, and deterministic QA requires the effective Android renderer to be `gl_compatibility`. Godot 4.7's Android exporter adds Vulkan hardware feature declarations when the mobile rendering method is Mobile/Forward+ and the Android driver is Vulkan; the workflow checks both current-branch APK manifests and fails if a Vulkan feature appears.

The build installs Android Build-Tools 35.0.1 and removes preinstalled Build-Tools 37.0.0 because the previous Godot export selected 37.0.0 and failed while parsing the exported manifest's `android:required` attribute. The current workflow uses a stable, explicitly checked toolchain for export and auditing.

## APK identity
The workflow first verifies the original ARM64 reference release:
- Package: `org.gtaghibli.game`
- Size: `250768178` bytes
- SHA-256: `87b29d90e464da970ac390e487374a2dc107a7ac59b0424ccbadf9810d201b6c`

It then builds fresh ARM64 and x86_64 APKs from `feat/cloud-ai-android-agent`. Both builds must pass archive, package, native architecture, permission, and renderer-manifest checks. The x86_64 build is installed in the cloud emulator.

The new ARM64 branch QA APK does not replace the original release automatically.

## Source fixes
- Cinematic overlay controls ignore mouse input; cinematic touch input is captured and marked handled.
- Cinematic camera tweens are canceled before a new shot or finish. The gameplay camera's original local transform and parenting mode are restored when the intro ends.
- The third-person camera pivot is top-level, follows the player after physics, and maintains world-space yaw/pitch independently of player facing.
- Debug builds emit actual player input/world-position, camera yaw/pitch, and joystick center/viewport telemetry.
- The virtual joystick converts every touch/drag/mouse event with Godot's `make_input_local(event)` API before hit-testing and vector calculation. This avoids mixing physical screenshot pixels with viewport-local Control coordinates under aspect-ratio letterboxing or canvas transforms.
- Debug joystick traces record the raw Android touch at the game root, original screen position, converted local position, hit-test, joystick vector, and resulting `ui_up/down/left/right` action states. Failure reports retain these traces to distinguish Android event delivery from joystick hit-testing and player movement.

## Tests
- `tests/test_cloud_android_agent.py`: coordinate scaling, telemetry parsing, gesture zones, verified movement, camera rotation, and strict success rules.
- `tests/test_cloud_android_deterministic_qa.py`: Android accessibility-dialog detection, viewport-to-screen transforms with horizontal and vertical letterboxing, screenshot dimensions, renderer telemetry, and world-direction calculations.
- `tests/mobile_controls_regression_test.gd` exercises the joystick through `make_input_local` using viewport-generated touch events and verifies actual action activation and player displacement.
- `tests/cinematic_touch_regression_test.gd`: touch can advance every intro line; player physics and the original camera transform are restored.
- `tests/mobile_controls_regression_test.gd`: UP, DOWN, LEFT, RIGHT joystick activation and displacement, release behavior, camera follow, camera isolation while walking, and camera look.
- `tools/cloud_android_deterministic_qa.py`: real ADB touch actions on a cloud emulator plus Godot runtime telemetry.

## Deterministic PASS requirements
The deterministic report is authoritative:
- The Android full-screen prompt is dismissed only using its visible accessibility bounds, followed by a check that it has disappeared.
- The intro must emit `GTA_GHIBLI_CINEMATIC_FINISHED` after all lines are advanced and player controls are restored.
- Gameplay visibility is checked with a saved screenshot's central rendered region.
- Each joystick direction requires the swipe to start at the measured on-screen joystick center, the game to emit the matching input vector, and the player to move at least 0.06 world units along the expected camera-relative direction.
- Each direction also requires the joystick to return to neutral after release.
- Camera PASS requires a swipe starting in the far-right 28% capture zone and a logged world-space yaw or pitch change.
- Stability requires the Android process to remain alive through testing.
- Workflow PASS requires all report categories (system notice, effective renderer, intro, world visible, four directions, camera, and stability) to pass. Missing evidence or an infrastructure error fails the run.
- Gemini's own claims cannot override the deterministic result.

## Build and evidence
The workflow verifies the official Godot 4.7 editor checksum and Android Debug export template, installs Java 17 and Android SDK tools, imports current-branch resources, runs Python and Godot regression tests, exports both Android architectures, checks APK manifests and libraries, then tests the x86_64 APK on a matching x86_64 emulator.

Artifacts include screenshots, deterministic and Gemini reports, logcat, APK manifest/permissions, sizes, SHA-256 values, and installable branch APKs. Artifacts are retained for 14 days. A green job must be corroborated by report and screenshots.

## Limitations
Cloud emulator results do not prove performance or touch behavior on a physical Infinix SMART 8. Sequential gestures are tested; simultaneous multi-touch is not. No `main` changes, PR creation, or merge are part of this workflow.
