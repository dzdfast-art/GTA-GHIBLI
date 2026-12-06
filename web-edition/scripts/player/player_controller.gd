extends CharacterBody3D
class_name GhibliPlayerController

signal prompt_changed(text: String)
signal map_toggled
signal vehicle_state_changed(is_driving: bool, vehicle_name: String)

@export var walk_speed: float = 6.0
@export var sprint_multiplier: float = 1.55
@export var jump_velocity: float = 7.0
@export var gravity: float = 19.0

var _camera_pivot: Node3D
var _spring_arm: SpringArm3D
var _visual: MeshInstance3D
var _orbiting: bool = false
var _current_target: Node3D
var _driven_vehicle: Node3D
var _camera_sensitivity: float = 0.0045

# A left-side pointer owns movement; a right-side pointer owns camera orbit.
# Pointer IDs are kept separate so a second finger cannot steal the joystick.
var _left_touch_index: int = -1
var _right_touch_index: int = -1
var _left_touch_origin: Vector2 = Vector2.ZERO
var _touch_axis: Vector2 = Vector2.ZERO
var _right_touch_mode: String = "camera"


func _ready() -> void:
	_register_input_actions()
	_create_character()
	_create_camera()
	collision_layer = 1
	collision_mask = 1


func _process(_delta: float) -> void:
	if _driven_vehicle != null:
		prompt_changed.emit("E — Exit vehicle")
		return
	_current_target = _find_nearest_target()
	if _current_target == null:
		prompt_changed.emit("WASD — Move   Shift — Run   Space — Jump   E — Interact")
	elif _current_target.is_in_group("drivable_vehicles"):
		prompt_changed.emit("E — Enter " + str(_current_target.call("get_vehicle_label")))
	else:
		prompt_changed.emit("E — " + str(_current_target.get("display_name")))


