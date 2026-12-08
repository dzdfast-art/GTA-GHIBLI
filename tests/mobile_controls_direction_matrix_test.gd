extends SceneTree

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const MOBILE_CONTROLS_SCRIPT = preload("res://scripts/ui/mobile_controls.gd")
const VIEWPORT_SIZES: Array[Vector2i] = [
	Vector2i(720, 1612),
	Vector2i(1080, 2400),
	Vector2i(1280, 720),
	Vector2i(1920, 1080)
]
const MOVEMENT_ACTIONS: Array[StringName] = [
	&"ui_left", &"ui_right", &"ui_up", &"ui_down"
]

var _test_viewport: SubViewport
var _test_world: Node3D
var _player: CharacterBody3D
var _controls: CanvasLayer
var _joystick: Control
var _camera: Node3D


func _initialize() -> void:
	call_deferred("_run_matrix")


func _run_matrix() -> void:
	for viewport_size in VIEWPORT_SIZES:
		_test_viewport = SubViewport.new()
		_test_viewport.name = "MobileTestViewport_%dx%d" % [viewport_size.x, viewport_size.y]
		_test_viewport.size = viewport_size
		_test_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(_test_viewport)
		await process_frame
		await process_frame

		var actual_size := Vector2i(_test_viewport.get_visible_rect().size)
		if actual_size != viewport_size:
			_fail("SubViewport size mismatch: requested %s, received %s." % [viewport_size, actual_size])
			return

		_build_test_world()
		await process_frame
		await process_frame

		if _joystick == null or _joystick.size.x < 100.0 or _joystick.size.y < 100.0:
			_fail("Joystick layout is unusable at viewport %s." % [viewport_size])
			return

		var movement_passed: bool = await _test_joystick_four_directions()
		if not movement_passed:
			_fail("Four-direction joystick movement failed at viewport %s." % [viewport_size])
			return

		var camera_passed: bool = _test_camera_four_directions()
		if not camera_passed:
			_fail("Four-direction camera look failed at viewport %s." % [viewport_size])
			return

		if not _test_negative_control():
			_fail("Negative control failed at viewport %s." % [viewport_size])
			return

		_cleanup_test_world()

	await process_frame
	print("PASS: joystick movement and camera look verified in four directions at four viewport sizes; unmatched-touch and inverted-direction negative controls passed.")
	quit(0)


func _build_test_world() -> void:
	_test_world = Node3D.new()
	_test_world.name = "MobileDirectionMatrixWorld"
	_test_viewport.add_child(_test_world)

	var floor_body := StaticBody3D.new()
	floor_body.name = "TestFloor"
	_test_world.add_child(floor_body)
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(40.0, 1.0, 40.0)
	floor_collision.shape = floor_shape
	floor_collision.position.y = -0.5
	floor_body.add_child(floor_collision)

	_player = PLAYER_SCENE.instantiate() as CharacterBody3D
	_player.position = Vector3(0.0, 0.95, 0.0)
	_test_world.add_child(_player)

	_controls = MOBILE_CONTROLS_SCRIPT.new() as CanvasLayer
	_test_world.add_child(_controls)
	_joystick = _controls.get_node("HUD/MovementJoystick") as Control
	_camera = _player.get_node("CameraPivot") as Node3D


func _test_joystick_four_directions() -> bool:
	var camera_right := _camera.global_basis.x
	camera_right.y = 0.0
	camera_right = camera_right.normalized()

	var camera_forward := -_camera.global_basis.z
	camera_forward.y = 0.0
	camera_forward = camera_forward.normalized()

	var cases := [
		{"name": "left", "offset": Vector2(-55.0, 0.0), "action": &"ui_left", "expected": -camera_right},
		{"name": "right", "offset": Vector2(55.0, 0.0), "action": &"ui_right", "expected": camera_right},
		{"name": "up", "offset": Vector2(0.0, -55.0), "action": &"ui_up", "expected": camera_forward},
		{"name": "down", "offset": Vector2(0.0, 55.0), "action": &"ui_down", "expected": -camera_forward}
	]

	for case_index in range(cases.size()):
		var test_case: Dictionary = cases[case_index]
		_player.velocity = Vector3.ZERO
		_player.global_position = Vector3(0.0, 0.95, 0.0)
		await physics_frame

		var center: Vector2 = _joystick.get_global_transform_with_canvas() * (_joystick.size * 0.5)
		var finger_index := 51 + case_index
		var touch := InputEventScreenTouch.new()
		touch.index = finger_index
		touch.pressed = true
		touch.position = center
		_joystick.call("_input", touch)

		var drag := InputEventScreenDrag.new()
		drag.index = finger_index
		drag.position = center + test_case["offset"]
		drag.relative = test_case["offset"]
		_joystick.call("_input", drag)

		var action: StringName = test_case["action"]
		if not Input.is_action_pressed(action):
			_release_joystick(finger_index, center + test_case["offset"])
			push_error("Joystick %s did not activate %s." % [test_case["name"], action])
			return false

		var start_position := _player.global_position
		for frame_index in range(30):
			await physics_frame

		var horizontal_displacement := _player.global_position - start_position
		horizontal_displacement.y = 0.0
		var expected_direction: Vector3 = test_case["expected"]
		if not _movement_matches(horizontal_displacement, expected_direction):
			_release_joystick(finger_index, center + test_case["offset"])
			push_error("Joystick %s moved in the wrong direction or did not move far enough: %s." % [
				test_case["name"], horizontal_displacement
			])
			return false

		_release_joystick(finger_index, center + test_case["offset"])
		if Input.is_action_pressed(action):
			push_error("Joystick %s left %s pressed after release." % [test_case["name"], action])
			return false

	return true


