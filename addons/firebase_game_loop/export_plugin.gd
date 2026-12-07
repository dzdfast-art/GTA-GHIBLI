@tool
extends EditorPlugin

var _export_plugin: EditorExportPlugin


func _enter_tree() -> void:
	_export_plugin = FirebaseGameLoopExportPlugin.new()
	add_export_plugin(_export_plugin)


func _exit_tree() -> void:
	if _export_plugin != null:
		remove_export_plugin(_export_plugin)
		_export_plugin = null


class FirebaseGameLoopExportPlugin extends EditorExportPlugin:
	const EXPORT_PLUGIN_ID := "GTA-GHIBLI.FirebaseGameLoop"
	const TEST_LOOP_ACTION := "com.google.intent.action.TEST_LOOP"
	const TEST_LOOP_MIME_TYPE := "application/javascript"
	const TEST_LOOP_COUNT := 1

	func _get_name() -> String:
		return EXPORT_PLUGIN_ID

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_manifest_activity_element_contents(
		platform: EditorExportPlatform,
		_debug: bool
	) -> String:
		if not platform is EditorExportPlatformAndroid:
			return ""
		print("FIREBASE_GAME_LOOP_MANIFEST_ACTIVITY=Android")
		return """
		<intent-filter>
			<action android:name="com.google.intent.action.TEST_LOOP" />
			<category android:name="android.intent.category.DEFAULT" />
			<data android:mimeType="application/javascript" />
		</intent-filter>
		"""

	func _get_android_manifest_application_element_contents(
		platform: EditorExportPlatform,
		_debug: bool
	) -> String:
		if not platform is EditorExportPlatformAndroid:
			return ""
		print("FIREBASE_GAME_LOOP_MANIFEST_METADATA=Android")
		return """
		<meta-data
			android:name="com.google.test.loops"
			android:value="1" />
		"""

	func _export_begin(
		_features: PackedStringArray,
		_is_debug: bool,
		_path: String,
		_flags: int
	) -> void:
		if not get_export_platform() is EditorExportPlatformAndroid:
			push_error("Firebase Game Loop export hook ran on a non-Android platform.")
			return
		print("FIREBASE_GAME_LOOP_EXPORT_PLATFORM=Android")
