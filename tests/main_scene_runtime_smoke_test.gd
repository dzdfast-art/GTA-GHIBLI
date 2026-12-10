extends SceneTree

const MAIN_SCENE: PackedScene = preload("res://main.tscn")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	# Use SceneTree's normal scene-change path so current_scene is assigned
	# by the engine as the scene enters the root, before child _ready() runs.
	var change_error := change_scene_to_packed(MAIN_SCENE)
	if change_error != OK:
		push_error("FAIL: change_scene_to_packed(main.tscn) returned error %d." % change_error)
		quit(1)
		return

	for _frame in range(12):
		await process_frame

	var game := current_scene as Node3D
	if game == null or not game.is_inside_tree():
		push_error("FAIL: main.tscn did not become the active scene.")
		await _finish(1)
		return

	var player := game.get_node_or_null("Player") as CharacterBody3D
	var camera := game.get_node_or_null("Player/CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if player == null or camera == null or not player.is_inside_tree() or not camera.is_inside_tree():
		push_error("FAIL: main.tscn did not initialize the player and third-person camera in the scene tree.")
		await _finish(1)
		return

	var side_activity_director := game.get_node_or_null("SideActivityDirector")
	if side_activity_director == null:
		push_error("FAIL: main.tscn did not initialize the side-activity director.")
		await _finish(1)
		return
	var start_nodes: Dictionary = side_activity_director.get("_start_nodes")
	if not bool(side_activity_director.get("_visuals_created")) or start_nodes.size() != 4:
		push_error("FAIL: main.tscn did not create all four side-activity world markers (created=%s, markers=%d)." % [
			str(side_activity_director.get("_visuals_created")),
			start_nodes.size()
		])
		await _finish(1)
		return

	print("PASS: main.tscn became current_scene, player and camera initialized, four side-activity markers created, and scene ran for twelve frames.")
	await _finish(0)


func _finish(exit_code: int) -> void:
	var game := current_scene
	current_scene = null
	if is_instance_valid(game):
		game.free()
	for _frame in range(4):
		await process_frame
	quit(exit_code)
