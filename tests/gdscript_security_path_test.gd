extends SceneTree

## Regression tests for GDScript resource and save-path guards.
const MIRA_SCRIPT = preload("res://scripts/characters/mira_npc.gd")
const WORLD_NPC_SCRIPT = preload("res://scripts/characters/world_npc_actor.gd")
const NPC_BRAIN_SCRIPT = preload("res://scripts/systems/npc_brain.gd")
const SIDE_ACTIVITY_SCRIPT = preload("res://scripts/world/side_activity_director.gd")

var _failed := false


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var mira := Node3D.new()
	mira.set_script(MIRA_SCRIPT)
	_expect(bool(mira.call("_is_approved_local_voice_path", "res://assets/audio/dialogue/ar/test.ogg")),
		"Mira should accept an approved local voice resource.")
	_expect(not bool(mira.call("_is_approved_local_voice_path", "res://assets/../secret.ogg")),
		"Mira must reject a traversal resource path.")
	_expect(not bool(mira.call("_is_approved_local_voice_path", "res://audio/characters/test.ogg")),
		"Mira must reject resources outside its allowed directory.")

	var npc := Node3D.new()
	npc.set_script(WORLD_NPC_SCRIPT)
	npc.set("character_id", "safe_npc_01")
	_expect(str(npc.call("_cache_path", "line_01")) == "user://voice_cache/safe_npc_01_line_01.mp3",
		"NPC cache path should be generated inside the dedicated user cache.")
	_expect(str(npc.call("_cache_path", "../escape")) == "",
		"NPC cache path must reject traversal identifiers.")
	_expect(bool(npc.call("_is_safe_voice_cache_path", "user://voice_cache/npc_line.mp3")),
		"NPC cache validator should accept the expected cache path.")
	_expect(not bool(npc.call("_is_safe_voice_cache_path", "user://voice_cache/../../escape.mp3")),
		"NPC cache validator must reject traversal.")
	_expect(bool(npc.call("_is_approved_local_voice_path", "res://audio/characters/test.ogg")),
		"NPC should accept an approved local character voice.")
	_expect(not bool(npc.call("_is_approved_local_voice_path", "res://audio/other/test.ogg")),
		"NPC must reject audio outside its allowed directory.")

	var brain := Node.new()
	brain.set_script(NPC_BRAIN_SCRIPT)
	brain.set("persistence_id", "safe_npc_01")
	_expect(str(brain.call("_relationship_save_path")) == "user://npc_relationships/safe_npc_01.json",
		"NPC relationship path should preserve numeric suffixes and stay inside its dedicated user directory.")
	brain.set("persistence_id", "npc-2026-12")
	_expect(str(brain.call("_relationship_save_path")) == "user://npc_relationships/npc-2026-12.json",
		"NPC relationship path should preserve digits and hyphens.")
	brain.set("persistence_id", "../escape")
	_expect(str(brain.call("_relationship_save_path")) == "",
		"NPC relationship path must reject traversal identifiers.")
	brain.set("persistence_id", "a".repeat(65))
	_expect(str(brain.call("_relationship_save_path")) == "",
		"NPC relationship path must reject oversized identifiers.")

	var activities := CanvasLayer.new()
	activities.set_script(SIDE_ACTIVITY_SCRIPT)
	_expect(bool(activities.call("_is_safe_progress_save_path", "user://side_activity_test.json")),
		"Side-activity saves should accept a simple user:// JSON file.")
	_expect(not bool(activities.call("_is_safe_progress_save_path", "user://../outside.json")),
		"Side-activity saves must reject traversal.")
	_expect(not bool(activities.call("_is_safe_progress_save_path", "user://folder/outside.json")),
		"Side-activity saves must reject nested paths.")
	_expect(not bool(activities.call("_is_safe_progress_save_path", "res://side_activity.json")),
		"Side-activity saves must reject project-resource destinations.")

	mira.free()
	npc.free()
	brain.free()
	activities.free()
	if _failed:
		quit(1)
		return
	print("PASS: GDScript security path regression tests.")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
