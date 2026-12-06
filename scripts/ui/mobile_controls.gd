extends CanvasLayer

const JOYSTICK_SCRIPT = preload("res://scripts/ui/virtual_joystick.gd")
const JOYSTICK_SIZE := Vector2(176.0, 176.0)

var _active_actions: Array[StringName] = []
var _mode_label: Label
var _context_button: Button
var _brake_button: Button
var _pedal_button: Button
var _sprint_button: Button
var _steer_left_button: Button
var _steer_right_button: Button
var _attack_button: Button
var _jump_button: Button
var _joystick: Control
var _is_car_mode := false
var _is_bicycle_mode := false
var _bike_steering_mode := "analog"
var _flick_touch_index := -1


func _ready() -> void:
	add_to_group("mobile_controls")
	add_to_group("mobile_hud")
	_register_actions()
	_build_hud()
	call_deferred("_log_qa_joystick_layout")


func _log_qa_joystick_layout() -> void:
	await get_tree().process_frame
	if not OS.is_debug_build() or not is_instance_valid(_joystick):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var joystick_center := _joystick.get_global_transform_with_canvas() * (_joystick.size * 0.5)
	print(
		"GTA_GHIBLI_QA_JOYSTICK center_x=%.2f center_y=%.2f viewport_w=%.2f viewport_h=%.2f"
		% [joystick_center.x, joystick_center.y, viewport_size.x, viewport_size.y]
	)


