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

	if not _test_joystick_touch_ownership(joystick, center, touch_id + 10):
		_fail("A second finger interfered with the active joystick touch.")
		return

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

	if not _test_camera_touch_ownership(camera, viewport_size, camera_touch_id + 10):
		_fail("A secondary finger interfered with the active camera-look touch.")
		return

	camera.call("_apply_look", Vector2(0.0, -10000.0))
	var upper_pitch_limit := deg_to_rad(float(camera.get("look_up_limit_degrees")))
	if float(camera.get("_camera_pitch")) > upper_pitch_limit + 0.0001:
		_fail("Camera pitch exceeded its configured upward limit.")
		return
	camera.call("_apply_look", Vector2(0.0, 10000.0))
	var lower_pitch_limit := -deg_to_rad(float(camera.get("look_down_limit_degrees")))
	if float(camera.get("_camera_pitch")) < lower_pitch_limit - 0.0001:
		_fail("Camera pitch exceeded its configured downward limit.")
		return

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


func _test_joystick_touch_ownership(joystick: Control, center: Vector2, touch_id: int) -> bool:
	var primary_start := InputEventScreenTouch.new()
	primary_start.index = touch_id
	primary_start.pressed = true
	primary_start.position = center
	joystick.call("_input", primary_start)

	var primary_drag := InputEventScreenDrag.new()
	primary_drag.index = touch_id
	primary_drag.position = center + Vector2(55.0, 0.0)
	primary_drag.relative = Vector2(55.0, 0.0)
	joystick.call("_input", primary_drag)
	if not Input.is_action_pressed(&"ui_right"):
		return false

	var secondary_start := InputEventScreenTouch.new()
	secondary_start.index = touch_id + 1
	secondary_start.pressed = true
	secondary_start.position = center
	joystick.call("_input", secondary_start)
	var secondary_drag := InputEventScreenDrag.new()
	secondary_drag.index = touch_id + 1
	secondary_drag.position = center + Vector2(-55.0, 0.0)
	secondary_drag.relative = Vector2(-55.0, 0.0)
	joystick.call("_input", secondary_drag)
	if not Input.is_action_pressed(&"ui_right") or Input.is_action_pressed(&"ui_left"):
		return false

	var secondary_release := InputEventScreenTouch.new()
	secondary_release.index = touch_id + 1
	secondary_release.pressed = false
	secondary_release.position = secondary_drag.position
	joystick.call("_input", secondary_release)
	if not Input.is_action_pressed(&"ui_right"):
		return false

	var primary_release := InputEventScreenTouch.new()
	primary_release.index = touch_id
	primary_release.pressed = false
	primary_release.position = primary_drag.position
	joystick.call("_input", primary_release)
	for action in JOYSTICK_ACTIONS:
		if Input.is_action_pressed(action):
			return false
	return true


func _test_camera_touch_ownership(camera: Node3D, viewport_size: Vector2, touch_id: int) -> bool:
	var position := Vector2(viewport_size.x * 0.82, viewport_size.y * 0.5)
	var primary_start := InputEventScreenTouch.new()
	primary_start.index = touch_id
	primary_start.pressed = true
	primary_start.position = position
	camera.call("_unhandled_input", primary_start)
	if int(camera.get("_active_touch_index")) != touch_id:
		return false

	var yaw_before_secondary := float(camera.get("_camera_yaw"))
	var secondary_start := InputEventScreenTouch.new()
	secondary_start.index = touch_id + 1
	secondary_start.pressed = true
	secondary_start.position = Vector2(viewport_size.x * 0.90, viewport_size.y * 0.5)
	camera.call("_unhandled_input", secondary_start)
	var secondary_drag := InputEventScreenDrag.new()
	secondary_drag.index = touch_id + 1
	secondary_drag.position = secondary_start.position + Vector2(40.0, 0.0)
	secondary_drag.relative = Vector2(40.0, 0.0)
	camera.call("_unhandled_input", secondary_drag)
	if not is_equal_approx(float(camera.get("_camera_yaw")), yaw_before_secondary):
		return false
	if int(camera.get("_active_touch_index")) != touch_id:
		return false

	var secondary_release := InputEventScreenTouch.new()
	secondary_release.index = touch_id + 1
	secondary_release.pressed = false
	secondary_release.position = secondary_drag.position
	camera.call("_unhandled_input", secondary_release)
	if int(camera.get("_active_touch_index")) != touch_id:
		return false

	var primary_drag := InputEventScreenDrag.new()
	primary_drag.index = touch_id
	primary_drag.position = position + Vector2(24.0, 0.0)
	primary_drag.relative = Vector2(24.0, 0.0)
	camera.call("_unhandled_input", primary_drag)
	if is_equal_approx(float(camera.get("_camera_yaw")), yaw_before_secondary):
		return false

	var primary_release := InputEventScreenTouch.new()
	primary_release.index = touch_id
	primary_release.pressed = false
	primary_release.position = primary_drag.position
	camera.call("_unhandled_input", primary_release)
	return int(camera.get("_active_touch_index")) == -1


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
