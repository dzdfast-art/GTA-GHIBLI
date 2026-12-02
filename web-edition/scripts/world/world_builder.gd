extends Node3D
class_name GhibliWorldBuilder

const INTERACTABLE_SCRIPT = preload("res://scripts/world/interactable.gd")
const CAR_SCRIPT = preload("res://scripts/vehicles/car_controller.gd")
const VEHICLE_SERVICE_BAY_HALF_EXTENTS := Vector2(5.0, 4.0)
const VEHICLE_SERVICE_BAY_EDGE_CLEARANCE := 0.1
const SERVICE_RECEPTION_CENTER := Vector3(-104.0, 0.0, 26.0)

const REGION_NAMES := [
	"Harbor City",
	"Sapphire Coast",
	"Pine Highlands",
	"Amber Valley"
]
const REGION_CENTERS := [-96.0, -32.0, 32.0, 96.0]

var spawn_position := Vector3(-114.0, 0.05, 0.0)


func build_world() -> void:
	for index in range(REGION_NAMES.size()):
		_create_region(index)
	_create_connected_road()
	_create_access_roads()
	_create_street_grid()
	_create_landmarks()
	_create_characters()
	_create_market_noticeboard()
	_create_market_interior()
	_create_sapphire_cafe_delivery_counter()
	_create_signal_relay_panels()
	_create_vehicle_service_garage()
	_create_vehicle_service_reception()
	_create_starting_vehicle()


func get_region_name_at(position: Vector3) -> String:
	var index := clampi(int(floor((position.x + 128.0) / 64.0)), 0, REGION_NAMES.size() - 1)
	return REGION_NAMES[index]


func get_points_of_interest() -> Array[Dictionary]:
	return [
		{
			"id": "marsa_al_noor",
			"name": "Marsa Al-Noor Lighthouse",
			"region": "Harbor City",
			"category": "landmark",
			"position": Vector3(-79.0, 0.0, 17.0)
		},
		{
			"id": "harbor_market",
			"name": "Harbor Market",
			"region": "Harbor City",
			"category": "shop",
			"position": Vector3(-81.0, 0.0, 21.0)
		},
		{
			"id": "harbor_market_noticeboard",
			"name": "Harbor Market Noticeboard",
			"region": "Harbor City",
			"category": "mission",
			"position": Vector3(-74.8, 0.0, 19.0)
		},
		{
			"id": "nora_blake",
			"name": "Nora Blake",
			"region": "Harbor City",
			"category": "mission",
			"position": Vector3(-75.0, 0.0, 11.0)
		},
		{
			"id": "sapphire_cafe",
			"name": "Sapphire Coast Cafe",
			"region": "Sapphire Coast",
			"category": "service",
			"position": Vector3(-50.0, 0.0, -19.0)
		},
		{
			"id": "pine_cabin",
			"name": "Pine Highlands Cabin",
			"region": "Pine Highlands",
			"category": "rest",
			"position": Vector3(14.0, 0.0, -18.0)
		},
		{
			"id": "amber_farm",
			"name": "Amber Valley Farm",
			"region": "Amber Valley",
			"category": "farm",
			"position": Vector3(113.0, 0.0, -18.0)
		},
		{
			"id": "harbor_service_garage",
			"name": "Harbor Auto Service",
			"region": "Harbor City",
			"category": "service",
			"position": get_vehicle_service_bay_position(),
			"road_access_x": -96.0
		},
		{
			"id": "claire_bennett",
			"name": "Claire Bennett",
			"region": "Harbor City",
			"category": "mission",
			"position": Vector3(-113.0, 0.0, -4.0),
			"road_access_x": -128.0
		}
	]


func get_vehicle_service_bay_position() -> Vector3:
	return Vector3(-88.0, 0.0, 26.0)


func get_service_reception_interior_position() -> Vector3:
	return to_global(SERVICE_RECEPTION_CENTER + Vector3(2.2, 0.05, 0.0))


func get_service_reception_exterior_position() -> Vector3:
	return to_global(SERVICE_RECEPTION_CENTER + Vector3(5.2, 0.05, 0.0))


func is_position_inside_service_reception(position: Vector3) -> bool:
	var local_position := to_local(position) - SERVICE_RECEPTION_CENTER
	return (
		absf(local_position.x) <= 3.7
		and absf(local_position.z) <= 3.2
		and local_position.y >= -0.05
		and local_position.y <= 2.2
	)


func is_vehicle_inside_service_bay(vehicle: Node3D) -> bool:
	if vehicle == null or not is_instance_valid(vehicle) or not vehicle.has_method("get_service_footprint_half_extents"):
		return false
	var footprint_value: Variant = vehicle.call("get_service_footprint_half_extents")
	if not footprint_value is Vector2:
		return false
	var footprint: Vector2 = footprint_value
	if not is_finite(footprint.x) or not is_finite(footprint.y) or footprint.x <= 0.0 or footprint.y <= 0.0:
		return false

	var relative_transform: Transform3D = global_transform.affine_inverse() * vehicle.global_transform
	var relative_basis: Basis = relative_transform.basis.orthonormalized()
	var projected_half_width := footprint.x * absf(relative_basis.x.x) + footprint.y * absf(relative_basis.z.x)
	var projected_half_depth := footprint.x * absf(relative_basis.x.z) + footprint.y * absf(relative_basis.z.z)
	var available_half_width := VEHICLE_SERVICE_BAY_HALF_EXTENTS.x - projected_half_width - VEHICLE_SERVICE_BAY_EDGE_CLEARANCE
	var available_half_depth := VEHICLE_SERVICE_BAY_HALF_EXTENTS.y - projected_half_depth - VEHICLE_SERVICE_BAY_EDGE_CLEARANCE
	var offset := relative_transform.origin - get_vehicle_service_bay_position()
	if absf(offset.y) > 0.75:
		return false
	return (
		available_half_width >= 0.0
		and available_half_depth >= 0.0
		and absf(offset.x) <= available_half_width
		and absf(offset.z) <= available_half_depth
	)


