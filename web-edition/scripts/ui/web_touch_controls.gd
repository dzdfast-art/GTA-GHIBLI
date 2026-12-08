extends CanvasLayer
class_name WebTouchControls

const JOYSTICK_RADIUS := 66.0
const JOYSTICK_DEADZONE := 0.12
const JOYSTICK_CENTER_X := 110.0
const JOYSTICK_BOTTOM_OFFSET := 110.0

const MOVE_ACTIONS := [&"move_left", &"move_right", &"move_forward", &"move_back"]

var _player: Node3D
var _move_touch_index: int = -1
var _camera_touch_index: int = -1
var _move_origin := Vector2.ZERO
var _move_vector := Vector2.ZERO
var _knob_offset := Vector2.ZERO
var _base_panel: Panel
var _knob_panel: Panel


func _ready() -> void:
	layer = 10
	_create_visuals()
	_layout_visuals()
	_publish_move_vector()


func set_player(player: Node3D) -> void:
	_player = player


func get_joystick_center() -> Vector2:
	var viewport_size := get_viewport().get_visible_rect().size
	return Vector2(
		minf(JOYSTICK_CENTER_X, viewport_size.x * 0.24),
		maxf(110.0, viewport_size.y - JOYSTICK_BOTTOM_OFFSET)
	)


func get_move_vector() -> Vector2:
	return _move_vector


func _process(_delta: float) -> void:
	if _move_touch_index == -1:
		_move_origin = get_joystick_center()
		_knob_offset = Vector2.ZERO
	_layout_visuals()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_begin_touch(touch.index, touch.position)
		else:
			_end_touch(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _move_touch_index:
			_update_joystick(drag.position)
			get_viewport().set_input_as_handled()
		elif drag.index == _camera_touch_index:
			if is_instance_valid(_player) and _player.has_method("apply_camera_look"):
				_player.call("apply_camera_look", drag.relative)
			get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	_release_movement_actions()


func _begin_touch(index: int, position: Vector2) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	if _move_touch_index == -1 and position.x <= viewport_size.x * 0.45:
		_move_touch_index = index
		_move_origin = position
		_knob_offset = Vector2.ZERO
		_update_joystick(position)
		get_viewport().set_input_as_handled()
		return
	if _camera_touch_index == -1 and position.x >= viewport_size.x * 0.55:
		_camera_touch_index = index
		get_viewport().set_input_as_handled()


func _end_touch(index: int) -> void:
	if index == _move_touch_index:
		_move_touch_index = -1
		_move_vector = Vector2.ZERO
		_knob_offset = Vector2.ZERO
		_release_movement_actions()
		_publish_move_vector()
		_layout_visuals()
		get_viewport().set_input_as_handled()
	elif index == _camera_touch_index:
		_camera_touch_index = -1
		get_viewport().set_input_as_handled()


func _update_joystick(position: Vector2) -> void:
	var offset := position - _move_origin
	if offset.length() > JOYSTICK_RADIUS:
		offset = offset.normalized() * JOYSTICK_RADIUS
	_knob_offset = offset
	_move_vector = offset / JOYSTICK_RADIUS
	if _move_vector.length() < JOYSTICK_DEADZONE:
		_move_vector = Vector2.ZERO
	_set_action_strength(&"move_left", maxf(-_move_vector.x, 0.0))
	_set_action_strength(&"move_right", maxf(_move_vector.x, 0.0))
	_set_action_strength(&"move_forward", maxf(-_move_vector.y, 0.0))
	_set_action_strength(&"move_back", maxf(_move_vector.y, 0.0))
	_publish_move_vector()
	_layout_visuals()


func _set_action_strength(action: StringName, strength: float) -> void:
	if strength > 0.001:
		Input.action_press(action, clampf(strength, 0.0, 1.0))
	else:
		Input.action_release(action)


func _release_movement_actions() -> void:
	for action in MOVE_ACTIONS:
		Input.action_release(action)


func _create_visuals() -> void:
	var overlay := Control.new()
	overlay.name = "TouchOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	_base_panel = Panel.new()
	_base_panel.name = "MovementJoystickBase"
	_base_panel.size = Vector2(JOYSTICK_RADIUS * 2.0, JOYSTICK_RADIUS * 2.0)
	_base_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base_panel.add_theme_stylebox_override(
		"panel",
		_make_disc_style(Color(0.05, 0.07, 0.09, 0.24), Color(1.0, 1.0, 1.0, 0.48), 3, JOYSTICK_RADIUS)
	)
	overlay.add_child(_base_panel)

	_knob_panel = Panel.new()
	_knob_panel.name = "MovementJoystickKnob"
	_knob_panel.size = Vector2(58.0, 58.0)
	_knob_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_knob_panel.add_theme_stylebox_override(
		"panel",
		_make_disc_style(Color(0.94, 0.92, 0.84, 0.52), Color(0.08, 0.10, 0.12, 0.68), 2, 29)
	)
	overlay.add_child(_knob_panel)


func _make_disc_style(fill: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	return style


func _layout_visuals() -> void:
	if not is_instance_valid(_base_panel) or not is_instance_valid(_knob_panel):
		return
	_base_panel.position = _move_origin - Vector2(JOYSTICK_RADIUS, JOYSTICK_RADIUS)
	_knob_panel.position = _move_origin + _knob_offset - _knob_panel.size * 0.5


func _publish_move_vector() -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval(
		"window.__GTA_GHIBLI_AUDIT = window.__GTA_GHIBLI_AUDIT || {};"
		+ "window.__GTA_GHIBLI_AUDIT.moveX = " + str(_move_vector.x) + ";"
		+ "window.__GTA_GHIBLI_AUDIT.moveY = " + str(_move_vector.y) + ";"
	)
