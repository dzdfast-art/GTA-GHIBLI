extends SceneTree

const GAME_SCENE: PackedScene = preload("res://scenes/main.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game := GAME_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var player := game.get_node_or_null("Player")
	var world := game.get_node_or_null("World")
	var missions := game.get_node_or_null("MissionManager")
	var terminal := world.get_node_or_null("HarborServiceReception/ServiceTerminal") if world != null else null
	var vehicles: Array = get_nodes_in_group("drivable_vehicles")
	if player == null or world == null or missions == null or terminal == null or vehicles.size() != 1:
		_fail("The live Harbor Auto Service test scene is missing a required owner.")
		return
	var car := vehicles[0] as Node3D
	var bay_position: Vector3 = world.call("get_vehicle_service_bay_position")
	car.global_position = bay_position
	player.global_position = terminal.global_position
	missions.call("set_wallet_balance", 350, "vehicle_service_test")
	var damage: Dictionary = car.call("apply_impact", 10.0)
	if absf(float(damage.get("damage", 0.0)) - 15.0) > 0.01:
		_fail("The live service test could not damage the sedan.")
		return

	player.global_position = world.call("get_service_reception_exterior_position")
	game.call("_service_harbor_vehicle")
	if absf(float(car.call("get_condition_ratio")) - 0.85) > 0.001 or int(missions.call("get_wallet")) != 350:
		_fail("The service terminal repaired the car while the player was outside the reception room.")
		return
	player.global_position = terminal.global_position

	game.call("_service_harbor_vehicle")
	if absf(float(car.call("get_condition_ratio")) - 1.0) > 0.001 or int(missions.call("get_wallet")) != 320:
		_fail("Using the garage terminal did not repair the parked car and charge $30.")
		return
	game.call("_service_harbor_vehicle")
	if int(missions.call("get_wallet")) != 320:
		_fail("Using the service terminal twice charged for a vehicle with full condition.")
		return

	car.call("apply_impact", 10.0)
	missions.call("set_wallet_balance", 10, "vehicle_service_insufficient_test")
	game.call("_service_harbor_vehicle")
	if absf(float(car.call("get_condition_ratio")) - 0.85) > 0.001 or int(missions.call("get_wallet")) != 10:
		_fail("An underfunded repair changed vehicle condition or wallet balance.")
		return

	missions.call("set_wallet_balance", 350, "vehicle_service_edge_test")
	car.global_position = bay_position + Vector3(4.5, 0.0, 0.0)
	game.call("_service_harbor_vehicle")
	if absf(float(car.call("get_condition_ratio")) - 0.85) > 0.001 or int(missions.call("get_wallet")) != 350:
		_fail("The garage repaired a vehicle whose full footprint extended beyond the marked service bay.")
		return

	car.global_position = bay_position
	car.global_rotation = Vector3(0.0, PI / 2.0, 0.0)
	if not bool(world.call("is_vehicle_inside_service_bay", car)):
		_fail("The garage rejected the sedan when its long axis was aligned across the service bay.")
		return

	car.global_position = bay_position + Vector3(3.0, 0.0, 0.0)
	car.global_rotation = Vector3(0.0, PI / 4.0, 0.0)
	game.call("_service_harbor_vehicle")
	if absf(float(car.call("get_condition_ratio")) - 0.85) > 0.001 or int(missions.call("get_wallet")) != 350:
		_fail("The garage accepted a diagonal sedan whose projected footprint crosses the service-bay side boundary.")
		return

	car.global_position = bay_position + Vector3(2.8, 0.0, 0.0)
	if not bool(world.call("is_vehicle_inside_service_bay", car)):
		_fail("The garage rejected a diagonal sedan whose projected footprint still clears the service-bay edge.")
		return
	game.call("_service_harbor_vehicle")
	if absf(float(car.call("get_condition_ratio")) - 1.0) > 0.001 or int(missions.call("get_wallet")) != 320:
		_fail("A valid diagonal parking position did not repair the sedan with the expected $30 charge.")
		return

	car.call("apply_impact", 10.0)
	missions.call("set_wallet_balance", 350, "vehicle_service_off_bay_test")
	car.global_rotation = Vector3.ZERO
	car.global_position = Vector3(0.0, 0.0, 0.0)
	game.call("_service_harbor_vehicle")
	if absf(float(car.call("get_condition_ratio")) - 0.85) > 0.001 or int(missions.call("get_wallet")) != 350:
		_fail("The garage repaired a vehicle that was not parked in its service bay.")
		return

	car.global_position = bay_position
	player.call("restore_vehicle_state", car)
	game.call("_service_harbor_vehicle")
	if absf(float(car.call("get_condition_ratio")) - 0.85) > 0.001 or int(missions.call("get_wallet")) != 350:
		_fail("The service terminal repaired a vehicle while the player was still driving.")
		return

	print("PASS: the live reception terminal requires the player inside the walk-in office and the full vehicle footprint inside the marked bay; charging, insufficient-funds and exit rules remain valid.")
	game.queue_free()
	await process_frame
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