func _process(_delta: float) -> void:
	if _context_button == null or _is_car_mode or _is_bicycle_mode:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var prompt := "USE"
	var nearest_distance := 4.0
	for bicycle in get_tree().get_nodes_in_group("bicycles"):
		if not bicycle is Node3D:
			continue
		var distance := player.global_position.distance_to((bicycle as Node3D).global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			prompt = "RIDE"
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		if vehicle.is_in_group("bicycles") or not vehicle is Node3D:
			continue
		var distance := player.global_position.distance_to((vehicle as Node3D).global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			prompt = "ENTER"
	for portal in get_tree().get_nodes_in_group("building_portals"):
		if not portal is Node3D:
			continue
		var portal_node := portal as Node3D
		var portal_position := portal_node.global_position
		if bool(portal.get("_is_inside")):
			portal_position += portal.get("room_offset") + Vector3(0.0, 0.9, 3.1)
			if player.global_position.distance_to(portal_position) < nearest_distance:
				nearest_distance = player.global_position.distance_to(portal_position)
				prompt = "EXIT HOUSE"
		elif player.global_position.distance_to(portal_position) < nearest_distance:
			nearest_distance = player.global_position.distance_to(portal_position)
			prompt = "ENTER HOUSE"
	if _context_button.text != prompt:
		_context_button.text = prompt


func _register_actions() -> void:
	var actions := ["vehicle_brake", "bike_pedal", "bike_brake",
		"bike_steer_left", "bike_steer_right", "sprint", "jump", "attack"]
	for action in actions:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	_add_key_binding(&"bike_pedal", KEY_W)
	_add_key_binding(&"bike_brake", KEY_S)
	_add_key_binding(&"bike_steer_left", KEY_A)
	_add_key_binding(&"bike_steer_right", KEY_D)
	_add_key_binding(&"sprint", KEY_SHIFT)


func _add_key_binding(action: StringName, keycode: int) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and event.physical_keycode == keycode:
			return
	var key_event := InputEventKey.new()
	key_event.physical_keycode = keycode
	InputMap.action_add_event(action, key_event)


func _build_hud() -> void:
	var root := Control.new()
	root.name = "HUD"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_mode_label = Label.new()
	_mode_label.text = "ON FOOT"
	_mode_label.position = Vector2(22.0, 18.0)
	_mode_label.add_theme_font_size_override("font_size", 15)
	_mode_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82, 0.92))
	_mode_label.visible = false
	root.add_child(_mode_label)

	_joystick = JOYSTICK_SCRIPT.new() as Control
	_joystick.name = "MovementJoystick"
	_joystick.anchor_left = 0.0
	_joystick.anchor_top = 1.0
	_joystick.anchor_right = 0.0
	_joystick.anchor_bottom = 1.0
	_joystick.offset_left = 22.0
	_joystick.offset_top = -JOYSTICK_SIZE.y - 22.0
	_joystick.offset_right = 22.0 + JOYSTICK_SIZE.x
	_joystick.offset_bottom = -22.0
	_joystick.vector_changed.connect(_on_joystick_vector_changed)
	root.add_child(_joystick)

	_context_button = _make_action_button("USE", Vector2(104.0, 104.0))
	_context_button.name = "ContextAction"
	_set_bottom_right(_context_button, -216.0, -96.0, -128.0, -8.0)
	_context_button.button_down.connect(_press_action.bind(&"interact"))
	_context_button.button_up.connect(_release_action.bind(&"interact"))
	_context_button.tree_exiting.connect(_release_action.bind(&"interact"))
	root.add_child(_context_button)

	_brake_button = _make_action_button("BRAKE", Vector2(88.0, 88.0))
	_brake_button.name = "VehicleBrake"
	_set_bottom_right(_brake_button, -320.0, -112.0, -228.0, -20.0)
	_brake_button.visible = false
	_brake_button.button_down.connect(_on_brake_down)
	_brake_button.button_up.connect(_on_brake_up)
	_brake_button.tree_exiting.connect(_on_brake_up)
	root.add_child(_brake_button)

	_pedal_button = _make_action_button("PEDAL", Vector2(88.0, 88.0))
	_pedal_button.name = "BikePedal"
	_set_bottom_right(_pedal_button, -320.0, -210.0, -228.0, -118.0)
	_pedal_button.visible = false
	_pedal_button.button_down.connect(_press_action.bind(&"bike_pedal"))
	_pedal_button.button_up.connect(_release_action.bind(&"bike_pedal"))
	_pedal_button.tree_exiting.connect(_release_action.bind(&"bike_pedal"))
	root.add_child(_pedal_button)

	_sprint_button = _make_action_button("RUN", Vector2(82.0, 82.0))
	_sprint_button.name = "Sprint"
	_set_bottom_right(_sprint_button, -216.0, -190.0, -130.0, -104.0)
	_sprint_button.button_down.connect(_press_action.bind(&"sprint"))
	_sprint_button.button_up.connect(_release_action.bind(&"sprint"))
	_sprint_button.tree_exiting.connect(_release_action.bind(&"sprint"))
	root.add_child(_sprint_button)

	_steer_left_button = _make_action_button("◀", Vector2(76.0, 76.0))
	_steer_left_button.name = "BikeSteerLeft"
	_set_bottom_left(_steer_left_button, 24.0, -104.0, 100.0, -28.0)
	_steer_left_button.visible = false
	_steer_left_button.button_down.connect(_press_action.bind(&"bike_steer_left"))
	_steer_left_button.button_up.connect(_release_action.bind(&"bike_steer_left"))
	_steer_left_button.tree_exiting.connect(_release_action.bind(&"bike_steer_left"))
	root.add_child(_steer_left_button)

	_steer_right_button = _make_action_button("▶", Vector2(76.0, 76.0))
	_steer_right_button.name = "BikeSteerRight"
	_set_bottom_left(_steer_right_button, 108.0, -104.0, 184.0, -28.0)
	_steer_right_button.visible = false
	_steer_right_button.button_down.connect(_press_action.bind(&"bike_steer_right"))
	_steer_right_button.button_up.connect(_release_action.bind(&"bike_steer_right"))
	_steer_right_button.tree_exiting.connect(_release_action.bind(&"bike_steer_right"))
	root.add_child(_steer_right_button)


	_attack_button = _make_action_button("✊", Vector2(92.0, 92.0))
	_attack_button.name = "Attack"
	_set_bottom_right(_attack_button, -114.0, -292.0, -22.0, -200.0)
	_attack_button.add_theme_font_size_override("font_size", 31)
	_attack_button.button_down.connect(_press_action.bind(&"attack"))
	_attack_button.button_up.connect(_release_action.bind(&"attack"))
	_attack_button.tree_exiting.connect(_release_action.bind(&"attack"))
	root.add_child(_attack_button)

	_jump_button = _make_action_button("↟", Vector2(82.0, 82.0))
	_jump_button.name = "Jump"
	_set_bottom_right(_jump_button, -114.0, -186.0, -32.0, -104.0)
	_jump_button.add_theme_font_size_override("font_size", 29)
	_jump_button.button_down.connect(_press_action.bind(&"jump"))
	_jump_button.button_up.connect(_release_action.bind(&"jump"))
	_jump_button.tree_exiting.connect(_release_action.bind(&"jump"))
	root.add_child(_jump_button)

	_refresh_controls()


