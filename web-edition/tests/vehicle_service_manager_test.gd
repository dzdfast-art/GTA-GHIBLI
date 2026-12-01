extends SceneTree

var _owned_nodes: Array[Node] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var manager_script = load("res://scripts/world/vehicle_service_manager.gd")
	var car_script = load("res://scripts/vehicles/car_controller.gd")
	if manager_script == null or car_script == null:
		_fail("Vehicle service manager or live car controller did not load.")
		return
	var manager = manager_script.new()
	var car: Node = car_script.new()
	_owned_nodes.append(car)
	var impact: Dictionary = car.call("apply_impact", 10.0)
	if absf(float(impact.get("damage", 0.0)) - 15.0) > 0.01:
		_fail("Service test could not damage the starter sedan.")
		return
	var quote: Dictionary = manager.call("quote_repair", car, 29)
	if bool(quote.get("ok", true)) or str(quote.get("reason", "")) != "insufficient_funds":
		_fail("A repair quote accepted a wallet below the required cost.")
		return
	if absf(float(car.call("get_condition_ratio")) - 0.85) > 0.001:
		_fail("A rejected repair quote mutated vehicle condition.")
		return
	var repaired: Dictionary = manager.call("repair_vehicle", car, 30)
	if not bool(repaired.get("ok", false)) or int(repaired.get("wallet_after", -1)) != 0:
		_fail("A valid service transaction did not produce the expected repair quote.")
		return
	if absf(float(repaired.get("restored", 0.0)) - 15.0) > 0.01 or absf(float(car.call("get_condition_ratio")) - 1.0) > 0.001:
		_fail("The service transaction did not restore the vehicle to full condition.")
		return
	var second_repair: Dictionary = manager.call("repair_vehicle", car, 100)
	if bool(second_repair.get("ok", true)) or str(second_repair.get("reason", "")) != "no_repair_needed":
		_fail("A second repair charged for an already repaired vehicle.")
		return
	if bool(manager.call("quote_repair", null, 100).get("ok", true)):
		_fail("The service manager accepted a missing vehicle.")
		return
	if bool(car.call("restore_damage", {"durability": -1.0, "max_durability": 100.0, "impact_threshold": 4.0, "damage_per_speed": 2.5})):
		_fail("The car accepted an invalid damage rollback snapshot.")
		return
	_release_owned_nodes()
	print("PASS: service quotes, insufficient funds, full repair, idempotent no-charge retry and invalid-state rejection.")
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
