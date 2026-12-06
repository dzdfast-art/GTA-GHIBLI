extends SceneTree

## Regression coverage for four-way analog movement and independent third-person camera look.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const MOBILE_CONTROLS_SCRIPT = preload("res://scripts/ui/mobile_controls.gd")
const DIRECTION_CASES := [
	{"name": "up", "action": &"ui_up", "input": Vector2(0.0, -1.0), "drag": Vector2(0.0, -55.0)},
	{"name": "down", "action": &"ui_down", "input": Vector2(0.0, 1.0), "drag": Vector2(0.0, 55.0)},
	{"name": "left", "action": &"ui_left", "input": Vector2(-1.0, 0.0), "drag": Vector2(-55.0, 0.0)},
	{"name": "right", "action": &"ui_right", "input": Vector2(1.0, 0.0), "drag": Vector2(55.0, 0.0)},
]


func _initialize() -> void:
	call_deferred("_run_mobile_controls_test")


func _run_mobile_controls_test() -> void:
	var world := Node3D.new()
	root.add_child(world)

	var floor_body := StaticBody3D.new()
	world.add_child(floor_body)
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(80.0, 1.0, 80.0)
	floor_collision.shape = floor_shape
	floor_collision.position.y = -0.5
	floor_body.add_child(floor_collision)

	var player := PLAYER_SCENE.instantiate() as CharacterBody3D
	player.position = Vector3(0.0, 0.95, 0.0)
	world.add_child(player)

	var controls: CanvasLayer = MOBILE_CONTROLS_SCRIPT.new() as CanvasLayer
	world.add_child(controls)
	await process_frame
	await process_frame

	var joystick := controls.get_node("HUD/MovementJoystick") as Control
	if joystick.size.x < 100.0 or joystick.size.y < 100.0:
		_fail("The on-screen joystick did not receive a usable layout size.")
		return

	var camera_pivot := player.get_node("CameraPivot") as Node3D
	var player_camera := player.get_node("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if not camera_pivot.is_set_as_top_level():
		_fail("The camera pivot must be top-level so player yaw cannot rotate its world basis.")
		return
	if camera_pivot.process_physics_priority <= player.process_physics_priority:
		_fail("The camera pivot must follow the player after its physics step.")
		return
	var joystick_center: Vector2 = joystick.get_global_transform_with_canvas() * (joystick.size * 0.5)
	var touch_index := 40

	for direction in DIRECTION_CASES:
		player.velocity = Vector3.ZERO
		await physics_frame
		var camera_basis: Basis = player_camera.global_basis
		var camera_right := camera_basis.x
		var camera_forward := -camera_basis.z
		camera_right.y = 0.0
		camera_forward.y = 0.0
		camera_right = camera_right.normalized()
		camera_forward = camera_forward.normalized()
		var expected_input: Vector2 = direction["input"]
		var expected_world_direction := (camera_right * expected_input.x + camera_forward * -expected_input.y).normalized()
		var camera_before: Vector3 = camera_pivot.global_rotation
		var start_position: Vector3 = player.global_position

		var press := InputEventScreenTouch.new()
		press.index = touch_index
		press.pressed = true
		press.position = joystick_center
		joystick.call("_input", press)

		var drag := InputEventScreenDrag.new()
		drag.index = touch_index
		drag.position = joystick_center + direction["drag"]
		drag.relative = direction["drag"]
		joystick.call("_input", drag)

		if not Input.is_action_pressed(direction["action"]):
			_fail("The joystick did not activate %s." % direction["name"])
			return
		var handed_off_input: Vector2 = player.get_mobile_movement_input()
		if handed_off_input.dot(expected_input) < 0.80:
			_fail("The mobile joystick vector was not handed directly to the player for %s." % direction["name"])
			return
		for other_direction in DIRECTION_CASES:
			if other_direction["action"] != direction["action"] and Input.is_action_pressed(other_direction["action"]):
				_fail("Joystick %s also activated %s." % [direction["name"], other_direction["name"]])
				return

		for frame_index in range(30):
			await physics_frame
		var movement := player.global_position - start_position
		movement.y = 0.0
		if movement.dot(expected_world_direction) < 0.12:
			_fail("The player did not move in the %s direction." % direction["name"])
			return

		var expected_camera_position := player.global_position + Vector3(0.0, 1.75, 0.0)
		if camera_pivot.global_position.distance_to(expected_camera_position) > 0.02:
			_fail("The camera pivot did not follow the player after %s movement." % direction["name"])
			return
		var camera_after_walk: Vector3 = camera_pivot.global_rotation
		var camera_yaw_changed := not is_equal_approx(
			wrapf(camera_after_walk.y - camera_before.y, -PI, PI), 0.0
		)
		var camera_pitch_changed := not is_equal_approx(camera_after_walk.x, camera_before.x)
		if camera_yaw_changed or camera_pitch_changed:
			_fail("Walking %s rotated the camera without camera-look input." % direction["name"])
			return

		var release := InputEventScreenTouch.new()
		release.index = touch_index
		release.pressed = false
		release.position = drag.position
		joystick.call("_input", release)
		if Input.is_action_pressed(direction["action"]):
			_fail("Releasing joystick %s left its movement action stuck." % direction["name"])
			return
		if player.get_mobile_release_buffer_ticks() != 6:
			_fail("Releasing joystick %s did not arm the six-tick movement safety buffer." % direction["name"])
			return
		for release_tick in range(6):
			await physics_frame
		if not player.get_mobile_movement_input().is_zero_approx():
			_fail("The buffered joystick vector was not cleared after six physics ticks for %s." % direction["name"])
			return
		touch_index += 1

	# Left and middle screen touches must not activate camera look.
	var initial_camera_rotation: Vector3 = camera_pivot.global_rotation
	var left_touch := InputEventScreenTouch.new()
	left_touch.index = 80
	left_touch.pressed = true
	left_touch.position = joystick_center
	camera_pivot.call("_unhandled_input", left_touch)
	var left_drag := InputEventScreenDrag.new()
	left_drag.index = left_touch.index
	left_drag.position = joystick_center + Vector2(45.0, 0.0)
	left_drag.relative = Vector2(45.0, 0.0)
	camera_pivot.call("_unhandled_input", left_drag)
	if not camera_pivot.global_rotation.is_equal_approx(initial_camera_rotation):
		_fail("A left-side joystick touch unexpectedly rotated the camera.")
		return

	var viewport_size: Vector2 = root.get_viewport().get_visible_rect().size
	var middle_touch := InputEventScreenTouch.new()
	middle_touch.index = 81
	middle_touch.pressed = true
	middle_touch.position = Vector2(viewport_size.x * 0.68, viewport_size.y * 0.50)
	camera_pivot.call("_unhandled_input", middle_touch)
	var middle_drag := InputEventScreenDrag.new()
	middle_drag.index = middle_touch.index
	middle_drag.position = middle_touch.position + Vector2(35.0, 0.0)
	middle_drag.relative = Vector2(35.0, 0.0)
	camera_pivot.call("_unhandled_input", middle_drag)
	if not camera_pivot.global_rotation.is_equal_approx(initial_camera_rotation):
		_fail("A touch in the reserved middle band unexpectedly rotated the camera.")
		return

	# Camera look must start inside the far-right 28% of the screen.
	var right_touch := InputEventScreenTouch.new()
	right_touch.index = 82
	right_touch.pressed = true
	right_touch.position = Vector2(viewport_size.x * 0.82, viewport_size.y * 0.50)
	camera_pivot.call("_unhandled_input", right_touch)
	var right_drag := InputEventScreenDrag.new()
	right_drag.index = right_touch.index
	right_drag.position = right_touch.position + Vector2(45.0, 12.0)
	right_drag.relative = Vector2(45.0, 12.0)
	camera_pivot.call("_unhandled_input", right_drag)
	var camera_after_look: Vector3 = camera_pivot.global_rotation
	if camera_after_look.is_equal_approx(initial_camera_rotation):
		_fail("A far-right touch drag did not rotate the camera.")
		return

	var release_camera := InputEventScreenTouch.new()
	release_camera.index = right_touch.index
	release_camera.pressed = false
	release_camera.position = right_drag.position
	camera_pivot.call("_unhandled_input", release_camera)

	print("MOBILE_CONTROLS_REGRESSION_PASS: up/down/left/right movement, release, camera isolation, and far-right camera look.")
	quit(0)


func _fail(message: String) -> void:
	push_error("MOBILE_CONTROLS_REGRESSION_FAIL: " + message)
	quit(1)