func _set_bottom_right(button: Control, left: float, top: float,
		right: float, bottom: float) -> void:
	button.anchor_left = 1.0
	button.anchor_top = 1.0
	button.anchor_right = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = left
	button.offset_top = top
	button.offset_right = right
	button.offset_bottom = bottom


func _set_bottom_left(button: Control, left: float, top: float,
		right: float, bottom: float) -> void:
	button.anchor_left = 0.0
	button.anchor_top = 1.0
	button.anchor_right = 0.0
	button.anchor_bottom = 1.0
	button.offset_left = left
	button.offset_top = top
	button.offset_right = right
	button.offset_bottom = bottom


func set_vehicle_mode(active: bool) -> void:
	_is_car_mode = active
	_is_bicycle_mode = false
	_release_bicycle_actions()
	_refresh_controls()


func set_bicycle_mode(active: bool) -> void:
	_is_bicycle_mode = active
	_is_car_mode = active
	_flick_touch_index = -1
	if not active:
		_release_bicycle_actions()
	_refresh_controls()


func set_bike_steering_mode(mode: String) -> void:
	if not ["analog", "buttons", "flick"].has(mode):
		mode = "analog"
	_bike_steering_mode = mode
	_refresh_controls()


func _refresh_controls() -> void:
	if _is_car_mode or _is_bicycle_mode:
		_clear_player_mobile_input()
	if _mode_label == null:
		return
	if _is_bicycle_mode:
		_release_action(&"attack")
		_release_action(&"jump")
		_release_action(&"sprint")
		_mode_label.text = "CYCLING"
		_context_button.text = "EXIT BIKE"
		_brake_button.text = "BRAKE / REV"
		_joystick.visible = _bike_steering_mode == "analog"
		_steer_left_button.visible = _bike_steering_mode == "buttons"
		_steer_right_button.visible = _bike_steering_mode == "buttons"
		_pedal_button.visible = true
		_brake_button.visible = true
		_sprint_button.visible = false
		_attack_button.visible = false
		_jump_button.visible = false
	elif _is_car_mode:
		_release_action(&"attack")
		_release_action(&"jump")
		_release_action(&"sprint")
		_mode_label.text = "DRIVING"
		_context_button.text = "EXIT"
		_brake_button.text = "BRAKE"
		_joystick.visible = true
		_steer_left_button.visible = false
		_steer_right_button.visible = false
		_pedal_button.visible = false
		_brake_button.visible = true
		_sprint_button.visible = false
		_attack_button.visible = false
		_jump_button.visible = false
	else:
		_mode_label.text = "ON FOOT"
		_context_button.text = "USE"
		_brake_button.text = "BRAKE"
		_joystick.visible = true
		_steer_left_button.visible = false
		_steer_right_button.visible = false
		_pedal_button.visible = false
		_brake_button.visible = false
		_sprint_button.visible = true
		_attack_button.visible = true
		_jump_button.visible = true
	if _joystick != null:
		_joystick.call("_reset_stick")


func _on_joystick_vector_changed(value: Vector2) -> void:
	if _is_bicycle_mode:
		_clear_player_mobile_input()
		_set_action(&"bike_steer_left", value.x < -0.12)
		_set_action(&"bike_steer_right", value.x > 0.12)
		return
	if _is_car_mode:
		_clear_player_mobile_input()
	else:
		var player := get_tree().get_first_node_in_group("player")
		if player != null and player.has_method("set_mobile_movement_input"):
			player.call("set_mobile_movement_input", value)
	_set_action(&"ui_left", value.x < -0.12)
	_set_action(&"ui_right", value.x > 0.12)
	_set_action(&"ui_up", value.y < -0.12)
	_set_action(&"ui_down", value.y > 0.12)
	if OS.is_debug_build():
		print(
			"GTA_GHIBLI_QA_JOYSTICK_ACTIONS x=%.3f y=%.3f up=%s down=%s left=%s right=%s"
			% [value.x, value.y, Input.is_action_pressed("ui_up"),
				Input.is_action_pressed("ui_down"), Input.is_action_pressed("ui_left"),
				Input.is_action_pressed("ui_right")]
		)
		var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
		var player_physics := is_instance_valid(player) and player.is_physics_processing()
		var player_process_mode := int(player.process_mode) if is_instance_valid(player) else -1
		var player_driving := bool(player.get("is_driving")) if is_instance_valid(player) else false
		print(
			"GTA_GHIBLI_QA_CONTROL_STATE tree_paused=%s player_found=%s player_physics=%s player_process_mode=%d player_driving=%s time_scale=%.3f"
			% [get_tree().paused, is_instance_valid(player), player_physics,
				player_process_mode, player_driving, Engine.time_scale]
		)


