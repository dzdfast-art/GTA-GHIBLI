extends SceneTree

## Regression matrix for all four mobile joystick directions and all four touch-camera axes.
## Runs headless with the real MobileControls and Player scenes.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const MOBILE_CONTROLS_SCRIPT = preload("res://scripts/ui/mobile_controls.gd")
const JOYSTICK_ACTIONS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := Node3D.new()
	world.name = "RegressionWorld"
	root.add_child(world)

	var player := PLAYER_SCENE.instantiate() as CharacterBody3D
	if player == null:
		_fail("Player scene could not be instantiated.")
		return
	world.add_child(player)

	var controls := MOBILE_CONTROLS_SCRIPT.new() as CanvasLayer
	if controls == null:
		_fail("Mobile controls could not be instantiated.")
		return
	world.add_child(controls)

	await process_frame
	await process_frame

	var joystick := controls.get_node_or_null("HUD/MovementJoystick") as Control
	if joystick == null:
		_fail("Movement joystick is missing from the actual mobile HUD.")
		return
	if joystick.size.x < 100.0 or joystick.size.y < 100.0:
		_fail("Movement joystick did not receive a usable layout size.")
		return

	var center: Vector2 = joystick.get_global_transform_with_canvas() * (joystick.size * 0.5)
	var cases := [
		{"name": "up", "offset": Vector2(0.0, -55.0), "expected": &"ui_up", "opposite": &"ui_down", "other": [&"ui_left", &"ui_right"]},
		{"name": "down", "offset": Vector2(0.0, 55.0), "expected": &"ui_down", "opposite": &"ui_up", "other": [&"ui_left", &"ui_right"]},
		{"name": "left", "offset": Vector2(-55.0, 0.0), "expected": &"ui_left", "opposite": &"ui_right", "other": [&"ui_up", &"ui_down"]},
		{"name": "right", "offset": Vector2(55.0, 0.0), "expected": &"ui_right", "opposite": &"ui_left", "other": [&"ui_up", &"ui_down"]},
	]

	var touch_id := 100
	for entry in cases:
		if not _test_joystick_direction(joystick, center, entry["offset"], entry["expected"], entry["opposite"], entry["other"], touch_id):
			_fail("Joystick direction test failed: " + str(entry["name"]))
			return
		touch_id += 1

	var camera := player.get_node_or_null("CameraPivot") as Node3D
	if camera == null:
		_fail("Player CameraPivot is missing.")
		return

	var viewport_size: Vector2 = root.get_viewport().get_visible_rect().size
	var camera_cases := [
		{"name": "left", "delta": Vector2(-24.0, 0.0), "field": "_camera_yaw", "sign": 1},
		{"name": "right", "delta": Vector2(24.0, 0.0), "field": "_camera_yaw", "sign": -1},
		{"name": "up", "delta": Vector2(0.0, -24.0), "field": "_camera_pitch", "sign": 1},
		{"name": "down", "delta": Vector2(0.0, 24.0), "field": "_camera_pitch", "sign": -1},
	]
	var camera_touch_id := 200
	for entry in camera_cases:
		if not _test_camera_direction(camera, viewport_size, entry["delta"], entry["field"], int(entry["sign"]), camera_touch_id):
			_fail("Touch camera direction test failed: " + str(entry["name"]))
			return
		camera_touch_id += 1

	var stored_world_yaw := camera.global_rotation.y
	player.rotation.y += PI * 0.5
	camera.call("_process", 0.016)
	if absf(wrapf(camera.global_rotation.y - stored_world_yaw, -PI, PI)) > 0.0001:
		_fail("Rotating the player body changed the camera world-space yaw.")
		return

	print("PASS: joystick up/down/left/right each press only their intended action and release cleanly.")
	print("PASS: touch camera left/right/up/down changes yaw/pitch with the expected sign.")
	print("PASS: player body rotation does not drag camera world-space yaw.")
	quit(0)


func _test_joystick_direction(
		joystick: Control,
		center: Vector2,
		offset: Vector2,
		expected_action: StringName,
		opposite_action: StringName,
		orthogonal_actions: Array,
		touch_id: int
) -> bool:
	var start := InputEventScreenTouch.new()
	start.index = touch_id
	start.pressed = true
	start.position = center
	joystick.call("_input", start)

	var drag := InputEventScreenDrag.new()
	drag.index = touch_id
	drag.position = center + offset
	drag.relative = offset
	joystick.call("_input", drag)

	var expected_pressed := Input.is_action_pressed(expected_action)
	var opposite_pressed := Input.is_action_pressed(opposite_action)
	var orthogonal_pressed := false
	for action in orthogonal_actions:
		orthogonal_pressed = orthogonal_pressed or Input.is_action_pressed(action)

	var release := InputEventScreenTouch.new()
	release.index = touch_id
	release.pressed = false
	release.position = drag.position
	joystick.call("_input", release)

	var stuck_action := false
	for action in JOYSTICK_ACTIONS:
		stuck_action = stuck_action or Input.is_action_pressed(action)
	return expected_pressed and not opposite_pressed and not orthogonal_pressed and not stuck_action


func _test_camera_direction(
		camera: Node3D,
		viewport_size: Vector2,
		delta: Vector2,
		field: String,
		expected_sign: int,
		touch_id: int
) -> bool:
	var touch := InputEventScreenTouch.new()
	touch.index = touch_id
	touch.pressed = true
	touch.position = Vector2(viewport_size.x * 0.82, viewport_size.y * 0.5)
	camera.call("_unhandled_input", touch)

	var yaw_before := float(camera.get("_camera_yaw"))
	var pitch_before := float(camera.get("_camera_pitch"))

	var drag := InputEventScreenDrag.new()
	drag.index = touch_id
	drag.position = touch.position + delta
	drag.relative = delta
	camera.call("_unhandled_input", drag)

	var yaw_after := float(camera.get("_camera_yaw"))
	var pitch_after := float(camera.get("_camera_pitch"))
	var measured_delta := wrapf(yaw_after - yaw_before, -PI, PI) if field == "_camera_yaw" else pitch_after - pitch_before

	var release := InputEventScreenTouch.new()
	release.index = touch_id
	release.pressed = false
	release.position = drag.position
	camera.call("_unhandled_input", release)

	if measured_delta * float(expected_sign) <= 0.0001:
		return false
	if field == "_camera_yaw" and not is_equal_approx(pitch_after, pitch_before):
		return false
	if field == "_camera_pitch" and not is_equal_approx(yaw_after, yaw_before):
		return false
	return int(camera.get("_active_touch_index")) == -1


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
