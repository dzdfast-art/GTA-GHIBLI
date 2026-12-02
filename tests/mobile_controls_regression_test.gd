extends SceneTree

## Headless regression coverage for four-way joystick movement, camera isolation,
## simultaneous movement/look input, and responsive layouts across four view sizes.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const MOBILE_CONTROLS_SCRIPT = preload("res://scripts/ui/mobile_controls.gd")
const SCREEN_CASES: Array[Vector2i] = [
	Vector2i(720, 1280),
	Vector2i(1080, 2400),
	Vector2i(1440, 2560),
	Vector2i(1600, 720),
]
const MOVEMENT_ACTIONS: Array[StringName] = [
	&"ui_up",
	&"ui_down",
	&"ui_left",
	&"ui_right",
]
const DIRECTION_CASES := [
	{"name": "forward", "relative": Vector2(0.0, -55.0), "action": &"ui_up", "input": Vector2(0.0, -1.0)},
	{"name": "backward", "relative": Vector2(0.0, 55.0), "action": &"ui_down", "input": Vector2(0.0, 1.0)},
	{"name": "left", "relative": Vector2(-55.0, 0.0), "action": &"ui_left", "input": Vector2(-1.0, 0.0)},
	{"name": "right", "relative": Vector2(55.0, 0.0), "action": &"ui_right", "input": Vector2(1.0, 0.0)},
]


func _initialize() -> void:
	call_deferred("_run_mobile_controls_test")


