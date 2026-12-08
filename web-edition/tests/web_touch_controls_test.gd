extends SceneTree


func _initialize() -> void:
	call_deferred("_run_web_touch_controls_test")


func _run_web_touch_controls_test() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_fail("The Web Edition main scene could not be loaded.")
		return

	var game := packed.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame

	var player := game.get_node_or_null("Player") as CharacterBody3D
	var controls := game.get_node_or_null("WebTouchControls") as CanvasLayer
	if player == null or controls == null:
		await _fail_and_quit(game, "The Web player or on-screen touch controls are missing.")
		return

	var center: Vector2 = controls.call("get_joystick_center")
	var viewport_size := get_root().get_viewport().get_visible_rect().size
	if center.x >= viewport_size.x * 0.45:
		await _fail_and_quit(game, "The Web joystick is not positioned in the left touch zone.")
		return

	var joystick_directions := [
		{"name": "up", "delta": Vector2(0.0, -55.0), "action": &"move_forward"},
		{"name": "down", "delta": Vector2(0.0, 55.0), "action": &"move_back"},
		{"name": "left", "delta": Vector2(-55.0, 0.0), "action": &"move_left"},
		{"name": "right", "delta": Vector2(55.0, 0.0), "action": &"move_right"}
	]
	var touch_index := 40
	for direction in joystick_directions:
		var start_position: Vector3 = player.global_position
		var touch := InputEventScreenTouch.new()
		touch.index = touch_index
		touch.pressed = true
		touch.position = center
		controls.call("_input", touch)

		var drag := InputEventScreenDrag.new()
		drag.index = touch_index
		drag.position = center + direction.delta
		drag.relative = direction.delta
		controls.call("_input", drag)

		var action: StringName = direction.action
		if not Input.is_action_pressed(action):
			await _fail_and_quit(game, "Web joystick " + direction.name + " did not activate " + String(action) + ".")
			return
		for _frame in range(24):
			await physics_frame
		if player.global_position.distance_to(start_position) < 0.2:
			await _fail_and_quit(game, "Web joystick " + direction.name + " did not move the player.")
			return

		var release := InputEventScreenTouch.new()
		release.index = touch_index
		release.pressed = false
		release.position = drag.position
		controls.call("_input", release)
		if Input.is_action_pressed(action):
			await _fail_and_quit(game, "Web joystick " + direction.name + " remained active after touch release.")
			return
		await physics_frame
		touch_index += 1

	print("PASS: Web multitouch joystick activates and moves the player in all four directions, then releases each action.")

	var camera_pivot := player.get_node_or_null("CameraPivot") as Node3D
	if camera_pivot == null:
		await _fail_and_quit(game, "The Web player camera pivot is missing.")
		return

	var camera_directions := [
		{"name": "right", "delta": Vector2(24.0, 0.0), "axis": 1},
		{"name": "left", "delta": Vector2(-24.0, 0.0), "axis": 1},
		{"name": "down", "delta": Vector2(0.0, 18.0), "axis": 0},
		{"name": "up", "delta": Vector2(0.0, -18.0), "axis": 0}
	]
	var camera_touch_index := 80
	for direction in camera_directions:
		var before: Vector3 = camera_pivot.rotation
		var camera_touch := InputEventScreenTouch.new()
		camera_touch.index = camera_touch_index
		camera_touch.pressed = true
		camera_touch.position = Vector2(viewport_size.x * 0.82, viewport_size.y * 0.5)
		controls.call("_input", camera_touch)

		var camera_drag := InputEventScreenDrag.new()
		camera_drag.index = camera_touch_index
		camera_drag.position = camera_touch.position + direction.delta
		camera_drag.relative = direction.delta
		controls.call("_input", camera_drag)

		var changed := (
			not is_equal_approx(camera_pivot.rotation.y, before.y)
			if direction.axis == 1
			else not is_equal_approx(camera_pivot.rotation.x, before.x)
		)
		if not changed:
			await _fail_and_quit(game, "Web camera look " + direction.name + " did not rotate the expected axis.")
			return

		var camera_release := InputEventScreenTouch.new()
		camera_release.index = camera_touch_index
		camera_release.pressed = false
		camera_release.position = camera_drag.position
		controls.call("_input", camera_release)
		camera_touch_index += 1

	print("PASS: Web camera touch drag rotates horizontally and vertically in all four directions.")

	game.queue_free()
	await process_frame
	await process_frame
	print("PASS: Web touch-control fixture released cleanly.")
	quit(0)


func _fail_and_quit(game: Node, message: String) -> void:
	push_error("FAIL: " + message)
	if is_instance_valid(game):
		game.queue_free()
	await process_frame
	await process_frame
	quit(1)


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