func get_repair_station_definitions() -> Array[Dictionary]:
	return [
		{"id": "marsa_al_noor_signal", "display_name": "Marsa Al-Noor Signal Relay", "position": Vector3(-81.0, 0.0, 17.0)},
		{"id": "pine_highlands_signal", "display_name": "Pine Highlands Signal Relay", "position": Vector3(16.0, 0.0, -18.0)},
		{"id": "amber_valley_signal", "display_name": "Amber Valley Signal Relay", "position": Vector3(115.0, 0.0, -18.0)}
	]


func get_road_graph() -> Dictionary:
	var points: Array[Dictionary] = get_points_of_interest()
	var road_x_values: Array[float] = [-128.0, -96.0, -64.0, -32.0, 0.0, 32.0, 64.0, 96.0, 128.0]
	for point in points:
		var position: Vector3 = point["position"]
		road_x_values.append(float(point.get("road_access_x", position.x)))
	road_x_values.sort()

	var unique_x_values: Array[float] = []
	for x_value in road_x_values:
		if unique_x_values.is_empty() or absf(unique_x_values[unique_x_values.size() - 1] - x_value) > 0.01:
			unique_x_values.append(x_value)

	var nodes: Array[Dictionary] = []
	var edges: Array[Dictionary] = []
	var road_node_ids: Dictionary = {}
	for index in range(unique_x_values.size()):
		var x_value: float = unique_x_values[index]
		var node_id := "road_%03d" % index
		road_node_ids[x_value] = node_id
		nodes.append({"id": node_id, "position": Vector3(x_value, 0.0, 0.0), "kind": "road"})

	for index in range(unique_x_values.size() - 1):
		var from_x := unique_x_values[index]
		var to_x := unique_x_values[index + 1]
		var from_id := str(road_node_ids[from_x])
		var to_id := str(road_node_ids[to_x])
		edges.append({
			"id": "road_segment_%02d" % index,
			"from": from_id,
			"to": to_id,
			"cost": absf(to_x - from_x)
		})

	# Add a connected north/south and east/west street grid. The original
	# east/west corridor remains the arterial road and all POI access spurs
	# keep their stable IDs for existing closure tests.
	var grid_x_values: Array[float] = [-96.0, -32.0, 32.0, 96.0]
	var grid_z_values: Array[float] = [-24.0, 0.0, 24.0]
	for grid_x in grid_x_values:
		for grid_z in grid_z_values:
			nodes.append({
				"id": _grid_node_id(grid_x, grid_z),
				"position": Vector3(grid_x, 0.0, grid_z),
				"kind": "intersection"
			})
		var center_node := _grid_node_id(grid_x, 0.0)
		edges.append({
			"id": "grid_connector_%d" % roundi(grid_x),
			"from": str(road_node_ids[grid_x]),
			"to": center_node,
			"cost": 1.0
		})
		for z_index in range(grid_z_values.size() - 1):
			var from_z: float = grid_z_values[z_index]
			var to_z: float = grid_z_values[z_index + 1]
			edges.append({
				"id": "grid_vertical_%d_%d" % [roundi(grid_x), z_index],
				"from": _grid_node_id(grid_x, from_z),
				"to": _grid_node_id(grid_x, to_z),
				"cost": to_z - from_z
			})

	for grid_z in [-24.0, 24.0]:
		for x_index in range(grid_x_values.size() - 1):
			var from_x: float = grid_x_values[x_index]
			var to_x: float = grid_x_values[x_index + 1]
			edges.append({
				"id": "grid_cross_%d_%d" % [roundi(grid_z), x_index],
				"from": _grid_node_id(from_x, grid_z),
				"to": _grid_node_id(to_x, grid_z),
				"cost": to_x - from_x
			})

	for point in points:
		var point_id := str(point["id"])
		var point_position: Vector3 = point["position"]
		var road_access_x := float(point.get("road_access_x", point_position.x))
		var road_node_id := str(road_node_ids[road_access_x])
		var poi_node_id := "poi_" + point_id
		nodes.append({"id": poi_node_id, "position": point_position, "kind": "poi"})
		edges.append({
			"id": "access_" + point_id,
			"from": road_node_id,
			"to": poi_node_id,
			"cost": point_position.distance_to(Vector3(road_access_x, 0.0, 0.0))
		})

	return {"nodes": nodes, "edges": edges}


func _grid_node_id(x_value: float, z_value: float) -> String:
	return "grid_%d_%d" % [roundi(x_value), roundi(z_value)]


func _create_street_grid() -> void:
	var road_material := _make_material(Color(0.14, 0.16, 0.17))
	var marking_material := _make_material(Color(0.82, 0.75, 0.56))
	for x_value in [-96.0, -32.0, 32.0, 96.0]:
		var vertical_road := MeshInstance3D.new()
		vertical_road.name = "NorthSouthStreet_%d" % roundi(x_value)
		var vertical_mesh := BoxMesh.new()
		vertical_mesh.size = Vector3(5.0, 0.07, 54.0)
		vertical_road.mesh = vertical_mesh
		vertical_road.position = Vector3(x_value, 0.052, 0.0)
		vertical_road.material_override = road_material
		add_child(vertical_road)
		for z_value in [-18.0, -6.0, 6.0, 18.0]:
			var center_line := MeshInstance3D.new()
			var line_mesh := BoxMesh.new()
			line_mesh.size = Vector3(0.10, 0.02, 3.0)
			center_line.mesh = line_mesh
			center_line.position = Vector3(x_value, 0.10, z_value)
			center_line.material_override = marking_material
			add_child(center_line)

	for z_value in [-24.0, 24.0]:
		var cross_road := MeshInstance3D.new()
		cross_road.name = "EastWestStreet_%d" % roundi(z_value)
		var cross_mesh := BoxMesh.new()
		cross_mesh.size = Vector3(198.0, 0.07, 5.0)
		cross_road.mesh = cross_mesh
		cross_road.position = Vector3(0.0, 0.052, z_value)
		cross_road.material_override = road_material
		add_child(cross_road)


