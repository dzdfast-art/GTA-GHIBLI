extends SceneTree

const MAIN_SCENE: PackedScene = preload("res://main.tscn")


func _initialize() -> void:
	call_deferred("_run_startup_test")
	call_deferred("_watchdog")


func _watchdog() -> void:
	await create_timer(60.0).timeout
	push_error("MAIN_STARTUP_REGRESSION_TIMEOUT: main.tscn did not initialize within 60 seconds.")
	quit(2)


func _run_startup_test() -> void:
	var main := MAIN_SCENE.instantiate() as Node3D
	if main == null:
		_fail("main.tscn did not instantiate as Node3D.")
		return
	root.add_child(main)
	await process_frame
	await process_frame

	for node_path in [
		"WorldEnvironment",
		"WillowVillage",
		"Player",
		"StarterCar",
		"StarterBicycle",
		"MobileControls",
		"MissionManager",
		"StoryCinematic",
	]:
		if main.get_node_or_null(node_path) == null:
			_fail("Main startup did not create required node: " + node_path)
			return

	var player := main.get_node("Player") as CharacterBody3D
	if player == null or not player.is_in_group("player"):
		_fail("Main startup did not register the player in the player group.")
		return

	var joystick := main.get_node_or_null("MobileControls/HUD/MovementJoystick") as Control
	if joystick == null or joystick.size.x < 100.0 or joystick.size.y < 100.0:
		_fail("Main startup did not create a laid-out virtual joystick.")
		return

	var camera := player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if camera == null or not is_instance_valid(camera):
		_fail("Main startup did not create the third-person camera.")
		return

	var camera_pivot := player.get_node("CameraPivot") as Node3D
	if not camera_pivot.is_set_as_top_level():
		_fail("Third-person camera pivot is not world-space independent.")
		return

	var terrain := main.get_node_or_null("TerrainExpansionRuntime")
	if terrain == null:
		_fail("Main startup did not create the terrain streaming controller.")
		return
	if int(terrain.call("get_tile_definition_count")) != 72:
		_fail("Terrain streaming must retain all 72 world tile definitions.")
		return
	if int(terrain.call("get_attached_count")) > 1 or int(terrain.call("get_pending_count")) > 1:
		_fail(
			"Terrain streaming requested too many chunks at village spawn: "
			+ "loaded=%d pending=%d"
			% [int(terrain.call("get_attached_count")), int(terrain.call("get_pending_count"))]
		)
		return
	if int(terrain.call("get_collision_count")) != 0:
		_fail("Terrain collision meshes must not be generated during initial startup.")
		return

	var cinematic := main.get_node("StoryCinematic")
	if not bool(cinematic.get("_active")):
		_fail("Opening cinematic did not activate during main startup.")
		return

	print(
		"MAIN_STARTUP_REGRESSION_PASS: world/player/vehicle/mobile-controls/joystick/camera/cinematic initialized."
	)
	quit(0)


func _fail(message: String) -> void:
	push_error("MAIN_STARTUP_REGRESSION_FAIL: " + message)
	quit(1)