func _clear_player_mobile_input() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if player.has_method("clear_mobile_movement_input"):
		player.call("clear_mobile_movement_input")
	elif player.has_method("set_mobile_movement_input"):
		player.call("set_mobile_movement_input", Vector2.ZERO)


func _on_brake_down() -> void:
	_press_action(&"bike_brake" if _is_bicycle_mode else &"vehicle_brake")


func _on_brake_up() -> void:
	_release_action(&"bike_brake" if _is_bicycle_mode else &"vehicle_brake")


func _input(event: InputEvent) -> void:
	if not _is_bicycle_mode or _bike_steering_mode != "flick":
		return
	var screen_width := get_viewport().get_visible_rect().size.x
	if event is InputEventScreenTouch:
		if event.pressed:
			if _flick_touch_index == -1 and event.position.x < screen_width * 0.60:
				_flick_touch_index = event.index
		elif event.index == _flick_touch_index:
			_flick_touch_index = -1
			_set_action(&"bike_steer_left", false)
			_set_action(&"bike_steer_right", false)
	elif event is InputEventScreenDrag and event.index == _flick_touch_index:
		if absf(event.relative.x) > 3.0:
			_set_action(&"bike_steer_left", event.relative.x < 0.0)
			_set_action(&"bike_steer_right", event.relative.x > 0.0)


func _release_bicycle_actions() -> void:
	for action in [&"bike_pedal", &"bike_brake", &"bike_steer_left", &"bike_steer_right"]:
		_set_action(action, false)


func _set_action(action: StringName, pressed: bool) -> void:
	if pressed:
		if not _active_actions.has(action):
			_active_actions.append(action)
			Input.action_press(action)
	elif _active_actions.has(action):
		_active_actions.erase(action)
		Input.action_release(action)


func _press_action(action: StringName) -> void:
	_set_action(action, true)


func _release_action(action: StringName) -> void:
	_set_action(action, false)


func _make_action_button(caption: String, button_size: Vector2) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = button_size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90, 0.98))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.90, 0.58, 1.0))
	button.add_theme_stylebox_override("normal", _button_style(Color(0.035, 0.045, 0.055, 0.58)))
	button.add_theme_stylebox_override("hover", _button_style(Color(0.12, 0.14, 0.15, 0.76)))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.48, 0.36, 0.18, 0.88)))
	button.add_theme_stylebox_override("focus", _button_style(Color(0.035, 0.045, 0.055, 0.58)))
	return button


func _button_style(fill_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill_color
	style.border_color = Color(0.76, 0.79, 0.78, 0.72)
	style.set_border_width_all(3)
	style.set_corner_radius_all(48)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.46)
	style.shadow_size = 7
	return style


func _exit_tree() -> void:
	_clear_player_mobile_input()
	for action in _active_actions:
		Input.action_release(action)
	_active_actions.clear()


func set_controls_preferences(scale_value: float, opacity_value: float) -> void:
	var hud := get_node_or_null("HUD") as Control
	if hud == null:
		return
	hud.modulate.a = clampf(opacity_value, 0.35, 1.0)
	for node_name in ["MovementJoystick", "ContextAction", "VehicleBrake",
			"BikePedal", "Sprint", "BikeSteerLeft", "BikeSteerRight", "Attack", "Jump"]:
		var control := hud.get_node_or_null(node_name) as Control
		if control == null:
			continue
		control.pivot_offset = control.size * 0.5
		var safe_scale := clampf(scale_value, 0.75, 1.35)
		control.scale = Vector2(safe_scale, safe_scale)