func _create_access_roads() -> void:
	var material := _make_material(Color(0.17, 0.18, 0.18))
	for point in get_points_of_interest():
		var point_position: Vector3 = point["position"]
		if absf(point_position.z) < 0.5:
			continue
		var access_road := MeshInstance3D.new()
		access_road.name = "AccessRoad_" + str(point["id"])
		var road_mesh := BoxMesh.new()
		road_mesh.size = Vector3(5.0, 0.08, absf(point_position.z))
		access_road.mesh = road_mesh
		access_road.position = Vector3(point_position.x, 0.055, point_position.z * 0.5)
		access_road.material_override = material
		add_child(access_road)


func _create_region(index: int) -> void:
	var center_x: float = REGION_CENTERS[index]
	var colors := [
		Color(0.28, 0.39, 0.40),
		Color(0.62, 0.57, 0.39),
		Color(0.25, 0.38, 0.29),
		Color(0.57, 0.43, 0.27)
	]
	var ground := StaticBody3D.new()
	ground.name = REGION_NAMES[index].replace(" ", "") + "Ground"
	ground.position = Vector3(center_x, -0.25, 0.0)
	add_child(ground)

	var ground_mesh := MeshInstance3D.new()
	var ground_box := BoxMesh.new()
	ground_box.size = Vector3(64.0, 0.5, 64.0)
	ground_mesh.mesh = ground_box
	ground_mesh.material_override = _make_material(colors[index])
	ground.add_child(ground_mesh)

	var collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = ground_box.size
	collision.shape = floor_shape
	ground.add_child(collision)

	var title := Label3D.new()
	title.text = REGION_NAMES[index]
	title.position = Vector3(center_x, 0.08, -27.0)
	title.font_size = 52
	title.outline_size = 8
	title.modulate = Color(1.0, 0.91, 0.70)
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(title)

	_create_region_props(index, center_x)


func _create_connected_road() -> void:
	var road := MeshInstance3D.new()
	var road_mesh := BoxMesh.new()
	road_mesh.size = Vector3(258.0, 0.08, 11.0)
	road.mesh = road_mesh
	road.position = Vector3(0.0, 0.055, 0.0)
	road.material_override = _make_material(Color(0.12, 0.14, 0.15))
	add_child(road)

	var shoulder_material := _make_material(Color(0.48, 0.43, 0.34))
	for side in [-1.0, 1.0]:
		var shoulder := MeshInstance3D.new()
		var shoulder_mesh := BoxMesh.new()
		shoulder_mesh.size = Vector3(258.0, 0.035, 1.2)
		shoulder.mesh = shoulder_mesh
		shoulder.position = Vector3(0.0, 0.02, side * 6.0)
		shoulder.material_override = shoulder_material
		add_child(shoulder)

	var line_material := _make_material(Color(0.91, 0.82, 0.54))
	for x in range(-124, 125, 12):
		var line := MeshInstance3D.new()
		var line_mesh := BoxMesh.new()
		line_mesh.size = Vector3(5.0, 0.025, 0.12)
		line.mesh = line_mesh
		line.position = Vector3(float(x), 0.105, 0.0)
		line.material_override = line_material
		add_child(line)


func _create_region_props(index: int, center_x: float) -> void:
	match index:
		0:
			_create_building("HarborHomes", Vector3(center_x - 18.0, 0.0, -20.0), Vector3(11.0, 10.0, 11.0), Color(0.72, 0.64, 0.51))
			_create_building("HarborShop", Vector3(center_x + 15.0, 0.0, 21.0), Vector3(10.0, 7.0, 9.0), Color(0.62, 0.51, 0.40))
			_create_tree(Vector3(center_x - 24.0, 0.0, 18.0), Color(0.20, 0.38, 0.25))
			_create_tree(Vector3(center_x + 25.0, 0.0, -18.0), Color(0.20, 0.38, 0.25))
		1:
			_create_building("CoastCafe", Vector3(center_x - 18.0, 0.0, -19.0), Vector3(12.0, 6.0, 10.0), Color(0.84, 0.75, 0.58))
			_create_tree(Vector3(center_x + 22.0, 0.0, -20.0), Color(0.22, 0.40, 0.31))
			_create_tree(Vector3(center_x + 23.0, 0.0, 20.0), Color(0.22, 0.40, 0.31))
		2:
			_create_building("HighlandCabin", Vector3(center_x - 18.0, 0.0, -18.0), Vector3(10.0, 7.0, 9.0), Color(0.43, 0.32, 0.22))
			for position in [
				Vector3(center_x - 24.0, 0.0, 16.0),
				Vector3(center_x - 5.0, 0.0, 24.0),
				Vector3(center_x + 22.0, 0.0, -19.0)
			]:
				_create_tree(position, Color(0.13, 0.30, 0.19))
		3:
			_create_building("AmberFarm", Vector3(center_x + 17.0, 0.0, -18.0), Vector3(13.0, 6.5, 10.0), Color(0.61, 0.43, 0.25))
			_create_tree(Vector3(center_x - 20.0, 0.0, 21.0), Color(0.38, 0.41, 0.18))
			_create_tree(Vector3(center_x + 24.0, 0.0, 20.0), Color(0.38, 0.41, 0.18))


func _create_building(building_name: String, world_position: Vector3, size: Vector3, color: Color) -> void:
	var building := StaticBody3D.new()
	building.name = building_name
	building.position = world_position
	add_child(building)

	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	mesh_instance.position.y = size.y * 0.5
	mesh_instance.material_override = _make_material(color)
	building.add_child(mesh_instance)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position.y = size.y * 0.5
	building.add_child(collision)


