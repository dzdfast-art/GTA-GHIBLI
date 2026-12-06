extends Node

## Streams seventy-two original terrain tiles into the four open-world districts.
## Each district receives twelve adjacent terrain tiles with static collision.
const TERRAIN_TILES := [
	{"district": "HarborCity", "tile": "harbor_rail_yards",  "resource_path": "res://assets/environment/terrain/expansion_150mb/harbor_rail_yards.obj", "offset": Vector3.ZERO},
	{"district": "HarborCity", "tile": "harbor_tidal_marsh",  "resource_path": "res://assets/environment/terrain/expansion_300mb/harbor_tidal_marsh.obj", "offset": Vector3(28.0, 0.0, 0.0)},
	{"district": "HarborCity", "tile": "harbor_container_flats",  "resource_path": "res://assets/environment/terrain/expansion_300mb/harbor_container_flats.obj", "offset": Vector3(0.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "pine_cedar_ridge",  "resource_path": "res://assets/environment/terrain/expansion_150mb/pine_cedar_ridge.obj", "offset": Vector3.ZERO},
	{"district": "PineHighlands", "tile": "pine_misty_bowl",  "resource_path": "res://assets/environment/terrain/expansion_300mb/pine_misty_bowl.obj", "offset": Vector3(28.0, 0.0, 0.0)},
	{"district": "PineHighlands", "tile": "pine_needle_ridge",  "resource_path": "res://assets/environment/terrain/expansion_300mb/pine_needle_ridge.obj", "offset": Vector3(0.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "amber_orchard_slope",  "resource_path": "res://assets/environment/terrain/expansion_150mb/amber_orchard_slope.obj", "offset": Vector3.ZERO},
	{"district": "AmberValley", "tile": "amber_rolling_fields",  "resource_path": "res://assets/environment/terrain/expansion_300mb/amber_rolling_fields.obj", "offset": Vector3(28.0, 0.0, 0.0)},
	{"district": "AmberValley", "tile": "amber_orchard_steps",  "resource_path": "res://assets/environment/terrain/expansion_300mb/amber_orchard_steps.obj", "offset": Vector3(0.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "sapphire_tidal_shelf",  "resource_path": "res://assets/environment/terrain/expansion_150mb/sapphire_tidal_shelf.obj", "offset": Vector3.ZERO},
	{"district": "SapphireCoast", "tile": "sapphire_sea_cliffs",  "resource_path": "res://assets/environment/terrain/expansion_300mb/sapphire_sea_cliffs.obj", "offset": Vector3(28.0, 0.0, 0.0)},
	{"district": "SapphireCoast", "tile": "sapphire_coral_shelf",  "resource_path": "res://assets/environment/terrain/expansion_300mb/sapphire_coral_shelf.obj", "offset": Vector3(0.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "harbor_floodplain_west",  "resource_path": "res://assets/environment/terrain/expansion_150mb/harbor_floodplain_west.obj", "offset": Vector3(56.0, 0.0, 0.0)},
	{"district": "HarborCity", "tile": "harbor_old_quarry",  "resource_path": "res://assets/environment/terrain/expansion_150mb/harbor_old_quarry.obj", "offset": Vector3(84.0, 0.0, 0.0)},
	{"district": "HarborCity", "tile": "harbor_outer_marsh",  "resource_path": "res://assets/environment/terrain/expansion_150mb/harbor_outer_marsh.obj", "offset": Vector3(28.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "harbor_rail_flats",  "resource_path": "res://assets/environment/terrain/expansion_150mb/harbor_rail_flats.obj", "offset": Vector3(56.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "urban_canal_banks",  "resource_path": "res://assets/environment/terrain/expansion_150mb/urban_canal_banks.obj", "offset": Vector3(84.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "highland_switchbacks",  "resource_path": "res://assets/environment/terrain/expansion_150mb/highland_switchbacks.obj", "offset": Vector3(56.0, 0.0, 0.0)},
	{"district": "PineHighlands", "tile": "northern_forest_bowl",  "resource_path": "res://assets/environment/terrain/expansion_150mb/northern_forest_bowl.obj", "offset": Vector3(84.0, 0.0, 0.0)},
	{"district": "PineHighlands", "tile": "pine_fog_valley",  "resource_path": "res://assets/environment/terrain/expansion_150mb/pine_fog_valley.obj", "offset": Vector3(28.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "pine_forest_bowl",  "resource_path": "res://assets/environment/terrain/expansion_150mb/pine_forest_bowl.obj", "offset": Vector3(56.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "pine_needle_uplands",  "resource_path": "res://assets/environment/terrain/expansion_150mb/pine_needle_uplands.obj", "offset": Vector3(84.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "amber_river_meanders",  "resource_path": "res://assets/environment/terrain/expansion_150mb/amber_river_meanders.obj", "offset": Vector3(56.0, 0.0, 0.0)},
	{"district": "AmberValley", "tile": "amber_valley_terraces",  "resource_path": "res://assets/environment/terrain/expansion_150mb/amber_valley_terraces.obj", "offset": Vector3(84.0, 0.0, 0.0)},
	{"district": "AmberValley", "tile": "amber_wheat_basin",  "resource_path": "res://assets/environment/terrain/expansion_150mb/amber_wheat_basin.obj", "offset": Vector3(28.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "farm_irrigation_fields",  "resource_path": "res://assets/environment/terrain/expansion_150mb/farm_irrigation_fields.obj", "offset": Vector3(56.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "farmstead_lowlands",  "resource_path": "res://assets/environment/terrain/expansion_150mb/farmstead_lowlands.obj", "offset": Vector3(84.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "basalt_coast_shelves",  "resource_path": "res://assets/environment/terrain/expansion_150mb/basalt_coast_shelves.obj", "offset": Vector3(56.0, 0.0, 0.0)},
	{"district": "SapphireCoast", "tile": "coastal_bluff_west",  "resource_path": "res://assets/environment/terrain/expansion_150mb/coastal_bluff_west.obj", "offset": Vector3(84.0, 0.0, 0.0)},
	{"district": "SapphireCoast", "tile": "sapphire_headland_east",  "resource_path": "res://assets/environment/terrain/expansion_150mb/sapphire_headland_east.obj", "offset": Vector3(28.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "sapphire_tidal_flats",  "resource_path": "res://assets/environment/terrain/expansion_150mb/sapphire_tidal_flats.obj", "offset": Vector3(56.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "sapphire_wind_cliffs",  "resource_path": "res://assets/environment/terrain/expansion_150mb/sapphire_wind_cliffs.obj", "offset": Vector3(84.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "harbor_dredge_basin",  "resource_path": "res://assets/environment/terrain/expansion_300mb/harbor_dredge_basin.obj", "offset": Vector3(112.0, 0.0, 0.0)},
	{"district": "HarborCity", "tile": "heron_marsh_backwater",  "resource_path": "res://assets/environment/terrain/expansion_300mb/heron_marsh_backwater.obj", "offset": Vector3(140.0, 0.0, 0.0)},
	{"district": "HarborCity", "tile": "saltmarsh_lagoon_east",  "resource_path": "res://assets/environment/terrain/expansion_300mb/saltmarsh_lagoon_east.obj", "offset": Vector3(168.0, 0.0, 0.0)},
	{"district": "HarborCity", "tile": "riverstone_delta_bars",  "resource_path": "res://assets/environment/terrain/expansion_300mb/riverstone_delta_bars.obj", "offset": Vector3(196.0, 0.0, 0.0)},
	{"district": "PineHighlands", "tile": "pine_stone_pass",  "resource_path": "res://assets/environment/terrain/expansion_300mb/pine_stone_pass.obj", "offset": Vector3(112.0, 0.0, 0.0)},
	{"district": "PineHighlands", "tile": "pine_stone_ridge",  "resource_path": "res://assets/environment/terrain/expansion_300mb/pine_stone_ridge.obj", "offset": Vector3(140.0, 0.0, 0.0)},
	{"district": "PineHighlands", "tile": "cedar_cloud_summit",  "resource_path": "res://assets/environment/terrain/expansion_300mb/cedar_cloud_summit.obj", "offset": Vector3(168.0, 0.0, 0.0)},
	{"district": "PineHighlands", "tile": "windward_pine_escarpment",  "resource_path": "res://assets/environment/terrain/expansion_300mb/windward_pine_escarpment.obj", "offset": Vector3(196.0, 0.0, 0.0)},
	{"district": "AmberValley", "tile": "amber_dry_wash",  "resource_path": "res://assets/environment/terrain/expansion_300mb/amber_dry_wash.obj", "offset": Vector3(112.0, 0.0, 0.0)},
	{"district": "AmberValley", "tile": "copper_badlands_ridge",  "resource_path": "res://assets/environment/terrain/expansion_300mb/copper_badlands_ridge.obj", "offset": Vector3(140.0, 0.0, 0.0)},
	{"district": "AmberValley", "tile": "mesa_terrace_south",  "resource_path": "res://assets/environment/terrain/expansion_300mb/mesa_terrace_south.obj", "offset": Vector3(168.0, 0.0, 0.0)},
	{"district": "AmberValley", "tile": "ochre_dry_wash",  "resource_path": "res://assets/environment/terrain/expansion_300mb/ochre_dry_wash.obj", "offset": Vector3(196.0, 0.0, 0.0)},
	{"district": "SapphireCoast", "tile": "sapphire_salt_lagoon",  "resource_path": "res://assets/environment/terrain/expansion_300mb/sapphire_salt_lagoon.obj", "offset": Vector3(112.0, 0.0, 0.0)},
	{"district": "SapphireCoast", "tile": "sapphire_tidal_bench",  "resource_path": "res://assets/environment/terrain/expansion_300mb/sapphire_tidal_bench.obj", "offset": Vector3(140.0, 0.0, 0.0)},
	{"district": "SapphireCoast", "tile": "sapphire_tidepools_north",  "resource_path": "res://assets/environment/terrain/expansion_300mb/sapphire_tidepools_north.obj", "offset": Vector3(168.0, 0.0, 0.0)},
	{"district": "SapphireCoast", "tile": "coral_shelf_headland",  "resource_path": "res://assets/environment/terrain/expansion_300mb/coral_shelf_headland.obj", "offset": Vector3(196.0, 0.0, 0.0)},
	{"district": "HarborCity", "tile": "marsh_channel_west",  "resource_path": "res://assets/environment/terrain/expansion_150mb/marsh_channel_west.obj", "offset": Vector3(112.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "willow_marsh_islands",  "resource_path": "res://assets/environment/terrain/expansion_150mb/willow_marsh_islands.obj", "offset": Vector3(140.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "river_delta_east",  "resource_path": "res://assets/environment/terrain/expansion_150mb/river_delta_east.obj", "offset": Vector3(168.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "wetland_reed_plain",  "resource_path": "res://assets/environment/terrain/expansion_150mb/wetland_reed_plain.obj", "offset": Vector3(196.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "lake_mirror_basin",  "resource_path": "res://assets/environment/terrain/expansion_150mb/lake_mirror_basin.obj", "offset": Vector3(224.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "willow_village_outer_hills",  "resource_path": "res://assets/environment/terrain/expansion_150mb/willow_village_outer_hills.obj", "offset": Vector3(252.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "cedar_plateau_west",  "resource_path": "res://assets/environment/terrain/expansion_150mb/cedar_plateau_west.obj", "offset": Vector3(112.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "granite_crown_east",  "resource_path": "res://assets/environment/terrain/expansion_150mb/granite_crown_east.obj", "offset": Vector3(140.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "granite_foothill_east",  "resource_path": "res://assets/environment/terrain/expansion_150mb/granite_foothill_east.obj", "offset": Vector3(168.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "granite_ravine_west",  "resource_path": "res://assets/environment/terrain/expansion_150mb/granite_ravine_west.obj", "offset": Vector3(196.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "granite_ridge_summit",  "resource_path": "res://assets/environment/terrain/expansion_150mb/granite_ridge_summit.obj", "offset": Vector3(224.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "mountain_pass_upper",  "resource_path": "res://assets/environment/terrain/expansion_150mb/mountain_pass_upper.obj", "offset": Vector3(252.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "desert_mesa_fields",  "resource_path": "res://assets/environment/terrain/expansion_150mb/desert_mesa_fields.obj", "offset": Vector3(112.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "desert_wash_plateau",  "resource_path": "res://assets/environment/terrain/expansion_150mb/desert_wash_plateau.obj", "offset": Vector3(140.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "orchard_copse_hills",  "resource_path": "res://assets/environment/terrain/expansion_150mb/orchard_copse_hills.obj", "offset": Vector3(168.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "orchard_ridge_south",  "resource_path": "res://assets/environment/terrain/expansion_150mb/orchard_ridge_south.obj", "offset": Vector3(196.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "orchard_terraces_north",  "resource_path": "res://assets/environment/terrain/expansion_150mb/orchard_terraces_north.obj", "offset": Vector3(224.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "red_canyon_rim_north",  "resource_path": "res://assets/environment/terrain/expansion_150mb/red_canyon_rim_north.obj", "offset": Vector3(252.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "basalt_coastal_spur",  "resource_path": "res://assets/environment/terrain/expansion_150mb/basalt_coastal_spur.obj", "offset": Vector3(112.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "sapphire_coast_rock_shelf",  "resource_path": "res://assets/environment/terrain/expansion_150mb/sapphire_coast_rock_shelf.obj", "offset": Vector3(140.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "sapphire_wind_headland",  "resource_path": "res://assets/environment/terrain/expansion_300mb/sapphire_wind_headland.obj", "offset": Vector3(168.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "seagrass_coastal_plain",  "resource_path": "res://assets/environment/terrain/expansion_300mb/seagrass_coastal_plain.obj", "offset": Vector3(196.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "whitecliff_staircase",  "resource_path": "res://assets/environment/terrain/expansion_300mb/whitecliff_staircase.obj", "offset": Vector3(224.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "red_bridge_ravine_east",  "resource_path": "res://assets/environment/terrain/expansion_300mb/red_bridge_ravine_east.obj", "offset": Vector3(252.0, 0.0, 28.0)},
]

var _attached_count := 0
var _collision_count := 0
var _pending_tiles: Dictionary = {}
var _loaded_tiles: Dictionary = {}
var _failed_tiles: Dictionary = {}
var _stream_log_elapsed := 0.0
var _stream_origin := Vector3.ZERO
var _has_stream_origin := false

# The player starts near Willow Village. Terrain OBJ files are requested only
# once the player approaches their district; no OBJ imports or trimesh shapes
# are created synchronously during main-scene startup.
const VISUAL_LOAD_RADIUS := 12.0
const COLLISION_BUILD_RADIUS := 30.0
const COLLISION_STARTUP_GRACE_DISTANCE := 32.0
const STREAM_STATUS_INTERVAL := 5.0


func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var regions := get_parent().get_node_or_null("OpenWorldRegions") as Node3D
	if player == null or regions == null:
		return
	if not _has_stream_origin:
		_stream_origin = player.global_position
		_has_stream_origin = true

	_request_nearby_tiles(player, regions)
	_collect_completed_loads()
	_build_nearby_collisions(player)
	_log_stream_status(delta)


func _request_nearby_tiles(player: Node3D, regions: Node3D) -> void:
	for tile_data in TERRAIN_TILES:
		var tile_name := str(tile_data["tile"])
		if _loaded_tiles.has(tile_name) or _pending_tiles.has(tile_name) or _failed_tiles.has(tile_name):
			continue

		var district := regions.get_node_or_null(str(tile_data["district"])) as Node3D
		if district == null:
			continue

		var offset: Vector3 = tile_data["offset"]
		var world_center := district.to_global(offset)
		if player.global_position.distance_to(world_center) > VISUAL_LOAD_RADIUS:
			continue

		var resource_path := str(tile_data["resource_path"])
		var request_error: Error = ResourceLoader.load_threaded_request(resource_path)
		if request_error != OK:
			_failed_tiles[tile_name] = true
			push_warning(
				"Terrain expansion: background request failed for %s (error %d)"
				% [tile_name, request_error]
			)
			continue

		_pending_tiles[tile_name] = {
			"path": resource_path,
			"district": district,
			"offset": offset,
			"world_center": world_center,
		}


func _collect_completed_loads() -> void:
	for tile_name_variant in _pending_tiles.keys():
		var tile_name := str(tile_name_variant)
		var pending: Dictionary = _pending_tiles[tile_name]
		var resource_path := str(pending["path"])
		var status := ResourceLoader.load_threaded_get_status(resource_path)

		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_failed_tiles[tile_name] = true
			_pending_tiles.erase(tile_name)
			push_warning("Terrain expansion: background import failed for " + tile_name)
			continue
		if status != ResourceLoader.THREAD_LOAD_LOADED:
			continue

		var source: Resource = ResourceLoader.load_threaded_get(resource_path)
		var mesh := _extract_mesh(source)
		_pending_tiles.erase(tile_name)
		if mesh == null:
			_failed_tiles[tile_name] = true
			push_warning("Terrain expansion: no mesh was found in " + tile_name)
			continue

		var district := pending["district"] as Node3D
		if not is_instance_valid(district):
			continue
		var offset: Vector3 = pending["offset"]
		var tile := MeshInstance3D.new()
		tile.name = "ExpansionTerrain_" + tile_name
		tile.mesh = mesh
		tile.position = offset + Vector3(0.0, 0.08, 0.0)
		tile.scale = Vector3(0.18, 0.10, 0.18)
		tile.visibility_range_end = 420.0
		tile.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		tile.add_to_group("world_terrain_chunks")
		district.add_child(tile)

		_loaded_tiles[tile_name] = {
			"mesh": mesh,
			"node": tile,
			"district": district,
			"offset": offset,
			"collision_created": false,
		}
		_attached_count += 1


func _build_nearby_collisions(player: Node3D) -> void:
	# Avoid constructing even one large triangle mesh during the initial
	# gameplay window. The main world floor already supports movement at spawn.
	if not _has_stream_origin or player.global_position.distance_to(_stream_origin) < COLLISION_STARTUP_GRACE_DISTANCE:
		return
	for tile_name_variant in _loaded_tiles.keys():
		var tile_name := str(tile_name_variant)
		var tile_data: Dictionary = _loaded_tiles[tile_name]
		if bool(tile_data["collision_created"]):
			continue

		var tile_node := tile_data["node"] as MeshInstance3D
		var district := tile_data["district"] as Node3D
		if not is_instance_valid(tile_node) or not is_instance_valid(district):
			continue
		var distance := player.global_position.distance_to(tile_node.global_position)
		if distance > COLLISION_BUILD_RADIUS:
			continue

		# Expensive triangle collision is generated only for terrain the player
		# is about to traverse, not for all districts at application startup.
		var terrain_mesh := tile_data["mesh"] as Mesh
		var collision_shape := terrain_mesh.create_trimesh_shape()
		if collision_shape == null:
			push_warning("Terrain expansion: collision generation failed for " + tile_name)
			tile_data["collision_created"] = true
			_loaded_tiles[tile_name] = tile_data
			continue

		var collision_body := StaticBody3D.new()
		collision_body.name = "ExpansionTerrainCollision_" + tile_name
		collision_body.position = tile_node.position
		collision_body.scale = tile_node.scale
		collision_body.collision_layer = 1
		collision_body.collision_mask = 1
		var collision := CollisionShape3D.new()
		collision.name = "TerrainCollisionShape"
		collision.shape = collision_shape
		collision_body.add_child(collision)
		district.add_child(collision_body)

		tile_data["collision_created"] = true
		_loaded_tiles[tile_name] = tile_data
		_collision_count += 1
		# Build at most one heavy terrain collision per rendered frame.
		return


func _log_stream_status(delta: float) -> void:
	if not OS.is_debug_build():
		return
	_stream_log_elapsed += delta
	if _stream_log_elapsed < STREAM_STATUS_INTERVAL:
		return
	_stream_log_elapsed = 0.0
	print(
		"GTA_GHIBLI_QA_TERRAIN definitions=%d loaded=%d pending=%d collisions=%d"
		% [TERRAIN_TILES.size(), _attached_count, _pending_tiles.size(), _collision_count]
	)


func _extract_mesh(source: Resource) -> Mesh:
	if source is Mesh:
		return source as Mesh
	if source is PackedScene:
		var instance := (source as PackedScene).instantiate()
		var mesh_instance := instance as MeshInstance3D
		if mesh_instance == null:
			var candidates := instance.find_children("*", "MeshInstance3D", true, false)
			if not candidates.is_empty():
				mesh_instance = candidates[0] as MeshInstance3D
		var result: Mesh
		if mesh_instance != null and mesh_instance.mesh != null:
			result = mesh_instance.mesh.duplicate() as Mesh
		instance.free()
		return result
	return null


func get_tile_definition_count() -> int:
	return TERRAIN_TILES.size()


func get_attached_count() -> int:
	return _attached_count


func get_pending_count() -> int:
	return _pending_tiles.size()


func get_collision_count() -> int:
	return _collision_count
