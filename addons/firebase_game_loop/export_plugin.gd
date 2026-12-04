@tool
extends EditorExportPlugin

const GAME_LOOP_FEATURE := "qa_android_game_loop"

var _game_loop_qa_enabled := false


func _get_name() -> String:
	return "GTA GHIBLI Firebase Game Loop QA"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform != null and platform.get_name().to_lower() == "android"


func _export_begin(features: PackedStringArray, is_debug: bool, export_path: String, _flags: int) -> void:
	_game_loop_qa_enabled = features.has(GAME_LOOP_FEATURE)
	print("GTA_GHIBLI_GAME_LOOP_EXPORT_FEATURES=", features)
	print("GTA_GHIBLI_GAME_LOOP_EXPORT_ENABLED=", _game_loop_qa_enabled,
		" debug=", is_debug, " path=", export_path)


func _get_android_manifest_application_element_contents(_platform, debug: bool) -> String:
	print("GTA_GHIBLI_GAME_LOOP_MANIFEST_HOOK enabled=", _game_loop_qa_enabled,
		" debug=", debug)
	if not _game_loop_qa_enabled or not debug:
		return ""

	# Keep Godot's normal launcher alias and non-exported GodotApp unchanged.
	# Test Lab reaches the same GodotApp through this QA-only exported alias.
	return """
		<activity-alias
			android:name=".GodotGameLoop"
			android:targetActivity=".GodotApp"
			android:exported="true">
			<intent-filter>
				<action android:name="com.google.intent.action.TEST_LOOP" />
				<category android:name="android.intent.category.DEFAULT" />
				<data android:mimeType="application/javascript" />
			</intent-filter>
		</activity-alias>
		<meta-data
			android:name="com.google.test.loops"
			android:value="2" />
		<meta-data
			android:name="com.google.test.loops.player_experience"
			android:value="1" />
		<meta-data
			android:name="com.google.test.loops.performance"
			android:value="2" />
	"""


func _export_end() -> void:
	_game_loop_qa_enabled = false