func _create_tree(world_position: Vector3, leaf_color: Color) -> void:
	var tree := Node3D.new()
	tree.position = world_position
	add_child(tree)

	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.38
	trunk_mesh.height = 2.7
	trunk.mesh = trunk_mesh
	trunk.position.y = 1.35
	trunk.material_override = _make_material(Color(0.28, 0.19, 0.12))
	tree.add_child(trunk)

	var leaves := MeshInstance3D.new()
	var leaf_mesh := SphereMesh.new()
	leaf_mesh.radius = 1.45
	leaf_mesh.height = 2.7
	leaf_mesh.radial_segments = 7
	leaf_mesh.rings = 5
	leaves.mesh = leaf_mesh
	leaves.position.y = 3.0
	leaves.material_override = _make_material(leaf_color)
	tree.add_child(leaves)

	var collision := StaticBody3D.new()
	collision.position.y = 1.2
	var collider := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.3
	cylinder.height = 2.4
	collider.shape = cylinder
	collision.add_child(collider)
	tree.add_child(collision)


func _create_landmarks() -> void:
	var lighthouse := StaticBody3D.new()
	lighthouse.name = "MarsaAlNoorLighthouse"
	lighthouse.position = Vector3(-79.0, 0.0, 17.0)
	add_child(lighthouse)

	var tower := MeshInstance3D.new()
	var tower_mesh := CylinderMesh.new()
	tower_mesh.top_radius = 1.0
	tower_mesh.bottom_radius = 1.7
	tower_mesh.height = 9.0
	tower.mesh = tower_mesh
	tower.position.y = 4.5
	tower.material_override = _make_material(Color(0.78, 0.72, 0.59))
	lighthouse.add_child(tower)

	var roof := MeshInstance3D.new()
	var roof_mesh := CylinderMesh.new()
	roof_mesh.top_radius = 0.0
	roof_mesh.bottom_radius = 1.45
	roof_mesh.height = 1.7
	roof.mesh = roof_mesh
	roof.position.y = 9.8
	roof.material_override = _make_material(Color(0.40, 0.20, 0.15))
	lighthouse.add_child(roof)

	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 1.5
	shape.height = 9.0
	collision.shape = shape
	collision.position.y = 4.5
	lighthouse.add_child(collision)

	var sign := Label3D.new()
	sign.text = "MARSA AL-NOOR"
	sign.position = Vector3(-79.0, 11.0, 17.0)
	sign.font_size = 44
	sign.outline_size = 7
	sign.modulate = Color(1.0, 0.86, 0.55)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(sign)


func _create_characters() -> void:
	_create_person("ClaireBennett", "Claire Bennett", "claire", Vector3(-113.0, 0.0, -4.0), Color(0.66, 0.37, 0.49))
	_create_person("MiaBennett", "Mia Bennett", "mia", Vector3(-119.0, 0.0, 5.0), Color(0.40, 0.53, 0.74))
	_create_person("NoraBlake", "Nora Blake", "nora", Vector3(-75.0, 0.0, 11.0), Color(0.75, 0.54, 0.29))


func _create_person(node_name: String, label: String, action_id: String, world_position: Vector3, clothing_color: Color) -> void:
	var actor := INTERACTABLE_SCRIPT.new() as Node3D
	actor.name = node_name
	actor.set("action_id", action_id)
	actor.set("display_name", label)
	actor.set("interaction_text", "E — Speak")
	actor.position = world_position
	add_child(actor)

	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.34
	capsule.height = 1.55
	body.mesh = capsule
	body.position.y = 0.82
	body.material_override = _make_material(clothing_color)
	actor.add_child(body)

	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.27
	sphere.height = 0.54
	head.mesh = sphere
	head.position.y = 1.78
	head.material_override = _make_material(Color(0.82, 0.64, 0.49))
	actor.add_child(head)

	var title := Label3D.new()
	title.text = label
	title.position.y = 2.35
	title.font_size = 34
	title.outline_size = 6
	title.modulate = Color(1.0, 0.96, 0.84)
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	actor.add_child(title)


func _create_market_noticeboard() -> void:
	var board := INTERACTABLE_SCRIPT.new() as Node3D
	board.name = "HarborMarketNoticeboard"
	board.set("action_id", "market_notice")
	board.set("display_name", "Harbor Market noticeboard")
	board.set("interaction_text", "E — Inspect noticeboard")
	board.position = Vector3(-74.8, 0.0, 19.0)
	add_child(board)

	var frame := MeshInstance3D.new()
	var frame_mesh := BoxMesh.new()
	frame_mesh.size = Vector3(1.75, 1.55, 0.16)
	frame.mesh = frame_mesh
	frame.position = Vector3(0.0, 1.15, 0.0)
	frame.material_override = _make_material(Color(0.24, 0.16, 0.11))
	board.add_child(frame)

	var notice_panel := MeshInstance3D.new()
	var panel_mesh := BoxMesh.new()
	panel_mesh.size = Vector3(1.48, 1.28, 0.055)
	notice_panel.mesh = panel_mesh
	notice_panel.position = Vector3(0.0, 1.15, -0.11)
	notice_panel.material_override = _make_material(Color(0.82, 0.73, 0.54))
	board.add_child(notice_panel)

	for post_x in [-0.58, 0.58]:
		var post := MeshInstance3D.new()
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(0.13, 1.0, 0.13)
		post.mesh = post_mesh
		post.position = Vector3(post_x, 0.5, 0.0)
		post.material_override = _make_material(Color(0.31, 0.21, 0.14))
		board.add_child(post)

	var heading := Label3D.new()
	heading.text = "HARBOR MARKET"
	heading.position = Vector3(0.0, 1.48, -0.15)
	heading.font_size = 20
	heading.outline_size = 3
	heading.modulate = Color(0.20, 0.16, 0.12)
	board.add_child(heading)

	var notice := Label3D.new()
	notice.text = "SHIPPING NOTICE\nCHECK WITH NORA"
	notice.position = Vector3(0.0, 0.95, -0.15)
	notice.font_size = 15
	notice.outline_size = 2
	notice.modulate = Color(0.25, 0.20, 0.14)
	board.add_child(notice)


