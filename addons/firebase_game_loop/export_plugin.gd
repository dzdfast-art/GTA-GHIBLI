@tool
extends EditorPlugin

var _export_plugin: FirebaseGameLoopExportPlugin


func _enter_tree() -> void:
	_export_plugin = FirebaseGameLoopExportPlugin.new()
	add_export_plugin(_export_plugin)


func _exit_tree() -> void:
	if _export_plugin != null:
		remove_export_plugin(_export_plugin)
		_export_plugin = null


class FirebaseGameLoopExportPlugin extends EditorExportPlugin:
	const EXPORT_PLUGIN_ID := "GTA-GHIBLI.FirebaseGameLoop"

	func _get_name() -> String:
		return EXPORT_PLUGIN_ID

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		# Do not call platform.get_name(): EditorExportPlatform does not expose
		# that method to GDScript. Use the concrete Godot 4 Android platform type.
		return platform is EditorExportPlatformAndroid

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
