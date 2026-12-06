extends SceneTree

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const CINEMATIC_DIRECTOR_SCRIPT = preload("res://scripts/missions/cinematic_director.gd")


func _initialize() -> void:
	call_deferred("_run_cinematic_touch_test")
	call_deferred("_watchdog")


func _watchdog() -> void:
	await create_timer(30.0).timeout
	push_error("CINEMATIC_TOUCH_REGRESSION_TIMEOUT: test did not finish in 30 seconds.")
	quit(2)


func _run_cinematic_touch_test() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var player := PLAYER_SCENE.instantiate() as CharacterBody3D
	player.name = "Player"
	player.add_to_group("player")
	player.position = Vector3(0.0, 0.95, 0.0)
	world.add_child(player)
	await process_frame

	var player_camera := player.get_node("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	var camera_was_top_level := player_camera.is_set_as_top_level()
	var camera_original_local_transform: Transform3D = player_camera.transform
	var director := CINEMATIC_DIRECTOR_SCRIPT.new() as CanvasLayer
	world.add_child(director)
	await process_frame

	var lines: Array = director.get("_lines")
	if lines.is_empty():
		_fail("Opening story lines were not loaded.")
		return
	for node_name in ["_top_bar", "_bottom_bar", "_chapter", "_title", "_subtitle", "_hint"]:
		var control := director.get(node_name) as Control
		if control == null:
			_fail("Cinematic UI control %s was not created." % node_name)
			return
		if control.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			_fail("Cinematic UI control %s can still consume touch input." % node_name)
			return

	if not bool(director.get("_active")):
		_fail("Opening cinematic did not start.")
		return
	if not player.is_physics_processing():
		_fail("Player physics must stay enabled while the opening cinematic is active.")
		return
	if not bool(player.call("is_movement_locked")):
		_fail("Opening cinematic did not lock player movement.")
		return
	player.call("set_mobile_movement_input", Vector2(0.0, -1.0))
	var movement_during_cinematic: Vector2 = player.call("get_mobile_movement_input")
	if not movement_during_cinematic.is_zero_approx():
		_fail("Player accepted joystick movement while the cinematic was active.")
		return
	var physics_ticks_before: int = int(player.call("get_physics_tick_count"))
	await physics_frame
	await physics_frame
	if int(player.call("get_physics_tick_count")) <= physics_ticks_before:
		_fail("Player physics callback stopped ticking during the cinematic.")
		return
	if not player_camera.is_set_as_top_level():
		_fail("Cinematic camera did not temporarily detach from the player.")

	for touch_number in range(lines.size()):
		var touch := InputEventScreenTouch.new()
		touch.index = 1
		touch.pressed = true
		touch.position = Vector2(
			root.get_viewport().get_visible_rect().size.x * 0.80,
			root.get_viewport().get_visible_rect().size.y * 0.95
		)
		director.call("_input", touch)
		print("CINEMATIC_TOUCH_STEP ", touch_number + 1)

	if bool(director.get("_active")):
		_fail("Touch skip did not finish all opening lines.")
		return
	if int(director.get("_index")) < lines.size():
		_fail("Cinematic did not advance through every story line.")
		return
	if not player.is_physics_processing():
		_fail("Finishing the intro did not keep player physics enabled.")
		return
	if bool(player.call("is_movement_locked")):
		_fail("Finishing the intro did not unlock player movement.")
		return
	var movement_after_cinematic: Vector2 = player.call("get_mobile_movement_input")
	if not movement_after_cinematic.is_zero_approx():
		_fail("Finishing the intro left a stale joystick vector active.")
		return
	if player_camera.is_set_as_top_level() != camera_was_top_level:
		_fail("Finishing the intro did not restore the camera parenting mode.")
		return
	if not player_camera.transform.is_equal_approx(camera_original_local_transform):
		_fail("Finishing the intro did not restore the camera's original local transform.")
		return

	print("CINEMATIC_TOUCH_REGRESSION_PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error("CINEMATIC_TOUCH_REGRESSION_FAIL: " + message)
	quit(1)