func _create_market_interior() -> void:
	var room := Node3D.new()
	room.name = "HarborMarketInterior"
	room.position = Vector3(-81.0, 0.0, 36.0)
	add_child(room)

	var floor_body := StaticBody3D.new()
	floor_body.name = "MarketFloor"
	floor_body.position = Vector3(0.0, -0.25, 0.0)
	room.add_child(floor_body)
	var floor_mesh := MeshInstance3D.new()
	var floor_box := BoxMesh.new()
	floor_box.size = Vector3(12.0, 0.5, 14.0)
	floor_mesh.mesh = floor_box
	floor_mesh.material_override = _make_material(Color(0.42, 0.34, 0.25))
	floor_body.add_child(floor_mesh)
	var floor_collision := CollisionShape3D.new()
	floor_collision.name = "FloorCollision"
	var floor_shape := BoxShape3D.new()
	floor_shape.size = floor_box.size
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)

	_create_market_wall(room, "WestWall", Vector3(-6.0, 1.8, 0.0), Vector3(0.35, 3.6, 14.0), Color(0.63, 0.53, 0.41))
	_create_market_wall(room, "EastWall", Vector3(6.0, 1.8, 0.0), Vector3(0.35, 3.6, 14.0), Color(0.63, 0.53, 0.41))
	_create_market_wall(room, "SouthWall", Vector3(0.0, 1.8, 7.0), Vector3(12.0, 3.6, 0.35), Color(0.63, 0.53, 0.41))
	_create_market_wall(room, "NorthWallLeft", Vector3(-3.75, 1.8, -7.0), Vector3(4.5, 3.6, 0.35), Color(0.63, 0.53, 0.41))
	_create_market_wall(room, "NorthWallRight", Vector3(3.75, 1.8, -7.0), Vector3(4.5, 3.6, 0.35), Color(0.63, 0.53, 0.41))
	_create_market_wall(room, "EntranceLintel", Vector3(0.0, 3.25, -7.0), Vector3(3.0, 0.7, 0.35), Color(0.45, 0.31, 0.20))

	var awning := MeshInstance3D.new()
	var awning_mesh := BoxMesh.new()
	awning_mesh.size = Vector3(11.5, 0.18, 5.5)
	awning.mesh = awning_mesh
	awning.position = Vector3(0.0, 3.85, 3.8)
	awning.material_override = _make_material(Color(0.69, 0.38, 0.25))
	room.add_child(awning)

	var rear_shelf := MeshInstance3D.new()
	var shelf_mesh := BoxMesh.new()
	shelf_mesh.size = Vector3(0.7, 2.3, 4.5)
	rear_shelf.mesh = shelf_mesh
	rear_shelf.position = Vector3(-4.8, 1.15, 1.0)
	rear_shelf.material_override = _make_material(Color(0.29, 0.20, 0.14))
	room.add_child(rear_shelf)

	var counter := MeshInstance3D.new()
	var counter_mesh := BoxMesh.new()
	counter_mesh.size = Vector3(4.4, 1.0, 0.9)
	counter.mesh = counter_mesh
	counter.position = Vector3(0.0, 0.5, 2.4)
	counter.material_override = _make_material(Color(0.34, 0.22, 0.14))
	room.add_child(counter)

	for item_index in range(3):
		var crate := MeshInstance3D.new()
		var crate_mesh := BoxMesh.new()
		crate_mesh.size = Vector3(0.72, 0.42, 0.62)
		crate.mesh = crate_mesh
		crate.position = Vector3(-1.25 + item_index * 1.25, 1.22, 2.35)
		crate.material_override = _make_material(
			[Color(0.48, 0.62, 0.29), Color(0.76, 0.48, 0.22), Color(0.72, 0.28, 0.19)][item_index]
		)
		room.add_child(crate)

	var shop_title := Label3D.new()
	shop_title.text = "HARBOR MARKET — LOCAL GOODS"
	shop_title.position = Vector3(0.0, 3.0, 6.7)
	shop_title.font_size = 28
	shop_title.outline_size = 5
	shop_title.modulate = Color(1.0, 0.88, 0.60)
	shop_title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	room.add_child(shop_title)

	var entry := INTERACTABLE_SCRIPT.new() as Node3D
	entry.name = "HarborMarketEntry"
	entry.set("action_id", "market_enter")
	entry.set("display_name", "Enter Harbor Market")
	entry.set("interaction_text", "E — Enter shop")
	entry.position = Vector3(-74.5, 0.0, 21.0)
	add_child(entry)

	var exit_actor := INTERACTABLE_SCRIPT.new() as Node3D
	exit_actor.name = "HarborMarketExit"
	exit_actor.set("action_id", "market_exit")
	exit_actor.set("display_name", "Exit Harbor Market")
	exit_actor.set("interaction_text", "E — Exit shop")
	exit_actor.position = Vector3(0.0, 0.0, -5.6)
	room.add_child(exit_actor)

	var shop_actor := INTERACTABLE_SCRIPT.new() as Node3D
	shop_actor.name = "MarketShopCounter"
	shop_actor.set("action_id", "market_shop")
	shop_actor.set("display_name", "Harbor Market counter")
	shop_actor.set("interaction_text", "E — Browse and trade")
	shop_actor.position = Vector3(0.0, 0.0, 1.4)
	room.add_child(shop_actor)


