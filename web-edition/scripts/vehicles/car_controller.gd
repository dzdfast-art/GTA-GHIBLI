extends CharacterBody3D
class_name GhibliCarController

signal condition_changed(snapshot: Dictionary)

const DAMAGE_MODEL_SCRIPT: Script = preload("res://scripts/vehicles/vehicle_damage_model.gd")

@export var max_speed: float = 22.0
@export var acceleration: float = 12.0
@export var braking_force: float = 24.0
@export var steering_rate: float = 1.8

var _is_driven: bool = false
var _damage_model: RefCounted = DAMAGE_MODEL_SCRIPT.new()
var _impact_cooldown: float = 0.0


func _ready() -> void:
	add_to_group("drivable_vehicles")
	_create_collision_and_visuals()


func set_driven(value: bool) -> void:
	_is_driven = value
	if not value:
		velocity = Vector3.ZERO


func get_vehicle_label() -> String:
	return "Harbor Sedan"


func get_save_id() -> String:
	return "harbor_sedan"


func get_service_footprint_half_extents() -> Vector2:
	return Vector2(1.0, 1.9)


func get_damage_snapshot() -> Dictionary:
	return _damage_model.call("snapshot")


func restore_damage(snapshot_value: Variant) -> bool:
	if not bool(_damage_model.call("restore", snapshot_value)):
		return false
	condition_changed.emit(get_damage_snapshot())
	return true


func get_condition_ratio() -> float:
	return float(_damage_model.call("get_condition_ratio"))


func apply_impact(relative_speed: float) -> Dictionary:
	var result: Dictionary = _damage_model.call("apply_impact", relative_speed)
	if float(result.get("damage", 0.0)) > 0.0:
		condition_changed.emit(get_damage_snapshot())
	return result


func repair_to_full() -> float:
	var maximum := float(_damage_model.get("max_durability"))
	var restored := float(_damage_model.call("repair", maximum))
	if restored > 0.0:
		condition_changed.emit(get_damage_snapshot())
	return restored


func _physics_process(delta: float) -> void:
	_impact_cooldown = maxf(0.0, _impact_cooldown - delta)
	if not _is_driven:
		velocity = Vector3.ZERO
		return

	var throttle := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	var steering := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var disabled := bool(_damage_model.call("is_disabled"))
	var brake_pressed := Input.is_action_pressed("vehicle_brake") or disabled
	var condition_ratio := get_condition_ratio()
	var effective_max_speed := max_speed * lerpf(0.35, 1.0, condition_ratio)
	if disabled:
		throttle = 0.0
	var forward := -global_basis.z
	var current_speed := velocity.dot(forward)

	if brake_pressed:
		current_speed = move_toward(current_speed, 0.0, braking_force * delta)
	else:
		current_speed = move_toward(current_speed, throttle * effective_max_speed, acceleration * delta)

	if absf(current_speed) > 0.25:
		rotation.y -= steering * steering_rate * delta * signf(current_speed)

	forward = -global_basis.z
	velocity.x = forward.x * current_speed
	velocity.z = forward.z * current_speed
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= 18.0 * delta
	var incoming_velocity := velocity
	move_and_slide()
	_apply_collision_damage(incoming_velocity)


func _apply_collision_damage(incoming_velocity: Vector3) -> void:
	if _impact_cooldown > 0.0 or get_slide_collision_count() == 0:
		return
	var strongest_impact := 0.0
	for index in range(get_slide_collision_count()):
		var collision := get_slide_collision(index)
		var relative_velocity := incoming_velocity - collision.get_collider_velocity()
		var impact_speed := absf(relative_velocity.dot(collision.get_normal()))
		strongest_impact = maxf(strongest_impact, impact_speed)
	if strongest_impact <= float(_damage_model.get("impact_threshold")):
		return
	var result: Dictionary = apply_impact(strongest_impact)
	if float(result.get("damage", 0.0)) > 0.0:
		_impact_cooldown = 0.65


func _create_collision_and_visuals() -> void:
	collision_layer = 1
	collision_mask = 1

	var body_collision := CollisionShape3D.new()
	var body_shape := BoxShape3D.new()
	body_shape.size = Vector3(2.0, 0.9, 3.8)
	body_collision.shape = body_shape
	# The box collider must rest on the world floor at y=0; the old 0.58 offset left a 0.13 m gap.
	body_collision.position = Vector3(0.0, 0.45, 0.0)
	add_child(body_collision)

	var body_mesh := MeshInstance3D.new()
	var body_box := BoxMesh.new()
	body_box.size = Vector3(2.0, 0.85, 3.8)
	body_mesh.mesh = body_box
	body_mesh.position = Vector3(0.0, 0.85, 0.0)
	body_mesh.material_override = _make_material(Color(0.12, 0.31, 0.56))
	add_child(body_mesh)

	var cabin := MeshInstance3D.new()
	var cabin_box := BoxMesh.new()
	cabin_box.size = Vector3(1.55, 0.72, 1.8)
	cabin.mesh = cabin_box
	cabin.position = Vector3(0.0, 1.55, -0.15)
	cabin.material_override = _make_material(Color(0.24, 0.49, 0.68))
	add_child(cabin)

	for x in [-0.96, 0.96]:
		for z in [-1.25, 1.25]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.36
			wheel_mesh.bottom_radius = 0.36
			wheel_mesh.height = 0.22
			wheel.mesh = wheel_mesh
			wheel.rotation.z = PI * 0.5
			wheel.position = Vector3(x, 0.34, z)
			wheel.material_override = _make_material(Color(0.035, 0.04, 0.045))
			add_child(wheel)


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.86
	return material
