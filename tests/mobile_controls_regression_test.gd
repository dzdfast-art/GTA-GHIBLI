extends SceneTree

## Operational regression coverage for all joystick/camera directions, multiple
## aspect ratios, input release, and a deliberately broken signal binding.
const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const MOBILE_CONTROLS_SCRIPT = preload("res://scripts/ui/mobile_controls.gd")
const SCREEN_SIZES: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(720, 1280),
	Vector2i(960, 540),
	Vector2i(540, 960),
]


func _initialize() -> void:
	call_deferred("_run_mobile_controls_test")


func _run_mobile_controls_test() -> void:
	var original_window_size: Vector2i = root.size
	var world := Node3D.new()
	world.name = "MobileControlsRegressionWorld"
	root.add_child(world)

	var floor_body := StaticBody3D.new()
	floor_body.name = "TestFloor"
	world.add_child(floor_body)
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(80.0, 1.0, 80.0)
	floor_collision.shape = floor_shape
	floor_collision.position.y = -0.5
	floor_body.add_child(floor_collision)

	var player := PLAYER_SCENE.instantiate() as CharacterBody3D
	player.name = "MobileControlsTestPlayer"
	player.position = Vector3(0.0, 0.95, 0.0)
	world.add_child(player)

	var controls: CanvasLayer = MOBILE_CONTROLS_SCRIPT.new() as CanvasLayer
	controls.name = "MobileControls"
	world.add_child(controls)
	await process_frame
	await process_frame

	var joystick := controls.get_node("HUD/MovementJoystick") as Control
	var camera_pivot := player.get_node("CameraPivot") as Node3D
	if joystick.size.x < 100.0 or joystick.size.y < 100.0:
		_fail("The virtual joystick did not receive a usable layout size.")
		return

	var joystick_directions: Array[Dictionary] = [
		{"label": "LEFT", "action": &"ui_left", "axis": "x", "sign": -1.0, "delta": Vector2(-55.0, 0.0)},
		{"label": "RIGHT", "action": &"ui_right", "axis": "x", "sign": 1.0, "delta": Vector2(55.0, 0.0)},
		{"label": "UP", "action": &"ui_up", "axis": "z", "sign": -1.0, "delta": Vector2(0.0, -55.0)},
		{"label": "DOWN", "action": &"ui_down", "axis": "z", "sign": 1.0, "delta": Vector2(0.0, 55.0)},
	]
	var camera_directions: Array[Dictionary] = [
		{"label": "LEFT", "axis": "yaw", "sign": 1.0, "delta": Vector2(-35.0, 0.0)},
		{"label": "RIGHT", "axis": "yaw", "sign": -1.0, "delta": Vector2(35.0, 0.0)},
		{"label": "UP", "axis": "pitch", "sign": 1.0, "delta": Vector2(0.0, -35.0)},
		{"label": "DOWN", "axis": "pitch", "sign": -1.0, "delta": Vector2(0.0, 35.0)},
	]

	var joystick_checks := 0
	var camera_checks := 0
	for size_index in range(SCREEN_SIZES.size()):
		var screen_size: Vector2i = SCREEN_SIZES[size_index]
		root.size = screen_size
		await process_frame
		await process_frame

		if joystick.size.x < 100.0 or joystick.size.y < 100.0:
			_fail("Joystick layout failed at viewport %dx%d." % [screen_size.x, screen_size.y])
			return
		var joystick_center: Vector2 = joystick.get_global_transform_with_canvas() * (joystick.size * 0.5)

		# Negative control: disconnect the real input bridge and prove that the
		# test detects a pressed finger which no longer reaches the InputMap.
		if size_index == 0:
			var input_bridge := Callable(controls, "_on_joystick_vector_changed")
			if not joystick.vector_changed.is_connected(input_bridge):
				_fail("Negative-control setup failed: joystick signal bridge was not connected.")
				return
			joystick.vector_changed.disconnect(input_bridge)
			var negative_touch := InputEventScreenTouch.new()
			negative_touch.index = 900
			negative_touch.pressed = true
			negative_touch.position = joystick_center
			joystick.call("_input", negative_touch)
			var negative_drag := InputEventScreenDrag.new()
			negative_drag.index = 900
			negative_drag.position = joystick_center + Vector2(0.0, -55.0)
			negative_drag.relative = Vector2(0.0, -55.0)
			joystick.call("_input", negative_drag)
			var detected_broken_binding := not Input.is_action_pressed(&"ui_up")
			var negative_release := InputEventScreenTouch.new()
			negative_release.index = 900
			negative_release.pressed = false
			negative_release.position = negative_drag.position
			joystick.call("_input", negative_release)
			joystick.vector_changed.connect(input_bridge)
			if not detected_broken_binding:
				_fail("Negative control did not detect the deliberately disconnected joystick signal.")
				return
			print("PASS: Negative control detected a deliberately disconnected joystick input binding.")

		for direction_index in range(joystick_directions.size()):
			var direction: Dictionary = joystick_directions[direction_index]
			var finger_id: int = 100 + size_index * 10 + direction_index
			var joystick_passed: bool = await _test_joystick_direction(
				joystick,
				player,
				joystick_center,
				direction["delta"],
				StringName(direction["action"]),
				str(direction["axis"]),
				float(direction["sign"]),
				finger_id
			)
			if not joystick_passed:
				_fail("Joystick %s direction failed at viewport %dx%d." % [
					str(direction["label"]), screen_size.x, screen_size.y
				])
				return
			joystick_checks += 1

		for direction_index in range(camera_directions.size()):
			var direction: Dictionary = camera_directions[direction_index]
			var finger_id: int = 600 + size_index * 10 + direction_index
			var camera_passed: bool = _test_camera_direction(
				camera_pivot,
				screen_size,
				direction["delta"],
				str(direction["axis"]),
				float(direction["sign"]),
				finger_id
			)
			if not camera_passed:
				_fail("Camera %s direction failed at viewport %dx%d." % [
					str(direction["label"]), screen_size.x, screen_size.y
				])
				return
			camera_checks += 1

	root.size = original_window_size
	for action in [&"ui_left", &"ui_right", &"ui_up", &"ui_down"]:
		Input.action_release(action)
	world.queue_free()
	await process_frame
	await process_frame
	if is_instance_valid(world):
		_fail("The regression test world was not released after the checks.")
		return

	print("PASS: %d joystick-direction checks, %d camera-direction checks across four screen sizes, plus the negative control." % [
		joystick_checks, camera_checks
	])
	quit(0)