func _create_sapphire_cafe_delivery_counter() -> void:
	var counter := Node3D.new()
	counter.name = "SapphireCoastCafeCounter"
	counter.position = Vector3(-50.0, 0.0, -17.2)
	add_child(counter)

	var counter_mesh := MeshInstance3D.new()
	var counter_box := BoxMesh.new()
	counter_box.size = Vector3(2.8, 1.0, 0.8)
	counter_mesh.mesh = counter_box
	counter_mesh.position = Vector3.ZERO
	counter_mesh.material_override = _make_material(Color(0.36, 0.24, 0.17))
	counter.add_child(counter_mesh)

	var awning := MeshInstance3D.new()
	var awning_box := BoxMesh.new()
	awning_box.size = Vector3(3.6, 0.16, 1.8)
	awning.mesh = awning_box
	awning.position = Vector3(0.0, 2.25, 0.0)
	awning.material_override = _make_material(Color(0.72, 0.43, 0.26))
	counter.add_child(awning)

	var sign := Label3D.new()
	sign.text = "SAPPHIRE COAST CAFE"
	sign.position = Vector3(0.0, 2.65, -0.52)
	sign.font_size = 24
	sign.outline_size = 4
	sign.modulate = Color(1.0, 0.88, 0.62)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	counter.add_child(sign)

	var delivery := INTERACTABLE_SCRIPT.new() as Node3D
	delivery.name = "SapphireCafeDeliveryPoint"
	delivery.set("action_id", "sapphire_cafe_delivery")
	delivery.set("display_name", "Sapphire Coast Cafe delivery counter")
	delivery.set("interaction_text", "E — Deliver fruit basket")
	delivery.position = Vector3(-50.0, 0.0, -16.5)
	add_child(delivery)


func _create_signal_relay_panels() -> void:
	_create_signal_relay_panel(
		"LighthouseSignalRelay",
		"marsa_al_noor_signal",
		"signal_lighthouse",
		"MARSA SIGNAL",
		Vector3(-81.0, 0.0, 17.0),
		Color(0.28, 0.72, 0.82)
	)
	_create_signal_relay_panel(
		"PineHighlandsSignalRelay",
		"pine_highlands_signal",
		"signal_pine",
		"PINE RELAY",
		Vector3(16.0, 0.0, -18.0),
		Color(0.42, 0.76, 0.43)
	)
	_create_signal_relay_panel(
		"AmberValleySignalRelay",
		"amber_valley_signal",
		"signal_amber",
		"AMBER RELAY",
		Vector3(115.0, 0.0, -18.0),
		Color(0.91, 0.65, 0.28)
	)


func _create_signal_relay_panel(
	node_name: String,
	station_id: String,
	action_id: String,
	label_text: String,
	world_position: Vector3,
	accent_color: Color
) -> void:
	var relay := INTERACTABLE_SCRIPT.new() as Node3D
	relay.name = node_name
	relay.set_meta("repair_station_id", station_id)
	relay.add_to_group("repair_stations")
	relay.set("action_id", action_id)
	relay.set("display_name", label_text)
	relay.set("interaction_text", "E — Activate signal relay")
	relay.position = world_position
	add_child(relay)

	var cabinet := StaticBody3D.new()
	cabinet.name = "RelayCabinet"
	cabinet.position.y = 0.55
	relay.add_child(cabinet)

	var cabinet_mesh := MeshInstance3D.new()
	cabinet_mesh.name = "CabinetMesh"
	var cabinet_box := BoxMesh.new()
	cabinet_box.size = Vector3(0.72, 1.1, 0.42)
	cabinet_mesh.mesh = cabinet_box
	cabinet_mesh.material_override = _make_material(Color(0.16, 0.19, 0.21))
	cabinet.add_child(cabinet_mesh)

	var cabinet_collision := CollisionShape3D.new()
	cabinet_collision.name = "CabinetCollision"
	var cabinet_shape := BoxShape3D.new()
	cabinet_shape.size = cabinet_box.size
	cabinet_collision.shape = cabinet_shape
	cabinet.add_child(cabinet_collision)

	var status_lamp := MeshInstance3D.new()
	status_lamp.name = "SignalStatusLamp"
	var lamp_mesh := SphereMesh.new()
	lamp_mesh.radius = 0.13
	lamp_mesh.height = 0.26
	status_lamp.mesh = lamp_mesh
	status_lamp.position = Vector3(0.0, 1.27, -0.23)
	status_lamp.material_override = _make_material(accent_color)
	relay.add_child(status_lamp)

	var label := Label3D.new()
	label.text = label_text
	label.position = Vector3(0.0, 1.72, 0.0)
	label.font_size = 20
	label.outline_size = 4
	label.modulate = accent_color.lightened(0.15)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	relay.add_child(label)

	var status_label := Label3D.new()
	status_label.name = "StationStatusLabel"
	status_label.text = "OFFLINE"
	status_label.position = Vector3(0.0, 1.42, 0.18)
	status_label.font_size = 14
	status_label.outline_size = 3
	status_label.modulate = Color(0.55, 0.62, 0.66)
	status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	relay.add_child(status_label)
	set_repair_station_state(station_id, "offline")


func set_repair_station_state(station_id: String, state: String) -> bool:
	var state_colors := {
		"offline": Color(0.35, 0.42, 0.46),
		"powered": Color(0.20, 0.92, 0.48),
		"damaged": Color(0.94, 0.27, 0.20)
	}
	if not state_colors.has(state):
		return false
	for relay in get_tree().get_nodes_in_group("repair_stations"):
		if str(relay.get_meta("repair_station_id", "")) != station_id:
			continue
		var lamp := relay.get_node_or_null("SignalStatusLamp") as MeshInstance3D
		var status_label := relay.get_node_or_null("StationStatusLabel") as Label3D
		if lamp == null or status_label == null:
			return false
		var color: Color = state_colors[state]
		var material := _make_material(color)
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 0.8
		lamp.material_override = material
		status_label.text = state.to_upper()
		status_label.modulate = color.lightened(0.12)
		relay.set("interaction_text", "E — Activate signal relay" if state == "offline" else "Signal relay " + state.to_upper())
		return true
	return false


