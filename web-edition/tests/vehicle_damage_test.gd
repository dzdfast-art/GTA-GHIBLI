extends SceneTree

var _owned_nodes: Array[Node] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var script = load("res://scripts/vehicles/vehicle_damage_model.gd")
	if script == null:
		_fail("Vehicle damage model did not load.")
		return
	var model = script.new()
	if model.call("apply_impact", 3.0).get("damage", -1.0) != 0.0:
		_fail("Sub-threshold impact incorrectly caused damage.")
		return
	var impact: Dictionary = model.call("apply_impact", 10.0)
	if absf(float(impact.get("damage", 0.0)) - 15.0) > 0.01:
		_fail("Impact damage did not use excess speed and configured rate.")
		return
	if absf(float(model.call("repair", 5.0)) - 5.0) > 0.01:
		_fail("Vehicle repair did not restore durability.")
		return
	model.call("apply_impact", 100.0)
	if not bool(model.call("is_disabled")) or float(model.call("get_condition_ratio")) != 0.0:
		_fail("Severe impact did not disable the vehicle at zero durability.")
		return
	model.call("repair", 25.0)
	if bool(model.call("is_disabled")):
		_fail("Repair did not restore a disabled vehicle.")
		return
	if bool(model.call("apply_impact", -1.0).get("valid", true)):
		_fail("Negative impact speed was accepted.")
		return
	var saved_damage: Dictionary = model.call("snapshot")
	var restored_model = script.new()
	if not bool(restored_model.call("restore", saved_damage)) or absf(float(restored_model.get("durability")) - float(model.get("durability"))) > 0.01:
		_fail("Vehicle damage snapshot did not restore the exact durability state.")
		return
	if bool(restored_model.call("restore", {"durability": -1.0, "max_durability": 100.0, "impact_threshold": 4.0, "damage_per_speed": 2.5})):
		_fail("An invalid vehicle damage snapshot was accepted.")
		return
	var car_script = load("res://scripts/vehicles/car_controller.gd")
	if car_script == null:
		_fail("Live sedan controller did not load.")
		return
	var car: Node = car_script.new()
	_owned_nodes.append(car)
	var car_impact: Dictionary = car.call("apply_impact", 10.0)
	if absf(float(car_impact.get("damage", 0.0)) - 15.0) > 0.01 or absf(float(car.call("get_condition_ratio")) - 0.85) > 0.001:
		_fail("The live sedan did not apply its collision damage model.")
		return
	var car_snapshot: Dictionary = car.call("get_damage_snapshot")
	var restored_car: Node = car_script.new()
	_owned_nodes.append(restored_car)
	if not bool(restored_car.call("restore_damage", car_snapshot)) or absf(float(restored_car.call("get_condition_ratio")) - 0.85) > 0.001:
		_fail("The live sedan damage state did not survive snapshot restoration.")
		return
	_release_owned_nodes()
	print("PASS: collision damage, disabled state, validated snapshots and live sedan condition.")
	quit(0)


func _release_owned_nodes() -> void:
	for node in _owned_nodes:
		if is_instance_valid(node):
			node.free()
	_owned_nodes.clear()


func _fail(message: String) -> void:
	_release_owned_nodes()
	push_error(message)
	quit(1)
