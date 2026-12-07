# Firebase Game Loop export platform hook

This add-on currently implements the Android export-platform registration gate only.

- The editor wrapper registers an `EditorExportPlugin` instance.
- `_supports_platform()` accepts `EditorExportPlatformAndroid` by type.
- It deliberately does not call `platform.get_name()`; that method is not exposed by Godot's GDScript `EditorExportPlatform` API.
- The nested export plugin's `_get_name()` returns the plugin's own stable identifier. It is not a platform-name query.

This change fixes the export-platform detection error only. It does **not** yet add the Firebase Test Lab Activity, `TEST_LOOP` intent filter, JavaScript metadata, Firebase runtime bridge, or result-file writer. Those are separate Android Game Loop integration requirements and must not be considered complete from this add-on registration alone.

The add-on is enabled for the Godot editor in the project settings so Android exports load the hook.