func get_repair_station_visual_state(station_id: String) -> String:
	for relay in get_tree().get_nodes_in_group("repair_stations"):
		if str(relay.get_meta("repair_station_id", "")) == station_id:
			var status_label := relay.get_node_or_null("StationStatusLabel") as Label3D
			return status_label.text if status_label != null else ""
	return ""


func _create_market_wall(
	parent: Node3D,
	wall_name: String,
	local_position: Vector3,
	size: Vector3,
	color: Color
) -> void:
	var wall := StaticBody3D.new()
	wall.name = wall_name
	wall.position = local_position
	parent.add_child(wall)

	var wall_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	wall_mesh.mesh = box
	wall_mesh.material_override = _make_material(color)
	wall.add_child(wall_mesh)

	var collision := CollisionShape3D.new()
	collision.name = "WallCollision"
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	wall.add_child(collision)


func _create_vehicle_service_garage() -> void:
	var garage := Node3D.new()
	garage.name = "HarborVehicleServiceGarage"
	garage.position = get_vehicle_service_bay_position()
	add_child(garage)

	var floor_body := StaticBody3D.new()
	floor_body.name = "ServiceBayFloor"
	floor_body.position.y = -0.15
	garage.add_child(floor_body)
	var floor_mesh := MeshInstance3D.new()
	var floor_box := BoxMesh.new()
	floor_box.size = Vector3(VEHICLE_SERVICE_BAY_HALF_EXTENTS.x * 2.0, 0.3, VEHICLE_SERVICE_BAY_HALF_EXTENTS.y * 2.0)
	floor_mesh.mesh = floor_box
	floor_mesh.material_override = _make_material(Color(0.28, 0.31, 0.34))
	floor_body.add_child(floor_mesh)
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = floor_box.size
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)

	var roof := MeshInstance3D.new()
	var roof_box := BoxMesh.new()
	roof_box.size = Vector3(10.0, 0.28, 8.0)
	roof.mesh = roof_box
	roof.position = Vector3(0.0, 4.5, 0.0)
	roof.material_override = _make_material(Color(0.18, 0.23, 0.27))
	garage.add_child(roof)

	for x in [-4.35, 4.35]:
		for z in [-3.25, 3.25]:
			var column := MeshInstance3D.new()
			var column_box := BoxMesh.new()
			column_box.size = Vector3(0.32, 4.5, 0.32)
			column.mesh = column_box
			column.position = Vector3(x, 2.25, z)
			column.material_override = _make_material(Color(0.36, 0.40, 0.43))
			garage.add_child(column)

	var service_pad := MeshInstance3D.new()
	var pad_box := BoxMesh.new()
	pad_box.size = Vector3(3.8, 0.08, 6.2)
	service_pad.mesh = pad_box
	service_pad.position = Vector3(0.0, 0.08, 0.0)
	service_pad.material_override = _make_material(Color(0.52, 0.55, 0.58))
	garage.add_child(service_pad)

	var sign := Label3D.new()
	sign.text = "HARBOR AUTO SERVICE"
	sign.position = Vector3(0.0, 3.85, -3.7)
	sign.font_size = 28
	sign.outline_size = 5
	sign.modulate = Color(1.0, 0.86, 0.57)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	garage.add_child(sign)

