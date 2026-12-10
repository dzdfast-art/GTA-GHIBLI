extends SceneTree

const MAIN_SCENE: PackedScene = preload("res://main.tscn")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var game := MAIN_SCENE.instantiate() as Node3D
	if game == null:
		push_error("FAIL: main.tscn did not instantiate a Node3D root.")
		quit(1)
		return

	# Set current_scene before add_child(): child _ready() callbacks run
	# synchronously during add_child(), and depend on current_scene being ready.
	current_scene = game
	root.add_child(game)
	for _frame in range(8):
		await process_frame

	var player := game.get_node_or_null("Player") as CharacterBody3D
	var camera := game.get_node_or_null("Player/CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if player == null or camera == null or not player.is_inside_tree() or not camera.is_inside_tree():
		push_error("FAIL: main.tscn did not initialize the player and third-person camera in the scene tree.")
		await _finish(game, 1)
		return

	var side_activity_director := game.get_node_or_null("SideActivityDirector")
	if side_activity_director == null:
		push_error("FAIL: main.tscn did not initialize the side-activity director.")
		await _finish(game, 1)
		return
	var start_nodes: Dictionary = side_activity_director.get("_start_nodes")
	if not bool(side_activity_director.get("_visuals_created")) or start_nodes.size() != 4:
		push_error("FAIL: main.tscn did not create all four side-activity world markers (created=%s, markers=%d)." % [
			str(side_activity_director.get("_visuals_created")),
			start_nodes.size()
		])
		await _finish(game, 1)
		return

	print("PASS: main.tscn instantiated, player and camera initialized, four side-activity markers created, and scene ran for eight frames.")
	await _finish(game, 0)


func _finish(game: Node3D, exit_code: int) -> void:
	if is_instance_valid(game):
		game.free()
	current_scene = null
	for _frame in range(4):
		await process_frame
	quit(exit_code)
