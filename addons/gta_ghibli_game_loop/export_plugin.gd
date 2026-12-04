@tool
extends EditorPlugin

const PLUGIN_NAME := "GtaGhibliGameLoop"
const DEBUG_AAR := "gta_ghibli_game_loop/bin/debug/game-loop-plugin-debug.aar"
const RELEASE_AAR := "gta_ghibli_game_loop/bin/release/game-loop-plugin-release.aar"

var _android_export_plugin: AndroidGameLoopExportPlugin

func _enter_tree() -> void:
	_android_export_plugin = AndroidGameLoopExportPlugin.new()
	add_export_plugin(_android_export_plugin)

func _exit_tree() -> void:
	if _android_export_plugin != null:
		remove_export_plugin(_android_export_plugin)
		_android_export_plugin = null

class AndroidGameLoopExportPlugin extends EditorExportPlugin:
	var _qa_game_loop_enabled := false

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _export_begin(features: PackedStringArray, is_debug: bool, path: String, flags: int) -> void:
		_qa_game_loop_enabled = features.has("qa_gameloop")

	func _export_end() -> void:
		_qa_game_loop_enabled = false

	func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		if not _qa_game_loop_enabled:
			return PackedStringArray()
		var aar_path := DEBUG_AAR if debug else RELEASE_AAR
		if not FileAccess.file_exists("res://addons/" + aar_path):
			push_error("GTA GHIBLI Game Loop AAR is missing: res://addons/" + aar_path)
			return PackedStringArray()
		return PackedStringArray([aar_path])

	func _get_name() -> String:
		return PLUGIN_NAME
