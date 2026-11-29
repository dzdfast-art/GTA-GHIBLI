extends SceneTree

## PR1 acceptance coverage:
## - Four joystick directions with measured player displacement.
## - Four camera drag directions with measured yaw/pitch deltas.
## - All directional checks repeated at the four requested viewport sizes.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const MOBILE_CONTROLS_SCRIPT = preload("res://scripts/ui/mobile_controls.gd")

const SCREEN_SIZES := [
	Vector2i(720, 1280),
	Vector2i(1080, 2400),
	Vector2i(1440, 2560),
	Vector2i(1600, 720),
]


func _initialize() -> void:
	call_deferred("_run_pr1_controls_coverage")


func _run_pr1_controls_coverage() -> void:
	var world := Node3D.new()
	root.add_child(world)

	var floor_body := StaticBody3D.new()
	world.add_child(floor_body)
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(100.0, 1.0, 100.0)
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
	var action_button := controls.get_node("HUD/ContextAction") as Control
	if joystick.size.x < 100.0 or joystick.size.y < 100.0:
		_fail("The on-screen joystick did not receive a usable layout size.")
		return

	var root_window := root as Window
	var original_size: Vector2i = root_window.size
	var camera_pivot := player.get_node("CameraPivot") as Node3D

	for screen_size in SCREEN_SIZES:
		root_window.size = screen_size
		await process_frame
		await process_frame
		var viewport_size: Vector2 = root.get_viewport().get_visible_rect().size
		var viewport_bounds := Rect2(Vector2.ZERO, viewport_size)
		var joystick_rect: Rect2 = joystick.get_global_rect()
		var action_rect: Rect2 = action_button.get_global_rect()
		if not viewport_bounds.encloses(joystick_rect):
			_fail("Joystick is outside the viewport at %s." % [screen_size])
			return
		if not viewport_bounds.encloses(action_rect):
			_fail("Context button is outside the viewport at %s." % [screen_size])
			return
		if joystick_rect.intersects(action_rect):
			_fail("Joystick overlaps the context button at %s." % [screen_size])
			return

		var joystick_center: Vector2 = joystick.get_global_transform_with_canvas() * (joystick.size * 0.5)
		var camera_rotation_before_walk: Vector3 = camera_pivot.global_rotation
		var camera_right: Vector3 = camera_pivot.global_basis.x
		var camera_forward: Vector3 = -camera_pivot.global_basis.z
		camera_right.y = 0.0
		camera_forward.y = 0.0
		camera_right = camera_right.normalized()
		camera_forward = camera_forward.normalized()

		var movement_cases := [
			{"name": "up", "offset": Vector2(0.0, -55.0), "action": &"ui_up", "expected": camera_forward},
			{"name": "down", "offset": Vector2(0.0, 55.0), "action": &"ui_down", "expected": -camera_forward},
			{"name": "left", "offset": Vector2(-55.0, 0.0), "action": &"ui_left", "expected": -camera_right},
			{"name": "right", "offset": Vector2(55.0, 0.0), "action": &"ui_right", "expected": camera_right},
		]

		var direction_index := 50
		for test_case in movement_cases:
			direction_index += 1
			var touch := InputEventScreenTouch.new()
			touch.index = direction_index
			touch.pressed = true
			touch.position = joystick_center
			joystick.call("_input", touch)

			var drag := InputEventScreenDrag.new()
			drag.index = direction_index
			drag.position = joystick_center + test_case["offset"]
			drag.relative = test_case["offset"]
			joystick.call("_input", drag)

			var active_action: StringName = test_case["action"]
			for action in [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]:
				if Input.is_action_pressed(action) != (action == active_action):
					_fail("Joystick %s did not activate only %s at %s." % [test_case["name"], active_action, screen_size])
					return

			var start_position: Vector3 = player.global_position
			for frame_index in range(24):
				await physics_frame
			var displacement: Vector3 = player.global_position - start_position
			var expected_direction: Vector3 = test_case["expected"]
			var forward_distance: float = displacement.dot(expected_direction)
			var sideways_distance: float = (displacement - expected_direction * forward_distance).length()
			if forward_distance < 0.12:
				_fail("Joystick %s did not move the player in the expected world direction at %s (%.3f)." % [test_case["name"], screen_size, forward_distance])
				return
			if sideways_distance > maxf(0.25, forward_distance * 0.45):
				_fail("Joystick %s produced excessive cross-axis movement at %s (%.3f)." % [test_case["name"], screen_size, sideways_distance])
				return

			# The negative-control run intentionally injects an 8-degree camera
			# yaw drift during walking. The normal run never executes this path.
			if OS.get_environment("PR1_NEGATIVE_CONTROL") == "camera_yaw_offset_8deg" and screen_size == SCREEN_SIZES[0] and test_case["name"] == "up":
				camera_pivot.call("_apply_look", Vector2(-23.3, 0.0))
				print("NEGATIVE_CONTROL_INJECTED=camera_yaw_offset_8deg")

			var camera_rotation_after_walk: Vector3 = camera_pivot.global_rotation
			if not is_equal_approx(wrapf(camera_rotation_after_walk.y - camera_rotation_before_walk.y, -PI, PI), 0.0) \
				or not is_equal_approx(camera_rotation_after_walk.x, camera_rotation_before_walk.x):
				_fail("Camera rotated while joystick %s moved the player." % [test_case["name"]])
				return

			var release := InputEventScreenTouch.new()
			release.index = direction_index
			release.pressed = false
			release.position = drag.position
			joystick.call("_input", release)
			for action in [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]:
				if Input.is_action_pressed(action):
					_fail("Joystick %s left %s stuck after finger release at %s." % [test_case["name"], action, screen_size])
					return

			# Settle the body's acceleration before testing the opposite axis.
			for settle_frame in range(24):
				await physics_frame
			print("PASS: joystick %s moved the player at viewport %s." % [test_case["name"], screen_size])

		# Four independent right-side drags must move yaw/pitch in the
		# expected directions without the joystick taking ownership.
		var camera_cases := [
			{"name": "left", "relative": Vector2(-35.0, 0.0), "axis": "yaw", "sign": 1.0},
			{"name": "right", "relative": Vector2(35.0, 0.0), "axis": "yaw", "sign": -1.0},
			{"name": "up", "relative": Vector2(0.0, -25.0), "axis": "pitch", "sign": 1.0},
			{"name": "down", "relative": Vector2(0.0, 25.0), "axis": "pitch", "sign": -1.0},
		]
		var camera_touch_index := 90
		for test_case in camera_cases:
			camera_touch_index += 1
			var touch := InputEventScreenTouch.new()
			touch.index = camera_touch_index
			touch.pressed = true
			touch.position = Vector2(viewport_size.x * 0.82, viewport_size.y * 0.5)
			camera_pivot.call("_unhandled_input", touch)

			var before_rotation: Vector3 = camera_pivot.global_rotation
			var drag := InputEventScreenDrag.new()
			drag.index = camera_touch_index
			drag.position = touch.position + test_case["relative"]
			drag.relative = test_case["relative"]
			camera_pivot.call("_unhandled_input", drag)
			var after_rotation: Vector3 = camera_pivot.global_rotation
			var angle_delta: float
			if test_case["axis"] == "yaw":
				angle_delta = wrapf(after_rotation.y - before_rotation.y, -PI, PI)
			else:
				angle_delta = after_rotation.x - before_rotation.x
			if angle_delta * float(test_case["sign"]) < 0.05:
				_fail("Camera %s drag did not change %s in the expected direction at %s (%.3f)." % [test_case["name"], test_case["axis"], screen_size, angle_delta])
				return

			var release := InputEventScreenTouch.new()
			release.index = camera_touch_index
			release.pressed = false
			release.position = drag.position
			camera_pivot.call("_unhandled_input", release)
			print("PASS: camera %s drag changed %s at viewport %s." % [test_case["name"], test_case["axis"], screen_size])

		var final_rotation: Vector3 = camera_pivot.global_rotation
		if absf(wrapf(final_rotation.y - camera_rotation_before_walk.y, -PI, PI)) > 0.001 \
			or absf(final_rotation.x - camera_rotation_before_walk.x) > 0.001:
			_fail("Camera did not return to its starting angles after four directional drags at %s." % [screen_size])
			return

		print("PASS: all HUD, joystick, and camera checks at viewport %s." % [screen_size])

	root_window.size = original_size
	await process_frame
	await process_frame
	print("PASS: PR1 directional controls coverage at all four screen sizes.")
	quit(0)


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
