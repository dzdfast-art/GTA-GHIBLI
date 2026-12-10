extends SceneTree

## Headless test for a complete optional side activity.
const DIRECTOR_SCRIPT = preload("res://scripts/world/side_activity_director.gd")
const WALLET_SCRIPT = preload("res://scripts/systems/player_wallet.gd")
const SAVE_PATH := "user://gta_ghibli_side_activities_test.json"

var _world: Node3D
var _director: CanvasLayer


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	_clear_progress_save()
	_world = Node3D.new()
	_world.name = "SideActivityTestWorld"
	root.add_child(_world)
	var player := CharacterBody3D.new()
	player.name = "SideActivityTestPlayer"
	_world.add_child(player)
	var wallet := Node.new()
	wallet.name = "PlayerWallet"
	wallet.set_script(WALLET_SCRIPT)
	wallet.set("persistence_enabled", false)
	wallet.set("initial_balance", 100)
	player.add_child(wallet)
	_director = DIRECTOR_SCRIPT.new() as CanvasLayer
	_director.set("progress_save_path", SAVE_PATH)
	root.add_child(_director)
	_director._world_root = _world
	_director.setup(player)
	_director._ensure_world_content()

	player.global_position = Vector3(-14.0, 0.0, -12.0)
	_director._physics_process(0.0)
	if not _director._accept_button.visible:
		_fail("The nearby lost-delivery activity was not offered.")
		return

	_director._on_accept_pressed()
	if _director._active_id != "lost_delivery" or _director._target_nodes.size() != 1:
		_fail("Accepting the lost-delivery activity did not create its objective.")
		return

	player.global_position = _director._target_nodes[0].global_position
	_director._physics_process(0.0)
	if _director._targets_found != 1:
		_fail("Collecting the lost package did not complete the pickup objective.")
		return

	player.global_position = Vector3(-14.0, 0.0, -12.0)
	_director._physics_process(0.0)
	if not _director._completed_ids.has("lost_delivery") or _director._total_rewards != 80:
		_fail("Returning the package did not save the activity and reward.")
		return
	if int(wallet.call("get_balance")) != 180:
		_fail("Side activity reward was not transferred to the player wallet.")
		return
	if not FileAccess.file_exists(SAVE_PATH):
		_fail("Completed side activity progress was not written to the save file.")
		return

	print("PASS: Side activity offer, pickup, return, persistent save and reward.")
	await _finish(0)


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	call_deferred("_finish", 1)


func _clear_progress_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var absolute_path := ProjectSettings.globalize_path(SAVE_PATH)
		DirAccess.remove_absolute(absolute_path)


func _finish(exit_code: int) -> void:
	if is_instance_valid(_director):
		_director.free()
	_director = null
	if is_instance_valid(_world):
		_world.free()
	_world = null
	_clear_progress_save()
	await process_frame
	await process_frame
	quit(exit_code)
