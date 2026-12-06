extends CharacterBody3D

@export var move_speed: float = 5.0
@export var acceleration: float = 18.0
@export var gravity: float = 18.0
@export var turn_speed: float = 12.0
@export var jump_velocity: float = 6.2
@export var sprint_multiplier: float = 1.45

var is_driving := false
var _jump_was_pressed := false
var _qa_telemetry_elapsed := 0.0
var _mobile_movement_input := Vector2.ZERO
var _mobile_movement_active := false
var _movement_locked := false
var _qa_physics_tick_count := 0
const MOBILE_RELEASE_BUFFER_TICKS := 6
var _mobile_release_pending := false
var _mobile_release_ticks_remaining := 0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var player_camera: Camera3D = get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D

func _ready() -> void:
	add_to_group("player")
	for action in ["jump", "attack", "sprint"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)

func set_movement_locked(locked: bool) -> void:
	_movement_locked = locked
	if locked:
		clear_mobile_movement_input()
		velocity.x = 0.0
		velocity.z = 0.0
		for action in [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]:
			Input.action_release(action)
	if OS.is_debug_build():
		print(
			"GTA_GHIBLI_QA_PLAYER_LOCK locked=%s physics=%s"
			% [_movement_locked, is_physics_processing()]
		)


func clear_mobile_movement_input() -> void:
	_mobile_movement_input = Vector2.ZERO
	_mobile_movement_active = false
	_mobile_release_pending = false
	_mobile_release_ticks_remaining = 0


func get_mobile_release_buffer_ticks() -> int:
	return _mobile_release_ticks_remaining


func is_movement_locked() -> bool:
	return _movement_locked


func get_physics_tick_count() -> int:
	return _qa_physics_tick_count


func set_mobile_movement_input(value: Vector2) -> void:
	var next_input := Vector2.ZERO if _movement_locked else value.limit_length(1.0)
	if _movement_locked:
		clear_mobile_movement_input()
	elif next_input.length_squared() >= 0.0144:
		_mobile_movement_input = next_input
		_mobile_movement_active = true
		_mobile_release_pending = false
		_mobile_release_ticks_remaining = MOBILE_RELEASE_BUFFER_TICKS
	elif _mobile_movement_active:
		# Keep the last analog direction until physics has consumed the touch.
		# Android can deliver down/drag/up together after a long frame stall.
		_mobile_release_pending = true
		_mobile_release_ticks_remaining = MOBILE_RELEASE_BUFFER_TICKS
	else:
		clear_mobile_movement_input()
	if OS.is_debug_build():
		print(
			"GTA_GHIBLI_QA_MOBILE_INPUT x=%.3f y=%.3f active=%s release_buffer=%d"
			% [_mobile_movement_input.x, _mobile_movement_input.y,
				_mobile_movement_active, _mobile_release_ticks_remaining]
		)


func get_mobile_movement_input() -> Vector2:
	return _mobile_movement_input if _mobile_movement_active and not _movement_locked else Vector2.ZERO


func _get_movement_input() -> Vector2:
	if _movement_locked:
		return Vector2.ZERO
	if _mobile_movement_active:
		return _mobile_movement_input
	return Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")


func _physics_process(delta: float) -> void:
	_qa_physics_tick_count += 1
	# Trace before the driving early-return so QA can distinguish disabled
	# physics from a player that is intentionally being driven by a vehicle.
	_log_qa_movement(delta)
	if is_driving:
		velocity = Vector3.ZERO
		_jump_was_pressed = false
		return
	var input_vector: Vector2 = _get_movement_input()
	var movement_basis: Basis = player_camera.global_basis if is_instance_valid(player_camera) else camera_pivot.global_basis
	var camera_right: Vector3 = movement_basis.x
	var camera_forward: Vector3 = -movement_basis.z
	camera_right.y = 0.0
	camera_forward.y = 0.0
	camera_right = camera_right.normalized()
	camera_forward = camera_forward.normalized()
	var move_direction: Vector3 = camera_right * input_vector.x + camera_forward * -input_vector.y
	if move_direction.length_squared() > 1.0:
		move_direction = move_direction.normalized()
	var effective_move_speed := move_speed
	var needs := get_node_or_null("PlayerNeeds")
	if needs != null and needs.has_method("get_movement_multiplier"):
		effective_move_speed *= clampf(float(needs.call("get_movement_multiplier")), 0.4, 1.0)
	if Input.is_action_pressed("sprint"):
		effective_move_speed *= maxf(1.0, sprint_multiplier)
	velocity.x = move_toward(velocity.x, move_direction.x * effective_move_speed, acceleration * delta)
	velocity.z = move_toward(velocity.z, move_direction.z * effective_move_speed, acceleration * delta)
	var jump_is_pressed := Input.is_action_pressed("jump")
	var jump_started := Input.is_action_just_pressed("jump") or (jump_is_pressed and not _jump_was_pressed)
	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = 0.0
		if jump_started:
			velocity.y = jump_velocity
	else:
		velocity.y -= gravity * delta
	_jump_was_pressed = jump_is_pressed
	if move_direction.length_squared() > 0.001:
		var target_angle: float = atan2(-move_direction.x, -move_direction.z)
		rotation.y = lerp_angle(rotation.y, target_angle, clampf(turn_speed * delta, 0.0, 1.0))
	move_and_slide()
	if _mobile_release_pending:
		_mobile_release_ticks_remaining -= 1
		if _mobile_release_ticks_remaining <= 0:
			clear_mobile_movement_input()


func _log_qa_movement(delta: float) -> void:
	if not OS.is_debug_build():
		return
	_qa_telemetry_elapsed += delta
	var input_vector := _get_movement_input()
	# Record every active physics tick. Idle telemetry remains rate-limited.
	if input_vector.length_squared() <= 0.0144 and _qa_telemetry_elapsed < 0.25:
		return
	_qa_telemetry_elapsed = 0.0
	print(
		"GTA_GHIBLI_QA_PLAYER input_x=%.3f input_y=%.3f pos_x=%.3f pos_y=%.3f pos_z=%.3f driving=%s physics=%s source=%s locked=%s tick=%d release_buffer=%d"
		% [input_vector.x, input_vector.y, global_position.x, global_position.y,
			global_position.z, is_driving, is_physics_processing(),
			"mobile" if _mobile_movement_active else "inputmap",
			_movement_locked, _qa_physics_tick_count, _mobile_release_ticks_remaining]
	)
