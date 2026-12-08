extends SceneTree

## Deterministic headless coverage for joystick directions, player movement,
## camera look directions, touch ownership, and teardown.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const MOBILE_CONTROLS_SCRIPT = preload("res://scripts/ui/mobile_controls.gd")

var _world: Node3D


func _initialize() -> void:
	call_deferred("_run_mobile_controls_test")


func _run_mobile_controls_test() -> void:
	if OS.get_cmdline_user_args().has("--negative-control"):
		await _fail("NEGATIVE CONTROL: intentional failure used to prove the test gate detects a failing test.")
		return

	_world = Node3D.new()
	root.add_child(_world)

	var floor_body := StaticBody3D.new()
	_world.add_child(floor_body)
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(40.0, 1.0, 40.0)
	floor_collision.shape = floor_shape
	floor_collision.position.y = -0.5
	floor_body.add_child(floor_collision)

	var player := PLAYER_SCENE.instantiate() as CharacterBody3D
	player.position = Vector3(0.0, 0.95, 0.0)
	_world.add_child(player)

	var controls: CanvasLayer = MOBILE_CONTROLS_SCRIPT.new() as CanvasLayer
	_world.add_child(controls)
	await process_frame
	await process_frame

	var joystick := controls.get_node("HUD/MovementJoystick") as Control
	if joystick.size.x < 100.0 or joystick.size.y < 100.0:
		await _fail("The on-screen joystick did not receive a usable layout size.")
		return

	var camera_pivot := player.get_node("CameraPivot") as Node3D
	var joystick_center: Vector2 = joystick.get_global_transform_with_canvas() * (joystick.size * 0.5)
	var viewport_size: Vector2 = get_root().get_viewport().get_visible_rect().size

	# Verify all four virtual-stick directions reach the correct InputMap action
	# and move the actual CharacterBody3D, not merely the HUD knob.
	var directions := [
		{"name": "up", "delta": Vector2(0.0, -55.0), "action": &"ui_up"},
		{"name": "down", "delta": Vector2(0.0, 55.0), "action": &"ui_down"},
		{"name": "left", "delta": Vector2(-55.0, 0.0), "action": &"ui_left"},
		{"name": "right", "delta": Vector2(55.0, 0.0), "action": &"ui_right"}
	]
	var touch_index := 50
	for direction in directions:
		var touch := InputEventScreenTouch.new()
		touch.index = touch_index
		touch.pressed = true
		touch.position = joystick_center
		joystick.call("_input", touch)

		var drag := InputEventScreenDrag.new()
		drag.index = touch_index
		drag.position = joystick_center + direction.delta
		drag.relative = direction.delta
		joystick.call("_input", drag)

		var action: StringName = direction.action
		if not Input.is_action_pressed(action):
			await _fail("Joystick " + direction.name + " did not activate " + String(action) + ".")
			return

		var start_position: Vector3 = player.global_position
		for frame_index in range(24):
			await physics_frame
		if player.global_position.distance_to(start_position) < 0.15:
			await _fail("Player did not move while joystick direction " + direction.name + " was held.")
			return

		var release := InputEventScreenTouch.new()
		release.index = touch_index
		release.pressed = false
		release.position = drag.position
		joystick.call("_input", release)
		if Input.is_action_pressed(action):
			await _fail("Joystick " + direction.name + " left " + String(action) + " stuck after release.")
			return
		touch_index += 1

	# Walking and body-facing changes must not rotate the camera by themselves.
	var camera_rotation_before_body_turn: Vector3 = camera_pivot.global_rotation
	player.rotation.y += deg_to_rad(90.0)
	camera_pivot.call("_process", 0.016)
	if not is_equal_approx(wrapf(camera_pivot.global_rotation.y - camera_rotation_before_body_turn.y, -PI, PI), 0.0):
		await _fail("Rotating the player body changed the camera world yaw.")
		return

	# Left-side and reserved-middle touches must not claim camera look.
	var initial_camera_rotation: Vector3 = camera_pivot.rotation
	var left_touch := InputEventScreenTouch.new()
	left_touch.index = 80
	left_touch.pressed = true
	left_touch.position = Vector2(viewport_size.x * 0.20, viewport_size.y * 0.5)
	camera_pivot.call("_unhandled_input", left_touch)
	var left_drag := InputEventScreenDrag.new()
	left_drag.index = 80
	left_drag.position = left_touch.position + Vector2(35.0, 0.0)
	left_drag.relative = Vector2(35.0, 0.0)
	camera_pivot.call("_unhandled_input", left_drag)
	if not camera_pivot.rotation.is_equal_approx(initial_camera_rotation):
		await _fail("A left-side touch unexpectedly rotated the camera.")
		return

	var middle_touch := InputEventScreenTouch.new()
	middle_touch.index = 81
	middle_touch.pressed = true
	middle_touch.position = Vector2(viewport_size.x * 0.68, viewport_size.y * 0.5)
	camera_pivot.call("_unhandled_input", middle_touch)
	var middle_drag := InputEventScreenDrag.new()
	middle_drag.index = 81
	middle_drag.position = middle_touch.position + Vector2(35.0, 0.0)
	middle_drag.relative = Vector2(35.0, 0.0)
	camera_pivot.call("_unhandled_input", middle_drag)
	if not camera_pivot.rotation.is_equal_approx(initial_camera_rotation):
		await _fail("A touch in the reserved middle band unexpectedly rotated the camera.")
		return

	# All four camera-look directions must independently change the intended axis.
	var camera_directions := [
		{"name": "right", "delta": Vector2(12.0, 0.0), "axis": 1},
		{"name": "left", "delta": Vector2(-12.0, 0.0), "axis": 1},
		{"name": "down", "delta": Vector2(0.0, 8.0), "axis": 0},
		{"name": "up", "delta": Vector2(0.0, -8.0), "axis": 0}
	]
	var camera_touch_index := 90
	for direction in camera_directions:
		var before: Vector3 = camera_pivot.rotation
		var right_touch := InputEventScreenTouch.new()
		right_touch.index = camera_touch_index
		right_touch.pressed = true
		right_touch.position = Vector2(viewport_size.x * 0.82, viewport_size.y * 0.5)
		camera_pivot.call("_unhandled_input", right_touch)

		var right_drag := InputEventScreenDrag.new()
		right_drag.index = camera_touch_index
		right_drag.position = right_touch.position + direction.delta
		right_drag.relative = direction.delta
		camera_pivot.call("_unhandled_input", right_drag)
		var changed := not is_equal_approx(camera_pivot.rotation.y, before.y) if direction.axis == 1 else not is_equal_approx(camera_pivot.rotation.x, before.x)
		if not changed:
			await _fail("Camera look " + direction.name + " did not change its expected rotation axis.")
			return

		var camera_release := InputEventScreenTouch.new()
		camera_release.index = camera_touch_index
		camera_release.pressed = false
		camera_release.position = right_drag.position
		camera_pivot.call("_unhandled_input", camera_release)
		camera_touch_index += 1

	# Explicitly release every virtual action and free the entire fixture tree.
	_world.free()
	_world = null
	await process_frame
	print("PASS: four joystick directions move the player; four camera-look directions respond; touch isolation and teardown pass.")
	quit(0)


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	if is_instance_valid(_world):
		_world.free()
		_world = null
	await process_frame
	quit(1)
