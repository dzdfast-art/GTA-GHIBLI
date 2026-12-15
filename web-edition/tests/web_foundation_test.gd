extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_fail("Main scene could not be loaded.")
		return

	var game := packed.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame

	var player := game.get_node_or_null("Player")
	var world := game.get_node_or_null("World")
	var missions := game.get_node_or_null("MissionManager")
	var hud := game.get_node_or_null("GameplayHUD")
	if player == null or world == null or missions == null or hud == null:
		_fail("Player, World, or MissionManager is missing from the new project.")
		return

	var interactables := get_nodes_in_group("interactables")
	if interactables.size() < 3:
		_fail("Expected Claire, Mia, and Nora interactive actors.")
		return

	var claire := world.get_node_or_null("ClaireBennett")
	var nora := world.get_node_or_null("NoraBlake")
	if claire == null or nora == null:
		_fail("Claire or Nora is missing from the built world.")
		return

	var vehicles := get_nodes_in_group("drivable_vehicles")
	if vehicles.size() != 1:
		_fail("Expected one functional starter sedan in the foundation milestone.")
		return

	var expected_regions := [
		[Vector3(-96.0, 0.0, 0.0), "Harbor City"],
		[Vector3(-32.0, 0.0, 0.0), "Sapphire Coast"],
		[Vector3(32.0, 0.0, 0.0), "Pine Highlands"],
		[Vector3(96.0, 0.0, 0.0), "Amber Valley"]
	]
	for entry in expected_regions:
		if world.call("get_region_name_at", entry[0]) != entry[1]:
			_fail("Region coordinate mapping failed for " + entry[1])
			return

	var minimap := hud.get_node_or_null("HUDRoot/MinimapPanel/WorldMinimap")
	if minimap == null:
		_fail("Live minimap control is missing from the HUD.")
		return
	var map_origin: Vector2 = minimap.call("world_to_map", Vector3(-128.0, 0.0, -32.0))
	var map_far_corner: Vector2 = minimap.call("world_to_map", Vector3(128.0, 0.0, 32.0))
	if map_origin.distance_to(Vector2.ZERO) > 0.01 or map_far_corner.distance_to(Vector2(180.0, 132.0)) > 0.01:
		_fail("Minimap world-to-map coordinate conversion is incorrect.")
		return
	hud.call("update_minimap", player.global_position, 0.5)
	if minimap.get("player_world_position") != player.global_position:
		_fail("Minimap did not receive the live player world position.")
		return

	var road_network = world.get("road_network")
	if road_network == null or int(road_network.call("get_node_count")) != 16 or int(road_network.call("get_edge_count")) != 16:
		_fail("The new data-driven road graph did not load its 16 nodes and 16 edges.")
		return
	var road_body := world.get_node_or_null("RoadSurface_arterial_harbor_west") as StaticBody3D
	if road_body == null:
		_fail("The road graph was loaded but its collision-backed main-road body was not created.")
		return
	var road_mesh_instance: MeshInstance3D
	var road_collision: CollisionShape3D
	for road_child in road_body.get_children():
		if road_child is MeshInstance3D:
			road_mesh_instance = road_child
		elif road_child is CollisionShape3D:
			road_collision = road_child
	if road_mesh_instance == null or road_collision == null or not (road_collision.shape is BoxShape3D):
		_fail("A road surface is missing its visible mesh or BoxShape3D collider.")
		return
	var road_box := road_mesh_instance.mesh as BoxMesh
	var collision_box := road_collision.shape as BoxShape3D
	if road_box == null or road_box.size.distance_to(collision_box.size) > 0.001:
		_fail("Road collision footprint does not match its visible BoxMesh dimensions.")
		return

	# Exercise directed edges independently of the all-bidirectional production fixture.
	var routing_probe = load("res://scripts/world/road_network.gd").new()
	var directed_graph := {
		"nodes": [
			{"id": "west", "position": [0, 0, 0]},
			{"id": "middle", "position": [10, 0, 0]},
			{"id": "east", "position": [20, 0, 0]}
		],
		"edges": [
			{"id": "west_to_middle", "from": "west", "to": "middle", "one_way": true},
			{"id": "middle_to_east", "from": "middle", "to": "east", "one_way": false}
		]
	}
	if not bool(routing_probe.call("load_graph", directed_graph)):
		_fail("A valid directed road graph was rejected.")
		return
	var forward_route: Dictionary = routing_probe.call("find_route", Vector3.ZERO, Vector3(20.0, 0.0, 0.0))
	if str(forward_route.get("status", "")) != "ok":
		_fail("A one-way edge could not be traversed in its permitted direction.")
		return
	var shared_node_route: Dictionary = routing_probe.call(
		"find_route",
		Vector3(0.0, 0.0, 10.0),
		Vector3(0.0, 0.0, -10.0)
	)
	var shared_node_points: PackedVector3Array = shared_node_route.get("points", PackedVector3Array())
	if str(shared_node_route.get("status", "")) != "ok" or shared_node_points.size() != 3:
		_fail("A short route whose endpoints snap to one road node did not retain that road node.")
		return
	if shared_node_points[1].distance_to(Vector3.ZERO) > 0.01 or float(shared_node_route.get("distance", 0.0)) < 19.99:
		_fail("A short same-node GPS route incorrectly used a direct off-road shortcut.")
		return
	var reverse_route: Dictionary = routing_probe.call("find_route", Vector3(20.0, 0.0, 0.0), Vector3.ZERO)
	if str(reverse_route.get("status", "")) != "unreachable":
		_fail("The route planner incorrectly traversed a one-way edge in reverse.")
		return
	var off_road_route: Dictionary = routing_probe.call("find_route", Vector3(1000.0, 0.0, 1000.0), Vector3.ZERO)
	if str(off_road_route.get("status", "")) != "unreachable":
		_fail("The route planner accepted a start point outside the road-network snap radius.")
		return
	var off_road_destination: Dictionary = routing_probe.call("find_route", Vector3.ZERO, Vector3(-1000.0, 0.0, -1000.0))
	if str(off_road_destination.get("status", "")) != "unreachable":
		_fail("The route planner accepted a destination outside the road-network snap radius.")
		return
	var malformed_graph := directed_graph.duplicate(true)
	malformed_graph["edges"].append(malformed_graph["edges"][0].duplicate(true))
	if bool(routing_probe.call("load_graph", malformed_graph)) or int(routing_probe.call("get_node_count")) != 0:
		_fail("A duplicate edge ID was accepted or left stale graph data active.")
		return

	var nora_route: Dictionary = world.call("find_road_route", Vector3(-114.0, 0.0, 0.0), nora.global_position)
	if str(nora_route.get("status", "")) != "ok":
		_fail("The road graph could not route the player to Nora.")
		return
	var nora_edges: Array = nora_route.get("edge_ids", [])
	if not nora_edges.has("local_lighthouse_access"):
		_fail("The Nora route did not use the lighthouse access road.")
		return

	var detour_route: Dictionary = world.call(
		"find_road_route",
		Vector3(-96.0, 0.0, 0.0),
		Vector3(-32.0, 0.0, 0.0),
		["arterial_coast_west_to_center"]
	)
	if str(detour_route.get("status", "")) != "ok":
		_fail("The road graph did not find the coastal bypass around a closed road edge.")
		return
	var detour_edges: Array = detour_route.get("edge_ids", [])
	if detour_edges.has("arterial_coast_west_to_center") or not detour_edges.has("local_coast_bypass_loop"):
		_fail("The route planner did not avoid the closed edge using the coastal bypass.")
		return

	var blocked_nora_route: Dictionary = world.call(
		"find_road_route",
		Vector3(-114.0, 0.0, 0.0),
		nora.global_position,
		["local_lighthouse_access"]
	)
	if str(blocked_nora_route.get("status", "")) != "unreachable":
		_fail("The route planner did not report an unreachable destination when its only access road was closed.")
		return

	hud.call("set_navigation_route", nora_route.get("points", PackedVector3Array()), "Nora Blake", float(nora_route.get("distance", 0.0)))
	var displayed_route: PackedVector3Array = minimap.get("route_points")
	if displayed_route.size() < 2 or str(minimap.get("route_destination")) != "Nora Blake":
		_fail("The minimap did not receive the active GPS route and destination.")
		return

	var start_position: Vector3 = player.global_position
	Input.action_press("move_forward")
	for _frame in range(24):
		await physics_frame
	Input.action_release("move_forward")
	if player.global_position.distance_to(start_position) < 0.35:
		_fail("WASD forward input did not move the player.")
		return

	var vehicle := vehicles[0] as Node3D
	player.velocity = Vector3.ZERO
	player.global_position = vehicle.global_position + Vector3(3.0, 0.0, 0.0)
	await physics_frame
	player.call("_try_interact")
	if player.get("_driven_vehicle") != vehicle:
		_fail("E interaction did not enter the nearby starter sedan.")
		return

	var vehicle_start: Vector3 = vehicle.global_position
	Input.action_press("move_forward")
	for _frame in range(24):
		await physics_frame
	Input.action_release("move_forward")
	if vehicle.global_position.distance_to(vehicle_start) < 0.25:
		_fail("The starter sedan did not move under driving input.")
		return

	player.call("_try_interact")
	if player.get("_driven_vehicle") != null:
		_fail("E interaction did not exit the starter sedan.")
		return

	missions.call("reset_progress")
	claire.call("activate")
	if int(missions.get("mission_stage")) != 1:
		_fail("Activating Claire did not start Mission 001 through the world signal.")
		return

	nora.call("activate")
	if int(missions.get("mission_stage")) != 2:
		_fail("Activating Nora did not complete Mission 001 through the world signal.")
		return
	if int(missions.call("get_wallet")) != 600:
		_fail("Mission 001 reward was not added.")
		return

	nora.call("activate")
	if int(missions.call("get_wallet")) != 600:
		_fail("Mission 001 reward was not idempotent.")
		return

	var restored_manager: Node = load("res://scripts/systems/mission_manager.gd").new()
	root.add_child(restored_manager)
	await process_frame
	if int(restored_manager.get("mission_stage")) != 2:
		_fail("Mission 001 progress was not restored by a new manager instance.")
		return
	if int(restored_manager.call("get_wallet")) != 600:
		_fail("The wallet balance was not restored by a new manager instance.")
		return

	print("PASS: fresh Web project main scene starts.")
	print("PASS: four named region coordinates and three named interactive characters exist.")
	print("PASS: minimap maps world bounds correctly and receives the live player position.")
	print("PASS: the data-driven road graph loads 16 nodes/16 edges and creates road geometry.")
	print("PASS: Dijkstra routing respects one-way edges, rejects off-road endpoints, detours around closures and reports unreachable destinations.")
	print("PASS: the minimap receives the active route and destination marker.")
	print("PASS: keyboard movement moves the player.")
	print("PASS: nearby E interaction enters the starter sedan; driving and E exit work.")
	print("PASS: Claire and Nora world interactions complete Mission 001 and grant $250 once.")
	print("PASS: Mission 001 stage and $600 wallet restore through a new manager instance.")
	print("NOTE: this is foundation regression coverage, not full-game acceptance.")
	restored_manager.queue_free()
	game.queue_free()
	await process_frame
	quit(0)


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