func _physics_process(delta: float) -> void:
	if _driven_vehicle != null:
		global_position = _driven_vehicle.global_position
		velocity = Vector3.ZERO
		_camera_pivot.global_position = global_position + Vector3(0.0, 1.55, 0.0)
		return

	# Keep the orbit pivot translated with the player but independent of player yaw.
	_camera_pivot.global_position = global_position + Vector3(0.0, 1.55, 0.0)
	var input_axis := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if _left_touch_index >= 0:
		input_axis = _touch_axis

	var camera_forward := -_camera_pivot.global_basis.z
	var camera_right := _camera_pivot.global_basis.x
	camera_forward.y = 0.0
	camera_right.y = 0.0
	camera_forward = camera_forward.normalized()
	camera_right = camera_right.normalized()
	var move_direction := camera_right * input_axis.x - camera_forward * input_axis.y
	if move_direction.length_squared() > 1.0:
		move_direction = move_direction.normalized()

	var speed := walk_speed
	if Input.is_action_pressed("sprint"):
		speed *= sprint_multiplier

	velocity.x = move_toward(velocity.x, move_direction.x * speed, 22.0 * delta)
	velocity.z = move_toward(velocity.z, move_direction.z * speed, 22.0 * delta)
	if is_on_floor():
		if Input.is_action_just_pressed("jump"):
			velocity.y = jump_velocity
		else:
			velocity.y = 0.0
	else:
		velocity.y -= gravity * delta

	if move_direction.length_squared() > 0.002:
		var target_angle := atan2(-move_direction.x, -move_direction.z)
		rotation.y = lerp_angle(rotation.y, target_angle, clampf(13.0 * delta, 0.0, 1.0))
	move_and_slide()
	_camera_pivot.global_position = global_position + Vector3(0.0, 1.55, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var half_width := get_viewport().get_visible_rect().size.x * 0.5
		if touch.pressed:
			if touch.position.x < half_width and _left_touch_index == -1:
				_left_touch_index = touch.index
				_left_touch_origin = touch.position
				_touch_axis = Vector2.ZERO
			elif touch.position.x >= half_width and _right_touch_index == -1:
				_right_touch_index = touch.index
				var viewport_size := get_viewport().get_visible_rect().size
				if touch.position.x >= viewport_size.x - 112.0 and touch.position.y >= viewport_size.y - 168.0:
					_right_touch_mode = "jump"
					Input.action_press("jump")
				elif touch.position.x >= viewport_size.x - 112.0 and touch.position.y >= viewport_size.y - 286.0:
					_right_touch_mode = "interact"
					_try_interact()
				else:
					_right_touch_mode = "camera"
		else:
			if touch.index == _left_touch_index:
				_left_touch_index = -1
				_touch_axis = Vector2.ZERO
			if touch.index == _right_touch_index:
				if _right_touch_mode == "jump":
					Input.action_release("jump")
				_right_touch_index = -1
				_right_touch_mode = "camera"
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _left_touch_index:
			var drag_vector := (drag.position - _left_touch_origin) / 72.0
			_touch_axis = Vector2(
				clampf(drag_vector.x, -1.0, 1.0),
				clampf(drag_vector.y, -1.0, 1.0)
			)
			if _touch_axis.length_squared() > 1.0:
				_touch_axis = _touch_axis.normalized()
			get_viewport().set_input_as_handled()
		elif drag.index == _right_touch_index and _right_touch_mode == "camera":
			_camera_pivot.rotate_y(-drag.relative.x * _camera_sensitivity)
			_camera_pivot.rotation.x = clampf(
				_camera_pivot.rotation.x - drag.relative.y * _camera_sensitivity,
				-0.72,
				0.32
			)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_RIGHT:
			_orbiting = mouse_button.pressed
			get_viewport().set_input_as_handled()
		elif mouse_button.button_index == MOUSE_BUTTON_WHEEL_UP and mouse_button.pressed:
			_spring_arm.spring_length = maxf(3.0, _spring_arm.spring_length - 0.5)
		elif mouse_button.button_index == MOUSE_BUTTON_WHEEL_DOWN and mouse_button.pressed:
			_spring_arm.spring_length = minf(10.0, _spring_arm.spring_length + 0.5)
	elif event is InputEventMouseMotion and _orbiting:
		var motion := event as InputEventMouseMotion
		_camera_pivot.rotate_y(-motion.relative.x * _camera_sensitivity)
		_camera_pivot.rotation.x = clampf(
			_camera_pivot.rotation.x - motion.relative.y * _camera_sensitivity,
			-0.72,
			0.32
		)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		_try_interact()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_map"):
		map_toggled.emit()
		get_viewport().set_input_as_handled()


func get_browser_telemetry() -> Dictionary:
	var camera_forward := -_camera_pivot.global_basis.z
	var camera_right := _camera_pivot.global_basis.x
	camera_forward.y = 0.0
	camera_right.y = 0.0
	camera_forward = camera_forward.normalized()
	camera_right = camera_right.normalized()
	return {
		"player_position": [global_position.x, global_position.y, global_position.z],
		"camera_forward": [camera_forward.x, camera_forward.y, camera_forward.z],
		"camera_right": [camera_right.x, camera_right.y, camera_right.z],
		"player_velocity": [velocity.x, velocity.y, velocity.z],
		"player_yaw": rotation.y,
		"camera_yaw": _camera_pivot.rotation.y if _camera_pivot != null else 0.0,
		"camera_pitch": _camera_pivot.rotation.x if _camera_pivot != null else 0.0,
		"camera_zoom": _spring_arm.spring_length if _spring_arm != null else 0.0,
		"touch_left_active": _left_touch_index >= 0,
		"touch_right_active": _right_touch_index >= 0,
		"touch_axis": [_touch_axis.x, _touch_axis.y],
		"is_driving": _driven_vehicle != null
	}


func _try_interact() -> void:
	if _driven_vehicle != null:
		_exit_vehicle()
		return

	var target := _find_nearest_target()
	if target == null:
		return
	if target.is_in_group("drivable_vehicles"):
		_enter_vehicle(target)
	elif target.has_method("activate"):
		target.call("activate")


func _enter_vehicle(vehicle: Node3D) -> void:
	_driven_vehicle = vehicle
	if vehicle.has_method("set_driven"):
		vehicle.call("set_driven", true)
	_visual.visible = false
	vehicle_state_changed.emit(true, str(vehicle.call("get_vehicle_label")))


func _exit_vehicle() -> void:
	if _driven_vehicle == null:
		return
	var vehicle := _driven_vehicle
	if vehicle.has_method("set_driven"):
		vehicle.call("set_driven", false)
	global_position = vehicle.global_position + vehicle.global_basis.x * 2.4 + Vector3(0.0, 0.03, 0.0)
	_driven_vehicle = null
	_visual.visible = true
	vehicle_state_changed.emit(false, "")


func _find_nearest_target() -> Node3D:
	var nearest: Node3D
	var nearest_distance := 3.6
	var candidates: Array[Node] = []
	candidates.append_array(get_tree().get_nodes_in_group("interactables"))
	candidates.append_array(get_tree().get_nodes_in_group("drivable_vehicles"))
	for candidate in candidates:
		if not candidate is Node3D or not is_instance_valid(candidate):
			continue
		var target := candidate as Node3D
		var distance := global_position.distance_to(target.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = target
	return nearest


func _register_input_actions() -> void:
	_bind_key("move_forward", KEY_W)
	_bind_key("move_back", KEY_S)
	_bind_key("move_left", KEY_A)
	_bind_key("move_right", KEY_D)
	_bind_key("jump", KEY_SPACE)
	_bind_key("sprint", KEY_SHIFT)
	_bind_key("interact", KEY_E)
	_bind_key("toggle_map", KEY_M)
	_bind_key("vehicle_brake", KEY_CTRL)


func _bind_key(action_name: StringName, key_code: int) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for existing in InputMap.action_get_events(action_name):
		if existing is InputEventKey and (existing as InputEventKey).physical_keycode == key_code:
			return
	var key_event := InputEventKey.new()
	key_event.physical_keycode = key_code
	InputMap.action_add_event(action_name, key_event)


func _create_character() -> void:
	var shape_node := CollisionShape3D.new()
	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 0.38
	capsule_shape.height = 1.8
	shape_node.shape = capsule_shape
	shape_node.position.y = 0.9
	add_child(shape_node)

	_visual = MeshInstance3D.new()
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.38
	capsule_mesh.height = 1.8
	_visual.mesh = capsule_mesh
	_visual.position.y = 0.9
	_visual.material_override = _make_material(Color(0.90, 0.89, 0.81))
	add_child(_visual)

	var trousers := MeshInstance3D.new()
	var trousers_mesh := CapsuleMesh.new()
	trousers_mesh.radius = 0.34
	trousers_mesh.height = 0.9
	trousers.mesh = trousers_mesh
	trousers.position = Vector3(0.0, 0.44, 0.0)
	trousers.material_override = _make_material(Color(0.12, 0.25, 0.49))
	_visual.add_child(trousers)


func _create_camera() -> void:
	_camera_pivot = Node3D.new()
	_camera_pivot.name = "CameraPivot"
	_camera_pivot.position = Vector3(0.0, 1.55, 0.0)
	_camera_pivot.rotation.x = -0.16
	add_child(_camera_pivot)
	# Set top_level only after the pivot enters the scene tree. This avoids
	# querying global_position/global_transform before it has a world transform.
	_camera_pivot.top_level = true
	_camera_pivot.global_position = global_position + Vector3(0.0, 1.55, 0.0)

	_spring_arm = SpringArm3D.new()
	_spring_arm.spring_length = 6.5
	_spring_arm.margin = 0.25
	_spring_arm.collision_mask = 1
	_camera_pivot.add_child(_spring_arm)

	var camera := Camera3D.new()
	camera.current = true
	camera.fov = 68.0
	_spring_arm.add_child(camera)


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material
