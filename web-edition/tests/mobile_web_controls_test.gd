extends SceneTree

const PLAYER_SCRIPT = preload("res://scripts/player/player_controller.gd")
const MOBILE_CONTROLS_SCRIPT = preload("res://scripts/ui/mobile_controls.gd")
const DIRECTIONS := [
	{"name": "forward", "offset": Vector2(0.0, -55.0), "action": &"move_forward"},
	{"name": "back", "offset": Vector2(0.0, 55.0), "action": &"move_back"},
	{"name": "left", "offset": Vector2(-55.0, 0.0), "action": &"move_left"},
	{"name": "right", "offset": Vector2(55.0, 0.0), "action": &"move_right"}
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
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

	var player := PLAYER_SCRIPT.new() as CharacterBody3D
	player.position = Vector3(0.0, 0.98, 0.0)
	world.add_child(player)

	var controls := MOBILE_CONTROLS_SCRIPT.new() as CanvasLayer
	root.add_child(controls)
	await process_frame
	await process_frame
	await physics_frame

	var joystick := controls.get_node_or_null("HUD/MovementJoystick") as Control
	if joystick == null or joystick.size.x < 120.0 or joystick.size.y < 120.0:
		_fail("Touch joystick did not receive its layout size.")
		return

	var joystick_rect := joystick.get_global_rect()
	var joystick_center := joystick_rect.position + joystick_rect.size * 0.5
	var camera := player.get_node_or_null("CameraPivot") as Node3D
	if camera == null or not camera.top_level:
		_fail("Camera pivot is not isolated from player-body rotation.")
		return

	var camera_forward := -camera.global_basis.z
	camera_forward.y = 0.0
	camera_forward = camera_forward.normalized()
	var camera_right := camera.global_basis.x
	camera_right.y = 0.0
	camera_right = camera_right.normalized()
	var expected_directions := [camera_forward, -camera_forward, -camera_right, camera_right]

	for index in range(DIRECTIONS.size()):
		var entry: Dictionary = DIRECTIONS[index]
		player.velocity = Vector3.ZERO
		var start_position := player.global_position
		var start := InputEventScreenTouch.new()
		start.index = 300 + index
		start.pressed = true
		start.position = joystick_center
		controls.call("_input", start)

		var drag := InputEventScreenDrag.new()
		drag.index = 300 + index
		drag.position = joystick_center + entry.offset
		drag.relative = entry.offset
		controls.call("_input", drag)

		if not Input.is_action_pressed(entry.action):
			_fail("Touch joystick did not activate " + str(entry.name) + ".")
			return
		for _frame in range(20):
			await physics_frame

		var release := InputEventScreenTouch.new()
		release.index = 300 + index
		release.pressed = false
		release.position = drag.position
		controls.call("_input", release)
		if Input.is_action_pressed(entry.action):
			_fail("Touch joystick left " + str(entry.name) + " stuck after release.")
			return

		var travelled := player.global_position - start_position
		if travelled.dot(expected_directions[index]) < 0.18:
			_fail("Player body did not travel in the expected " + str(entry.name) + " direction.")
			return

	# Two-finger gameplay regression: keep the joystick active while looking with
	# a second finger, matching the intended mobile control layout.
	var simultaneous_start_position := player.global_position
	var simultaneous_camera_pitch := float(player.get("_camera_pitch"))
	var simultaneous_joystick_center := joystick_center
	var simultaneous_joystick_start := InputEventScreenTouch.new()
	simultaneous_joystick_start.index = 450
	simultaneous_joystick_start.pressed = true
	simultaneous_joystick_start.position = simultaneous_joystick_center
	controls.call("_input", simultaneous_joystick_start)
	var simultaneous_joystick_drag := InputEventScreenDrag.new()
	simultaneous_joystick_drag.index = 450
	simultaneous_joystick_drag.position = simultaneous_joystick_center + Vector2(55.0, 0.0)
	simultaneous_joystick_drag.relative = Vector2(55.0, 0.0)
	controls.call("_input", simultaneous_joystick_drag)

	var simultaneous_camera_start := InputEventScreenTouch.new()
	simultaneous_camera_start.index = 451
	simultaneous_camera_start.pressed = true
	simultaneous_camera_start.position = Vector2(root.get_viewport().get_visible_rect().size.x * 0.82, root.get_viewport().get_visible_rect().size.y * 0.5)
	player.call("_unhandled_input", simultaneous_camera_start)
	var simultaneous_camera_drag := InputEventScreenDrag.new()
	simultaneous_camera_drag.index = 451
	simultaneous_camera_drag.position = simultaneous_camera_start.position + Vector2(0.0, -28.0)
	simultaneous_camera_drag.relative = Vector2(0.0, -28.0)
	player.call("_unhandled_input", simultaneous_camera_drag)
	if not Input.is_action_pressed(&"move_right"):
		_fail("The joystick stopped responding while the second finger controlled the camera.")
		return
	if float(player.get("_camera_pitch")) <= simultaneous_camera_pitch:
		_fail("The camera did not respond while the joystick remained active.")
		return
	for _frame in range(20):
		await physics_frame
	var simultaneous_camera_release := InputEventScreenTouch.new()
	simultaneous_camera_release.index = 451
	simultaneous_camera_release.pressed = false
	simultaneous_camera_release.position = simultaneous_camera_drag.position
	player.call("_unhandled_input", simultaneous_camera_release)
	var simultaneous_joystick_release := InputEventScreenTouch.new()
	simultaneous_joystick_release.index = 450
	simultaneous_joystick_release.pressed = false
	simultaneous_joystick_release.position = simultaneous_joystick_drag.position
	controls.call("_input", simultaneous_joystick_release)
	if Input.is_action_pressed(&"move_right"):
		_fail("The simultaneous joystick touch remained stuck after release.")
		return
	var simultaneous_travel := player.global_position - simultaneous_start_position
	if simultaneous_travel.length() < 0.18:
		_fail("The player did not continue moving while the camera was controlled by a second finger.")
		return

	var viewport_size: Vector2 = root.get_viewport().get_visible_rect().size
	var camera_cases := [
		{"name": "left", "delta": Vector2(-28.0, 0.0), "field": "_camera_yaw", "sign": 1},
		{"name": "right", "delta": Vector2(28.0, 0.0), "field": "_camera_yaw", "sign": -1},
		{"name": "up", "delta": Vector2(0.0, -28.0), "field": "_camera_pitch", "sign": 1},
		{"name": "down", "delta": Vector2(0.0, 28.0), "field": "_camera_pitch", "sign": -1}
	]
	for index in range(camera_cases.size()):
		var entry: Dictionary = camera_cases[index]
		var touch_position := Vector2(viewport_size.x * 0.82, viewport_size.y * 0.5)
		var touch := InputEventScreenTouch.new()
		touch.index = 400 + index
		touch.pressed = true
		touch.position = touch_position
		player.call("_unhandled_input", touch)
		var before := float(player.get(entry.field))
		var drag := InputEventScreenDrag.new()
		drag.index = 400 + index
		drag.position = touch_position + entry.delta
		drag.relative = entry.delta
		player.call("_unhandled_input", drag)
		var after := float(player.get(entry.field))
		var change := wrapf(after - before, -PI, PI) if entry.field == "_camera_yaw" else after - before
		var release := InputEventScreenTouch.new()
		release.index = 400 + index
		release.pressed = false
		release.position = drag.position
		player.call("_unhandled_input", release)
		if change * float(entry.sign) <= 0.0001:
			_fail("Touch camera did not respond to the " + str(entry.name) + " drag.")
			return

	var stored_yaw := float(player.get("_camera_yaw"))
	player.rotation.y += PI * 0.5
	player.call("_sync_camera_pivot")
	if absf(wrapf(camera.global_rotation.y - stored_yaw, -PI, PI)) > 0.0001:
		_fail("Player turning changed the camera's stored world yaw.")
		return

	var jump_button := controls.get_node_or_null("HUD/ActionButtons/Jump") as Button
	if jump_button == null:
		_fail("Touch jump button is missing.")
		return
	var jump_touch := InputEventScreenTouch.new()
	jump_touch.index = 500
	jump_touch.pressed = true
	jump_touch.position = jump_button.get_global_rect().get_center()
	controls.call("_input", jump_touch)
	if not Input.is_action_pressed("jump"):
		_fail("Touch jump button did not activate jump.")
		return
	var jump_release := InputEventScreenTouch.new()
	jump_release.index = 500
	jump_release.pressed = false
	jump_release.position = jump_touch.position
	controls.call("_input", jump_release)
	if Input.is_action_pressed("jump"):
		_fail("Touch jump button did not release jump.")
		return

	print("PASS: mobile joystick moves the actual player forward, back, left and right.")
	print("PASS: touch camera responds to left, right, up and down drags.")
	print("PASS: camera world yaw stays independent when the player body turns.")
	print("PASS: touch jump button presses and releases cleanly.")
	quit(0)


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
