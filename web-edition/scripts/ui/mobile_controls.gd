extends CanvasLayer
class_name GhibliWebMobileControls

signal interaction_requested
signal map_requested

const JOYSTICK_RADIUS := 54.0
const DEADZONE := 0.18
const JOYSTICK_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_forward", &"move_back"]

var _joystick_base: Panel
var _joystick_knob: Panel
var _action_buttons: Array[Button] = []
var _joystick_touch_index := -1
var _button_touch_actions: Dictionary = {}
var _active_actions: Dictionary = {}


func _ready() -> void:
	layer = 5
	_build_controls()


func _build_controls() -> void:
	var hud := Control.new()
	hud.name = "HUD"
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)

	_joystick_base = Panel.new()
	_joystick_base.name = "MovementJoystick"
	_joystick_base.custom_minimum_size = Vector2(152.0, 152.0)
	_joystick_base.anchor_left = 0.0
	_joystick_base.anchor_top = 1.0
	_joystick_base.anchor_right = 0.0
	_joystick_base.anchor_bottom = 1.0
	_joystick_base.offset_left = 22.0
	_joystick_base.offset_top = -174.0
	_joystick_base.offset_right = 174.0
	_joystick_base.offset_bottom = -22.0
	_joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joystick_base.add_theme_stylebox_override("panel", _make_style(
		Color(0.018, 0.030, 0.038, 0.56), Color(0.92, 0.88, 0.76, 0.78), 76
	))
	hud.add_child(_joystick_base)

	_joystick_knob = Panel.new()
	_joystick_knob.name = "Knob"
	_joystick_knob.position = Vector2(52.0, 52.0)
	_joystick_knob.size = Vector2(48.0, 48.0)
	_joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joystick_knob.add_theme_stylebox_override("panel", _make_style(
		Color(0.91, 0.86, 0.72, 0.94), Color(0.12, 0.14, 0.15, 0.92), 48
	))
	_joystick_base.add_child(_joystick_knob)

	var buttons := Control.new()
	buttons.name = "ActionButtons"
	buttons.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(buttons)

	_create_action_button(buttons, "Map", "MAP", &"toggle_map", -184.0, -184.0)
	_create_action_button(buttons, "Jump", "JUMP", &"jump", -100.0, -184.0)
	_create_action_button(buttons, "Sprint", "RUN", &"sprint", -184.0, -100.0)
	_create_action_button(buttons, "Interact", "USE", &"interact", -100.0, -100.0)


func _create_action_button(parent: Control, node_name: String, caption: String,
		action: StringName, left_offset: float, top_offset: float) -> void:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.custom_minimum_size = Vector2(74.0, 74.0)
	button.anchor_left = 1.0
	button.anchor_top = 1.0
	button.anchor_right = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = left_offset
	button.offset_top = top_offset
	button.offset_right = left_offset + 74.0
	button.offset_bottom = top_offset + 74.0
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88, 0.98))
	button.add_theme_stylebox_override("normal", _make_style(
		Color(0.025, 0.040, 0.050, 0.78), Color(0.77, 0.68, 0.48, 0.82), 42
	))
	button.add_theme_stylebox_override("pressed", _make_style(
		Color(0.40, 0.29, 0.14, 0.92), Color(1.0, 0.84, 0.48, 1.0), 42
	))
	button.set_meta("action", action)
	parent.add_child(button)
	_action_buttons.append(button)


func _make_style(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	return style


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _button_touch_actions.has(touch.index) or _joystick_touch_index == touch.index:
				return
			var button := _button_at(touch.position)
			if button != null:
				var action := StringName(button.get_meta("action"))
				_button_touch_actions[touch.index] = button
				button.set_pressed_no_signal(true)
				_handle_button_press(action)
				get_viewport().set_input_as_handled()
			elif _joystick_touch_index == -1 and _joystick_base.get_global_rect().has_point(touch.position):
				_joystick_touch_index = touch.index
				_update_joystick(touch.position)
				get_viewport().set_input_as_handled()
		else:
			if _button_touch_actions.has(touch.index):
				var button := _button_touch_actions[touch.index] as Button
				var action := StringName(button.get_meta("action"))
				button.set_pressed_no_signal(false)
				_handle_button_release(action)
				_button_touch_actions.erase(touch.index)
				get_viewport().set_input_as_handled()
			elif touch.index == _joystick_touch_index:
				_joystick_touch_index = -1
				_reset_joystick()
				get_viewport().set_input_as_handled()

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _joystick_touch_index:
			_update_joystick(drag.position)
			get_viewport().set_input_as_handled()
		elif _button_touch_actions.has(drag.index):
			get_viewport().set_input_as_handled()


func _button_at(position: Vector2) -> Button:
	for button in _action_buttons:
		if button.get_global_rect().has_point(position):
			return button
	return null


func _update_joystick(position: Vector2) -> void:
	var rect := _joystick_base.get_global_rect()
	var center := rect.position + rect.size * 0.5
	var offset := (position - center).limit_length(JOYSTICK_RADIUS)
	var vector := offset / JOYSTICK_RADIUS
	_joystick_knob.position = rect.size * 0.5 + offset - _joystick_knob.size * 0.5
	_set_action(&"move_left", vector.x < -DEADZONE)
	_set_action(&"move_right", vector.x > DEADZONE)
	_set_action(&"move_forward", vector.y < -DEADZONE)
	_set_action(&"move_back", vector.y > DEADZONE)


func _reset_joystick() -> void:
	_joystick_knob.position = (_joystick_base.size - _joystick_knob.size) * 0.5
	for action in JOYSTICK_ACTIONS:
		_set_action(action, false)


func _handle_button_press(action: StringName) -> void:
	if action == &"interact":
		interaction_requested.emit()
	elif action == &"toggle_map":
		map_requested.emit()
	else:
		_set_action(action, true)


func _handle_button_release(action: StringName) -> void:
	if action != &"interact" and action != &"toggle_map":
		_set_action(action, false)


func _set_action(action: StringName, pressed: bool) -> void:
	if pressed:
		if not _active_actions.has(action):
			_active_actions[action] = true
			Input.action_press(action)
	elif _active_actions.has(action):
		_active_actions.erase(action)
		Input.action_release(action)


func _exit_tree() -> void:
	for action in _active_actions.keys():
		Input.action_release(StringName(action))
	_active_actions.clear()
	_button_touch_actions.clear()
	_joystick_touch_index = -1
