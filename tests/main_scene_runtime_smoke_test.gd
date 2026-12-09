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

	root.add_child(game)
	for _frame in range(8):
		await process_frame

	var player := game.get_node_or_null("Player") as CharacterBody3D
	var camera := game.get_node_or_null("Player/CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if player == null or camera == null or not player.is_inside_tree() or not camera.is_inside_tree():
		push_error("FAIL: main.tscn did not initialize the player and third-person camera in the scene tree.")
		game.free()
		await process_frame
		await process_frame
		quit(1)
		return

	print("PASS: main.tscn instantiated, player and camera initialized, and scene ran for eight frames.")
	game.free()
	for _frame in range(4):
		await process_frame
	quit(0)