func _release_joystick(finger_index: int, release_position: Vector2) -> void:
	var release := InputEventScreenTouch.new()
	release.index = finger_index
	release.pressed = false
	release.position = release_position
	_joystick.call("_input", release)


func _movement_matches(displacement: Vector3, expected_direction: Vector3) -> bool:
	var expected := expected_direction.normalized()
	var horizontal := displacement
	horizontal.y = 0.0
	var forward_distance := horizontal.dot(expected)
	if forward_distance < 0.20:
		return false
	var sideways := horizontal - expected * forward_distance
	return sideways.length() <= maxf(0.55, forward_distance * 0.85)


func _test_camera_four_directions() -> bool:
	var original_yaw := float(_camera.get("_camera_yaw"))
	var original_pitch := float(_camera.get("_camera_pitch"))
	var cases := [
		{"name": "left", "delta": Vector2(-45.0, 0.0), "axis": "yaw", "sign": 1.0},
		{"name": "right", "delta": Vector2(45.0, 0.0), "axis": "yaw", "sign": -1.0},
		{"name": "up", "delta": Vector2(0.0, -45.0), "axis": "pitch", "sign": 1.0},
		{"name": "down", "delta": Vector2(0.0, 45.0), "axis": "pitch", "sign": -1.0}
	]
	var viewport_size := _test_viewport.get_visible_rect().size

	for case_index in range(cases.size()):
		var test_case: Dictionary = cases[case_index]
		_camera.set("_camera_yaw", original_yaw)
		_camera.set("_camera_pitch", original_pitch)
		_camera.call("_apply_camera_rotation")

		var finger_index := 81 + case_index
		var touch := InputEventScreenTouch.new()
		touch.index = finger_index
		touch.pressed = true
		touch.position = Vector2(viewport_size.x * 0.84, viewport_size.y * 0.50)
		_camera.call("_unhandled_input", touch)

		var drag := InputEventScreenDrag.new()
		drag.index = finger_index
		drag.position = touch.position + test_case["delta"]
		drag.relative = test_case["delta"]
		_camera.call("_unhandled_input", drag)

		var delta_value := 0.0
		if test_case["axis"] == "yaw":
			delta_value = wrapf(float(_camera.get("_camera_yaw")) - original_yaw, -PI, PI)
		else:
			delta_value = float(_camera.get("_camera_pitch")) - original_pitch

		if delta_value * float(test_case["sign"]) < 0.02:
			_release_camera(finger_index, drag.position)
			_camera.set("_camera_yaw", original_yaw)
			_camera.set("_camera_pitch", original_pitch)
			_camera.call("_apply_camera_rotation")
			push_error("Camera %s drag did not change %s in the expected direction (delta %.4f)." % [
				test_case["name"], test_case["axis"], delta_value
			])
			return false

		_release_camera(finger_index, drag.position)

	_camera.set("_camera_yaw", original_yaw)
	_camera.set("_camera_pitch", original_pitch)
	_camera.call("_apply_camera_rotation")
	return true


func _release_camera(finger_index: int, release_position: Vector2) -> void:
	var release := InputEventScreenTouch.new()
	release.index = finger_index
	release.pressed = false
	release.position = release_position
	_camera.call("_unhandled_input", release)


func _test_negative_control() -> bool:
	for action in MOVEMENT_ACTIONS:
		if Input.is_action_pressed(action):
			return false

	var center: Vector2 = _joystick.get_global_transform_with_canvas() * (_joystick.size * 0.5)
	var unmatched_drag := InputEventScreenDrag.new()
	unmatched_drag.index = 999
	unmatched_drag.position = center + Vector2(-55.0, 0.0)
	unmatched_drag.relative = Vector2(-55.0, 0.0)
	_joystick.call("_input", unmatched_drag)

	for action in MOVEMENT_ACTIONS:
		if Input.is_action_pressed(action):
			return false

	if _movement_matches(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, 1.0)):
		return false
	return true


func _cleanup_test_world() -> void:
	for action in MOVEMENT_ACTIONS:
		Input.action_release(action)
	if _test_world != null and is_instance_valid(_test_world):
		_test_world.free()
	_test_world = null
	_player = null
	_controls = null
	_joystick = null
	_camera = null
	if _test_viewport != null and is_instance_valid(_test_viewport):
		_test_viewport.free()
	_test_viewport = null


func _fail(message: String) -> void:
	_cleanup_test_world()
	push_error("FAIL: " + message)
	quit(1)