func _test_joystick_direction(
		joystick: Control,
		player: CharacterBody3D,
		center: Vector2,
		drag_delta: Vector2,
		action: StringName,
		axis: String,
		expected_sign: float,
		finger_id: int
) -> bool:
	player.velocity = Vector3.ZERO
	var touch := InputEventScreenTouch.new()
	touch.index = finger_id
	touch.pressed = true
	touch.position = center
	joystick.call("_input", touch)

	var drag := InputEventScreenDrag.new()
	drag.index = finger_id
	drag.position = center + drag_delta
	drag.relative = drag_delta
	joystick.call("_input", drag)
	if not Input.is_action_pressed(action):
		_release_joystick_touch(joystick, finger_id, drag.position)
		return false

	var start_position: Vector3 = player.global_position
	for frame_index in range(30):
		await physics_frame
	var displacement: Vector3 = player.global_position - start_position
	var moved_correctly := displacement.x * expected_sign > 0.12 if axis == "x" else displacement.z * expected_sign > 0.12

	_release_joystick_touch(joystick, finger_id, drag.position)
	await process_frame
	player.velocity = Vector3.ZERO
	var action_released := not Input.is_action_pressed(action)
	return moved_correctly and action_released


func _release_joystick_touch(joystick: Control, finger_id: int, position: Vector2) -> void:
	var release := InputEventScreenTouch.new()
	release.index = finger_id
	release.pressed = false
	release.position = position
	joystick.call("_input", release)


func _test_camera_direction(
		camera_pivot: Node3D,
		screen_size: Vector2i,
		drag_delta: Vector2,
		axis: String,
		expected_sign: float,
		finger_id: int
) -> bool:
	camera_pivot.set("_camera_yaw", 0.0)
	camera_pivot.set("_camera_pitch", 0.0)
	camera_pivot.call("_apply_camera_rotation")
	var before: Vector3 = camera_pivot.global_rotation
	var visible_size: Vector2 = camera_pivot.get_viewport().get_visible_rect().size
	var touch_position := Vector2(visible_size.x * 0.82, visible_size.y * 0.5)

	var touch := InputEventScreenTouch.new()
	touch.index = finger_id
	touch.pressed = true
	touch.position = touch_position
	camera_pivot.call("_unhandled_input", touch)

	var drag := InputEventScreenDrag.new()
	drag.index = finger_id
	drag.position = touch_position + drag_delta
	drag.relative = drag_delta
	camera_pivot.call("_unhandled_input", drag)

	var after: Vector3 = camera_pivot.global_rotation
	var measured_delta: float = wrapf(after.y - before.y, -PI, PI) if axis == "yaw" else after.x - before.x

	var release := InputEventScreenTouch.new()
	release.index = finger_id
	release.pressed = false
	release.position = drag.position
	camera_pivot.call("_unhandled_input", release)
	return measured_delta * expected_sign > 0.05


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