func _create_vehicle_service_reception() -> void:
	var reception := Node3D.new()
	reception.name = "HarborServiceReception"
	reception.position = SERVICE_RECEPTION_CENTER
	add_child(reception)

	var floor_body := StaticBody3D.new()
	floor_body.name = "ReceptionFloor"
	floor_body.position = Vector3(0.0, -0.15, 0.0)
	reception.add_child(floor_body)
	var floor_mesh := MeshInstance3D.new()
	var floor_box := BoxMesh.new()
	floor_box.size = Vector3(8.0, 0.3, 7.0)
	floor_mesh.mesh = floor_box
	floor_mesh.material_override = _make_material(Color(0.36, 0.38, 0.37))
	floor_body.add_child(floor_mesh)
	var floor_collision := CollisionShape3D.new()
	floor_collision.name = "FloorCollision"
	var floor_shape := BoxShape3D.new()
	floor_shape.size = floor_box.size
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)

	var wall_color := Color(0.58, 0.55, 0.46)
	_create_market_wall(reception, "WestWall", Vector3(-4.0, 1.8, 0.0), Vector3(0.3, 3.6, 7.0), wall_color)
	_create_market_wall(reception, "NorthWall", Vector3(0.0, 1.8, -3.5), Vector3(8.0, 3.6, 0.3), wall_color)
	_create_market_wall(reception, "SouthWall", Vector3(0.0, 1.8, 3.5), Vector3(8.0, 3.6, 0.3), wall_color)
	_create_market_wall(reception, "EastWallLeft", Vector3(4.0, 1.8, -2.4), Vector3(0.3, 3.6, 2.2), wall_color)
	_create_market_wall(reception, "EastWallRight", Vector3(4.0, 1.8, 2.4), Vector3(0.3, 3.6, 2.2), wall_color)
	_create_market_wall(reception, "EntranceLintel", Vector3(4.0, 3.25, 0.0), Vector3(0.3, 0.7, 2.6), Color(0.38, 0.31, 0.23))

	var roof_beams := [
		{"name": "RoofNorthBeam", "position": Vector3(0.0, 3.62, -3.3), "size": Vector3(8.0, 0.22, 0.4)},
		{"name": "RoofSouthBeam", "position": Vector3(0.0, 3.62, 3.3), "size": Vector3(8.0, 0.22, 0.4)},
		{"name": "RoofWestBeam", "position": Vector3(-3.8, 3.62, 0.0), "size": Vector3(0.4, 0.22, 6.6)},
		{"name": "RoofEastBeam", "position": Vector3(3.8, 3.62, 0.0), "size": Vector3(0.4, 0.22, 6.6)}
	]
	for beam_data in roof_beams:
		var beam := MeshInstance3D.new()
		beam.name = str(beam_data["name"])
		var beam_box := BoxMesh.new()
		beam_box.size = beam_data["size"]
		beam.mesh = beam_box
		beam.position = beam_data["position"]
		beam.material_override = _make_material(Color(0.20, 0.25, 0.28))
		reception.add_child(beam)

	var reception_desk := StaticBody3D.new()
	reception_desk.name = "ReceptionDesk"
	reception_desk.position = Vector3(-2.0, 0.55, -1.45)
	reception.add_child(reception_desk)
	var desk_mesh := MeshInstance3D.new()
	var desk_box := BoxMesh.new()
	desk_box.size = Vector3(2.6, 1.1, 0.8)
	desk_mesh.mesh = desk_box
	desk_mesh.material_override = _make_material(Color(0.30, 0.22, 0.16))
	reception_desk.add_child(desk_mesh)
	var desk_collision := CollisionShape3D.new()
	var desk_shape := BoxShape3D.new()
	desk_shape.size = desk_box.size
	desk_collision.shape = desk_shape
	reception_desk.add_child(desk_collision)

	var parts_rack := MeshInstance3D.new()
	var rack_box := BoxMesh.new()
	rack_box.size = Vector3(0.16, 1.8, 2.2)
	parts_rack.mesh = rack_box
	parts_rack.position = Vector3(-3.72, 1.2, 1.35)
	parts_rack.material_override = _make_material(Color(0.26, 0.31, 0.32))
	reception.add_child(parts_rack)

	var reception_title := Label3D.new()
	reception_title.text = "HARBOR AUTO SERVICE — RECEPTION"
	reception_title.position = Vector3(0.0, 2.85, -3.22)
	reception_title.font_size = 22
	reception_title.outline_size = 4
	reception_title.modulate = Color(1.0, 0.86, 0.57)
	reception_title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	reception.add_child(reception_title)

	var threshold := MeshInstance3D.new()
	var threshold_box := BoxMesh.new()
	threshold_box.size = Vector3(2.0, 0.08, 2.6)
	threshold.mesh = threshold_box
	threshold.position = Vector3(4.9, 0.02, 0.0)
	threshold.material_override = _make_material(Color(0.50, 0.47, 0.39))
	reception.add_child(threshold)

	var awning := MeshInstance3D.new()
	var awning_box := BoxMesh.new()
	awning_box.size = Vector3(2.3, 0.18, 3.4)
	awning.mesh = awning_box
	awning.position = Vector3(5.0, 3.05, 0.0)
	awning.material_override = _make_material(Color(0.55, 0.34, 0.22))
	reception.add_child(awning)

	var walkway := MeshInstance3D.new()
	walkway.name = "HarborServiceReceptionWalkway"
	var walkway_box := BoxMesh.new()
	walkway_box.size = Vector3(7.0, 0.08, 1.8)
	walkway.mesh = walkway_box
	walkway.position = SERVICE_RECEPTION_CENTER + Vector3(7.5, 0.06, 0.0)
	walkway.material_override = _make_material(Color(0.46, 0.45, 0.40))
	add_child(walkway)

	var entry := INTERACTABLE_SCRIPT.new() as Node3D
	entry.name = "HarborServiceReceptionEntry"
	entry.set("action_id", "harbor_service_office_enter")
	entry.set("display_name", "Harbor Auto Service reception")
	entry.set("interaction_text", "E — Enter service reception")
	entry.position = SERVICE_RECEPTION_CENTER + Vector3(5.2, 0.0, 0.0)
	add_child(entry)

	var exit_actor := INTERACTABLE_SCRIPT.new() as Node3D
	exit_actor.name = "ServiceReceptionExit"
	exit_actor.set("action_id", "harbor_service_office_exit")
	exit_actor.set("display_name", "Leave service reception")
	exit_actor.set("interaction_text", "E — Leave service reception")
	exit_actor.position = Vector3(3.1, 0.0, 0.0)
	reception.add_child(exit_actor)

	var terminal := INTERACTABLE_SCRIPT.new() as Node3D
	terminal.name = "ServiceTerminal"
	terminal.set("action_id", "harbor_vehicle_service")
	terminal.set("display_name", "Harbor Auto Service")
	terminal.set("interaction_text", "E — Repair parked vehicle")
	terminal.position = Vector3(-0.8, 0.0, 0.8)
	reception.add_child(terminal)

	var terminal_body := MeshInstance3D.new()
	var terminal_box := BoxMesh.new()
	terminal_box.size = Vector3(0.75, 1.15, 0.55)
	terminal_body.mesh = terminal_box
	terminal_body.position = Vector3(0.0, 0.58, 0.0)
	terminal_body.material_override = _make_material(Color(0.12, 0.36, 0.40))
	terminal.add_child(terminal_body)

	var terminal_label := Label3D.new()
	terminal_label.text = "SERVICE"
	terminal_label.position = Vector3(0.0, 1.35, 0.0)
	terminal_label.font_size = 18
	terminal_label.outline_size = 3
	terminal_label.modulate = Color(0.88, 0.96, 0.94)
	terminal_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	terminal.add_child(terminal_label)


func _create_starting_vehicle() -> void:
	var car := CAR_SCRIPT.new() as CharacterBody3D
	car.name = "HarborSedan"
	car.position = Vector3(-104.0, 0.0, 8.0)
	add_child(car)


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	return material
