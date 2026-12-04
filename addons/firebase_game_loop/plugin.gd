@tool
extends EditorPlugin

const EXPORT_PLUGIN_SCRIPT = preload("res://addons/firebase_game_loop/export_plugin.gd")

var _game_loop_export_plugin: EditorExportPlugin


func _enter_tree() -> void:
	_game_loop_export_plugin = EXPORT_PLUGIN_SCRIPT.new()
	add_export_plugin(_game_loop_export_plugin)


func _exit_tree() -> void:
	if _game_loop_export_plugin != null:
		remove_export_plugin(_game_loop_export_plugin)
		_game_loop_export_plugin = null