func _run_mobile_controls_test() -> void:
	# A Window's root viewport keeps the CI display resolution. Use real
	# SubViewports so each responsive-layout case has the requested dimensions.
	var touch_index := 10
	for screen_size in SCREEN_CASES:
		var viewport_container := SubViewportContainer.new()
		viewport_container.name = "LayoutCase_%dx%d" % [screen_size.x, screen_size.y]
		viewport_container.position = Vector2.ZERO
		viewport_container.size = Vector2(screen_size)
		viewport_container.stretch = false
		root.add_child(viewport_container)

		var test_viewport := SubViewport.new()
		test_viewport.size = screen_size
		test_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		viewport_container.add_child(test_viewport)

		var layout_controls: CanvasLayer = MOBILE_CONTROLS_SCRIPT.new() as CanvasLayer
		test_viewport.add_child(layout_controls)
		await process_frame
		await process_frame

		var layout_joystick := layout_controls.get_node("HUD/MovementJoystick") as Control
		var viewport_size: Vector2 = test_viewport.get_visible_rect().size
		if not is_equal_approx(viewport_size.x, float(screen_size.x)) \
			or not is_equal_approx(viewport_size.y, float(screen_size.y)):
			_fail("The SubViewport did not adopt requested screen size %s (actual %s)." % [screen_size, viewport_size])
			return

		if layout_joystick.size.x < 100.0 or layout_joystick.size.y < 100.0:
			_fail("The on-screen joystick did not receive a usable layout size at %s." % screen_size)
			return

		var joystick_rect: Rect2 = layout_joystick.get_global_rect()
		if joystick_rect.position.x < 0.0 or joystick_rect.position.y < 0.0 \
			or joystick_rect.end.x > viewport_size.x or joystick_rect.end.y > viewport_size.y:
			_fail("The movement joystick is outside the visible area at %s." % screen_size)
			return

		for direction in DIRECTION_CASES:
			var relative: Vector2 = direction["relative"]
			var expected_action: StringName = direction["action"]
			var expected_input: Vector2 = direction["input"]
			var joystick_center: Vector2 = layout_joystick.get_global_transform_with_canvas() * (layout_joystick.size * 0.5)
			var release_position := _press_joystick(layout_joystick, joystick_center, relative, touch_index)

			for action in MOVEMENT_ACTIONS:
				var should_be_pressed := action == expected_action
				if Input.is_action_pressed(action) != should_be_pressed:
					_fail("Direction %s at %s did not map exclusively to %s." % [direction["name"], screen_size, expected_action])
					return

			var actual_input := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
			if not actual_input.is_equal_approx(expected_input):
				_fail("Direction %s at %s produced input %s instead of %s." % [direction["name"], screen_size, actual_input, expected_input])
				return

			_release_joystick(layout_joystick, touch_index, release_position)
			if Input.is_action_pressed(expected_action):
				_fail("Releasing the %s joystick direction left the action stuck at %s." % [direction["name"], screen_size])
				return
			touch_index += 1

		layout_controls.queue_free()
		viewport_container.queue_free()
		await process_frame

	# Test actual 3D player motion and camera behavior in the main test viewport.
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
	var camera_pivot := player.get_node("CameraPivot") as Node3D
	var player_camera := player.get_node("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if not camera_pivot.is_set_as_top_level():
		_fail("The camera pivot must be top-level so player yaw cannot rotate its world basis.")
		return
	if camera_pivot.process_physics_priority <= player.process_physics_priority:
		_fail("The top-level camera pivot must follow the player after its physics step.")
		return
	if joystick.size.x < 100.0 or joystick.size.y < 100.0:
		_fail("The main test joystick did not receive a usable layout size.")
		return

	for direction in DIRECTION_CASES:
		var relative: Vector2 = direction["relative"]
		var expected_action: StringName = direction["action"]
		var expected_input: Vector2 = direction["input"]
		# Isolate each direction from velocity carried over by the previous case.
		player.velocity = Vector3.ZERO
		await physics_frame
		var joystick_center: Vector2 = joystick.get_global_transform_with_canvas() * (joystick.size * 0.5)
		var release_position := _press_joystick(joystick, joystick_center, relative, touch_index)

		var expected_world_direction := _world_direction(player_camera, expected_input)
		var camera_rotation_before_walk: Vector3 = camera_pivot.global_rotation
		var start_position: Vector3 = player.global_position
		for frame_index in range(24):
			await physics_frame
		await process_frame

		var movement := player.global_position - start_position
		movement.y = 0.0
		if movement.dot(expected_world_direction) < 0.12:
			_fail("The player did not move in the %s direction." % direction["name"])
			return

		# Test-only fault injection. CI expects the same assertion below to
		# reject this deliberate yaw drift during forward joystick movement.
		if OS.get_environment("GTA_GHIBLI_TEST_MUTATE_CAMERA") == "1" \
			and direction["name"] == "forward":
			var mutated_rotation: Vector3 = camera_pivot.global_rotation
			mutated_rotation.y += deg_to_rad(8.0)
			camera_pivot.global_rotation = mutated_rotation

		var camera_rotation_after_walk: Vector3 = camera_pivot.global_rotation
		if not is_equal_approx(wrapf(camera_rotation_after_walk.y - camera_rotation_before_walk.y, -PI, PI), 0.0) \
			or not is_equal_approx(camera_rotation_after_walk.x, camera_rotation_before_walk.x):
			_fail("The camera rotated while the player walked using the left joystick.")
			return

		_release_joystick(joystick, touch_index, release_position)
		if Input.is_action_pressed(expected_action):
			_fail("Releasing the %s joystick direction left the action stuck." % direction["name"])
			return
		touch_index += 1

	# A left-side touch must not start camera look.
	var viewport_size: Vector2 = root.get_viewport().get_visible_rect().size
	var initial_camera_rotation: Vector3 = camera_pivot.global_rotation
	var left_touch := InputEventScreenTouch.new()
	left_touch.index = 80
	left_touch.pressed = true
	left_touch.position = Vector2(viewport_size.x * 0.20, viewport_size.y * 0.50)
	camera_pivot.call("_unhandled_input", left_touch)
	var left_drag := InputEventScreenDrag.new()
	left_drag.index = left_touch.index
	left_drag.position = left_touch.position + Vector2(45.0, 0.0)
	left_drag.relative = Vector2(45.0, 0.0)
	camera_pivot.call("_unhandled_input", left_drag)
	if not camera_pivot.global_rotation.is_equal_approx(initial_camera_rotation):
		_fail("A left-side joystick touch unexpectedly rotated the camera.")
		return

	# The reserved middle band must not start camera look either.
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

	# The far-right zone must accept camera look and preserve it while walking.
	var right_touch := InputEventScreenTouch.new()
	right_touch.index = 82
	right_touch.pressed = true
	right_touch.position = Vector2(viewport_size.x * 0.82, viewport_size.y * 0.50)
	camera_pivot.call("_unhandled_input", right_touch)
	var right_drag := InputEventScreenDrag.new()
	right_drag.index = right_touch.index
	right_drag.position = right_touch.position + Vector2(35.0, 12.0)
	right_drag.relative = Vector2(35.0, 12.0)
	camera_pivot.call("_unhandled_input", right_drag)
	var camera_after_user_look: Vector3 = camera_pivot.global_rotation
	if camera_after_user_look.is_equal_approx(initial_camera_rotation):
		_fail("A right-side touch drag did not rotate the camera.")
		return

	player.velocity = Vector3.ZERO
	var joystick_center: Vector2 = joystick.get_global_transform_with_canvas() * (joystick.size * 0.5)
	var simultaneous_release_position := _press_joystick(
		joystick, joystick_center, Vector2(0.0, -55.0), 83
	)
	var simultaneous_start: Vector3 = player.global_position
	for frame_index in range(24):
		if frame_index == 8:
			var concurrent_drag := InputEventScreenDrag.new()
			concurrent_drag.index = right_touch.index
			concurrent_drag.position = right_touch.position + Vector2(35.0 + 2.0 * frame_index, 12.0)
			concurrent_drag.relative = Vector2(2.0, 0.0)
			camera_pivot.call("_unhandled_input", concurrent_drag)
		await physics_frame
	await process_frame
	var simultaneous_movement := player.global_position - simultaneous_start
	simultaneous_movement.y = 0.0
	if simultaneous_movement.length() < 0.12:
		_fail("Player movement stopped while the right-side camera was being controlled.")
		return
	var camera_after_simultaneous_look: Vector3 = camera_pivot.global_rotation
	if camera_after_simultaneous_look.is_equal_approx(camera_after_user_look):
		_fail("A right-side camera drag during joystick movement did not rotate the camera.")
		return
	_release_joystick(joystick, 83, simultaneous_release_position)
	if not camera_pivot.global_rotation.is_equal_approx(camera_after_simultaneous_look):
		_fail("Walking changed the camera after the simultaneous user-controlled look.")
		return

	var right_release := InputEventScreenTouch.new()
	right_release.index = right_touch.index
	right_release.pressed = false
	right_release.position = right_drag.position
	camera_pivot.call("_unhandled_input", right_release)

	# Turning the character body must not drag the camera's world-space yaw.
	var camera_world_yaw: float = camera_pivot.global_rotation.y
	player.rotation.y += deg_to_rad(90.0)
	await physics_frame
	await process_frame
	if not is_equal_approx(wrapf(camera_pivot.global_rotation.y - camera_world_yaw, -PI, PI), 0.0):
		_fail("Rotating the player body changed the camera world yaw.")
		return

	# Invisible rectangular corners must not capture joystick touches.
	var joystick_rect := joystick.get_global_rect()
	var corner_touch := InputEventScreenTouch.new()
	corner_touch.index = 90
	corner_touch.pressed = true
	corner_touch.position = joystick_rect.position + Vector2(4.0, 4.0)
	joystick.call("_input", corner_touch)
	if int(joystick.get("_finger_index")) != -1:
		_fail("A press in the joystick's invisible corner started movement.")
		return

	# A non-owner finger must not release the active joystick owner.
	var owner_center: Vector2 = joystick.get_global_transform_with_canvas() * (joystick.size * 0.5)
	var owner_release := _press_joystick(joystick, owner_center, Vector2(-55.0, 0.0), 91)
	var non_owner_release := InputEventScreenTouch.new()
	non_owner_release.index = 92
	non_owner_release.pressed = false
	non_owner_release.position = owner_release
	joystick.call("_input", non_owner_release)
	if not Input.is_action_pressed(&"ui_left"):
		_fail("A non-owner finger released the active joystick touch.")
		return

	# A canceled owner touch must release movement and clear finger ownership.
	var canceled_owner := InputEventScreenTouch.new()
	canceled_owner.index = 91
	canceled_owner.pressed = true
	canceled_owner.canceled = true
	canceled_owner.position = owner_release
	joystick.call("_input", canceled_owner)
	if Input.is_action_pressed(&"ui_left") or int(joystick.get("_finger_index")) != -1:
		_fail("Canceling the owner touch left joystick movement or ownership stuck.")
		return

	# Focus loss must release every movement action.
	_press_joystick(joystick, owner_center, Vector2(0.0, -55.0), 93)
	if not Input.is_action_pressed(&"ui_up"):
		_fail("The joystick did not activate before focus-loss test.")
		return
	joystick.call("_notification", NOTIFICATION_APPLICATION_FOCUS_OUT)
	if Input.is_action_pressed(&"ui_up") or int(joystick.get("_finger_index")) != -1:
		_fail("Focus loss left the joystick movement or touch captured.")
		return

	# Mobile HUD focus loss must release button actions as well as joystick movement.
	controls.call("_press_action", &"attack")
	controls.call("_press_action", &"jump")
	if not Input.is_action_pressed(&"attack") or not Input.is_action_pressed(&"jump"):
		_fail("The mobile action buttons did not activate before focus-loss test.")
		return
	controls.call("_notification", NOTIFICATION_APPLICATION_FOCUS_OUT)
	if Input.is_action_pressed(&"attack") or Input.is_action_pressed(&"jump"):
		_fail("Application focus loss left a mobile action button pressed.")
		return

	# Transition while steering must release all old-mode actions.
	controls.call("set_bicycle_mode", true)
	var bike_center: Vector2 = joystick.get_global_transform_with_canvas() * (joystick.size * 0.5)
	_press_joystick(joystick, bike_center, Vector2(-55.0, 0.0), 94)
	if not Input.is_action_pressed(&"bike_steer_left"):
		_fail("Bicycle analog steering did not activate.")
		return
	controls.call("_press_action", &"bike_pedal")
	controls.call("_press_action", &"bike_brake")
	controls.call("set_vehicle_mode", true)
	if Input.is_action_pressed(&"bike_steer_left") or Input.is_action_pressed(&"bike_pedal") or Input.is_action_pressed(&"bike_brake") or Input.is_action_pressed(&"ui_left") or Input.is_action_pressed(&"ui_up"):
		_fail("Bicycle-to-car transition left a steering or movement action pressed.")
		return
	controls.call("set_vehicle_mode", false)
	controls.call("set_bicycle_mode", false)

	# Camera cancellation must release the active look finger.
	var canceled_look := InputEventScreenTouch.new()
	canceled_look.index = 95
	canceled_look.pressed = true
	canceled_look.position = Vector2(viewport_size.x * 0.82, viewport_size.y * 0.5)
	camera_pivot.call("_unhandled_input", canceled_look)
	canceled_look.canceled = true
	camera_pivot.call("_unhandled_input", canceled_look)
	if int(camera_pivot.get("_active_touch_index")) != -1:
		_fail("Canceling the camera touch left look ownership captured.")
		return

	print("PASS: four joystick directions x four SubViewport sizes, actual player movement, camera touch zones, and simultaneous movement/look.")
	quit(0)


func _press_joystick(joystick: Control, center: Vector2, relative: Vector2, index: int) -> Vector2:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = true
	touch.position = center
	joystick.call("_input", touch)

	var drag := InputEventScreenDrag.new()
	drag.index = index
	drag.position = center + relative
	drag.relative = relative
	joystick.call("_input", drag)
	return drag.position


func _release_joystick(joystick: Control, index: int, release_position: Vector2) -> void:
	var release := InputEventScreenTouch.new()
	release.index = index
	release.pressed = false
	release.position = release_position
	joystick.call("_input", release)


func _world_direction(player_camera: Camera3D, input_vector: Vector2) -> Vector3:
	var camera_right: Vector3 = player_camera.global_basis.x
	var camera_forward: Vector3 = -player_camera.global_basis.z
	camera_right.y = 0.0
	camera_forward.y = 0.0
	camera_right = camera_right.normalized()
	camera_forward = camera_forward.normalized()
	return (camera_right * input_vector.x + camera_forward * -input_vector.y).normalized()


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
