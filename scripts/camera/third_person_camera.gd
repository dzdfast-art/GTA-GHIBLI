extends Node3D

## Touch-drag camera restricted to the far-right area to avoid joystick overlap.
## This pivot is top-level: player yaw cannot rotate the camera transform.
## Its world position follows the player independently of the player's rotation.

@export_range(0.001, 0.03, 0.001) var look_sensitivity: float = 0.006
@export var initial_yaw_offset: float = 0.0
@export_range(10.0, 85.0, 1.0) var look_down_limit_degrees: float = 55.0
@export_range(10.0, 85.0, 1.0) var look_up_limit_degrees: float = 35.0

var _active_touch_index: int = -1
var _mouse_look_active: bool = false
var _camera_yaw: float = 0.0
var _camera_pitch: float = 0.0
var _followed_body: Node3D


func _ready() -> void:
	_followed_body = get_parent() as Node3D
	# Detach the camera transform from the rotating CharacterBody3D while
	# retaining an explicit positional follow. This prevents parent yaw from
	# changing the camera basis between physics and render callbacks.
	set_as_top_level(true)
	process_physics_priority = 1
	add_to_group("third_person_cameras")
	_camera_yaw = wrapf(global_rotation.y + initial_yaw_offset, -PI, PI)
	_camera_pitch = global_rotation.x
	_update_follow_position()
	_apply_camera_rotation()
	if get_window() != null and not get_window().focus_exited.is_connected(_reset_look_capture):
		get_window().focus_exited.connect(_reset_look_capture)

	var spring_arm: SpringArm3D = $SpringArm3D
	if _followed_body is CollisionObject3D:
		spring_arm.add_excluded_object((_followed_body as CollisionObject3D).get_rid())


func _physics_process(_delta: float) -> void:
	# Position follows the player's completed physics step. Rotation is only
	# written when look input changes yaw/pitch, avoiding redundant updates.
	_update_follow_position()


func _update_follow_position() -> void:
	if is_instance_valid(_followed_body):
		global_position = _followed_body.global_position + Vector3(0.0, 1.75, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.index == _active_touch_index and (event.canceled or not event.pressed):
			_reset_look_capture()
		elif event.pressed and not event.canceled:
			var screen_width: float = get_viewport().get_visible_rect().size.x
			if _active_touch_index == -1 and event.position.x >= screen_width * 0.72:
				_active_touch_index = event.index

	elif event is InputEventScreenDrag:
		if event.index == _active_touch_index:
			_apply_look(event.relative)

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_mouse_look_active = event.pressed

	elif event is InputEventMouseMotion and _mouse_look_active:
		_apply_look(event.screen_relative)


func _apply_look(pointer_delta: Vector2) -> void:
	_camera_yaw = wrapf(_camera_yaw - pointer_delta.x * look_sensitivity, -PI, PI)
	_camera_pitch = clampf(
		_camera_pitch - pointer_delta.y * look_sensitivity,
		-deg_to_rad(look_down_limit_degrees),
		deg_to_rad(look_up_limit_degrees)
	)
	_apply_camera_rotation()


func _apply_camera_rotation() -> void:
	global_rotation = Vector3(_camera_pitch, _camera_yaw, 0.0)


func _reset_look_capture() -> void:
	_active_touch_index = -1
	_mouse_look_active = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_reset_look_capture()
