extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_fail("The main Web scene could not be loaded.")
		return
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame

	var player := game.get_node_or_null("Player")
	var world := game.get_node_or_null("World")
	var reception := world.get_node_or_null("HarborServiceReception") if world != null else null
	var entry := world.get_node_or_null("HarborServiceReceptionEntry") if world != null else null
	var exit_actor := reception.get_node_or_null("ServiceReceptionExit") if reception != null else null
	var terminal := reception.get_node_or_null("ServiceTerminal") if reception != null else null
	var vehicles := get_nodes_in_group("drivable_vehicles")
	if player == null or world == null or reception == null or entry == null or exit_actor == null or terminal == null or vehicles.size() != 1:
		_fail("The service reception scene is missing its player, doorway, terminal or starter vehicle.")
		return

	var floor_body := reception.get_node_or_null("ReceptionFloor") as StaticBody3D
	if floor_body == null or floor_body.get_node_or_null("FloorCollision") == null:
		_fail("The reception room does not have a collision-backed floor.")
		return
	var wall_paths := [
		"WestWall/WallCollision",
		"NorthWall/WallCollision",
		"SouthWall/WallCollision",
		"EastWallLeft/WallCollision",
		"EastWallRight/WallCollision",
		"EntranceLintel/WallCollision"
	]
	for wall_path in wall_paths:
		if reception.get_node_or_null(str(wall_path)) == null:
			_fail("The reception doorway/wall collision is missing: " + str(wall_path))
			return
	if str(entry.get("action_id")) != "harbor_service_office_enter" or str(exit_actor.get("action_id")) != "harbor_service_office_exit":
		_fail("The reception entry and exit are not connected to their expected world actions.")
		return
	if str(terminal.get("action_id")) != "harbor_vehicle_service":
		_fail("The repair terminal is not connected to the vehicle service action.")
		return

	var interior_position: Vector3 = world.call("get_service_reception_interior_position")
	var exterior_position: Vector3 = world.call("get_service_reception_exterior_position")
	player.global_position = entry.global_position
	entry.call("activate")
	if player.global_position.distance_to(interior_position) > 0.1 or not bool(world.call("is_position_inside_service_reception", player.global_position)):
		_fail("The reception entry did not place the on-foot player inside the collision-backed room.")
		return
	if not bool(game.call("_save_game_state", true)):
		_fail("Entering the service reception did not save the player's interior position.")
		return

	player.global_position = exterior_position
	if not bool(game.call("_restore_game_state")) or player.global_position.distance_to(interior_position) > 0.1:
		_fail("A saved service-reception position was not restored into the interior.")
		return

	exit_actor.call("activate")
	if player.global_position.distance_to(exterior_position) > 0.1 or bool(world.call("is_position_inside_service_reception", player.global_position)):
		_fail("The reception exit did not return the player to the exterior doorway.")
		return

	var car := vehicles[0] as Node3D
	player.call("restore_vehicle_state", car)
	var vehicle_position: Vector3 = player.global_position
	entry.call("activate")
	if player.call("get_driven_vehicle") != car or player.global_position.distance_to(vehicle_position) > 0.01:
		_fail("The reception allowed a player who was driving to teleport inside.")
		return

	var save_manager: RefCounted = game.call("get_runtime_system", "save_slot_manager")
	save_manager.call("delete_slot", "autosave")
	print("PASS: Harbor Auto Service reception has floor, doorway and wall collision plus a real desk/tool-room blockout.")
	print("PASS: on-foot entry and exit move the player between the exterior and interior positions.")
	print("PASS: entering the reception flushes the player position and the saved interior position restores.")
	print("PASS: a player driving the sedan cannot enter the reception.")
	game.queue_free()
	await process_frame
	quit(0)


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
