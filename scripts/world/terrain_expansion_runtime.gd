extends Node

## Streams seventy-two original terrain tiles into the four open-world districts.
## Each district receives twelve adjacent terrain tiles with static collision.

const TILE_LOAD_RADIUS := 68.0
const TILE_UNLOAD_RADIUS := 96.0
const MAX_ACTIVE_TILES := 6
const TERRAIN_TILES := [
	{"district": "HarborCity", "tile": "harbor_rail_yards", "path": "res://assets/environment/terrain/expansion_150mb/harbor_rail_yards.obj", "offset": Vector3.ZERO},
	{"district": "HarborCity", "tile": "harbor_tidal_marsh", "path": "res://assets/environment/terrain/expansion_300mb/harbor_tidal_marsh.obj", "offset": Vector3(28.0, 0.0, 0.0)},
	{"district": "HarborCity", "tile": "harbor_container_flats", "path": "res://assets/environment/terrain/expansion_300mb/harbor_container_flats.obj", "offset": Vector3(0.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "pine_cedar_ridge", "path": "res://assets/environment/terrain/expansion_150mb/pine_cedar_ridge.obj", "offset": Vector3.ZERO},
	{"district": "PineHighlands", "tile": "pine_misty_bowl", "path": "res://assets/environment/terrain/expansion_300mb/pine_misty_bowl.obj", "offset": Vector3(28.0, 0.0, 0.0)},
	{"district": "PineHighlands", "tile": "pine_needle_ridge", "path": "res://assets/environment/terrain/expansion_300mb/pine_needle_ridge.obj", "offset": Vector3(0.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "amber_orchard_slope", "path": "res://assets/environment/terrain/expansion_150mb/amber_orchard_slope.obj", "offset": Vector3.ZERO},
	{"district": "AmberValley", "tile": "amber_rolling_fields", "path": "res://assets/environment/terrain/expansion_300mb/amber_rolling_fields.obj", "offset": Vector3(28.0, 0.0, 0.0)},
	{"district": "AmberValley", "tile": "amber_orchard_steps", "path": "res://assets/environment/terrain/expansion_300mb/amber_orchard_steps.obj", "offset": Vector3(0.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "sapphire_tidal_shelf", "path": "res://assets/environment/terrain/expansion_150mb/sapphire_tidal_shelf.obj", "offset": Vector3.ZERO},
	{"district": "SapphireCoast", "tile": "sapphire_sea_cliffs", "path": "res://assets/environment/terrain/expansion_300mb/sapphire_sea_cliffs.obj", "offset": Vector3(28.0, 0.0, 0.0)},
	{"district": "SapphireCoast", "tile": "sapphire_coral_shelf", "path": "res://assets/environment/terrain/expansion_300mb/sapphire_coral_shelf.obj", "offset": Vector3(0.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "harbor_floodplain_west", "path": "res://assets/environment/terrain/expansion_150mb/harbor_floodplain_west.obj", "offset": Vector3(56.0, 0.0, 0.0)},
	{"district": "HarborCity", "tile": "harbor_old_quarry", "path": "res://assets/environment/terrain/expansion_150mb/harbor_old_quarry.obj", "offset": Vector3(84.0, 0.0, 0.0)},
	{"district": "HarborCity", "tile": "harbor_outer_marsh", "path": "res://assets/environment/terrain/expansion_150mb/harbor_outer_marsh.obj", "offset": Vector3(28.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "harbor_rail_flats", "path": "res://assets/environment/terrain/expansion_150mb/harbor_rail_flats.obj", "offset": Vector3(56.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "urban_canal_banks", "path": "res://assets/environment/terrain/expansion_150mb/urban_canal_banks.obj", "offset": Vector3(84.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "highland_switchbacks", "path": "res://assets/environment/terrain/expansion_150mb/highland_switchbacks.obj", "offset": Vector3(56.0, 0.0, 0.0)},
	{"district": "PineHighlands", "tile": "northern_forest_bowl", "path": "res://assets/environment/terrain/expansion_150mb/northern_forest_bowl.obj", "offset": Vector3(84.0, 0.0, 0.0)},
	{"district": "PineHighlands", "tile": "pine_fog_valley", "path": "res://assets/environment/terrain/expansion_150mb/pine_fog_valley.obj", "offset": Vector3(28.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "pine_forest_bowl", "path": "res://assets/environment/terrain/expansion_150mb/pine_forest_bowl.obj", "offset": Vector3(56.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "pine_needle_uplands", "path": "res://assets/environment/terrain/expansion_150mb/pine_needle_uplands.obj", "offset": Vector3(84.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "amber_river_meanders", "path": "res://assets/environment/terrain/expansion_150mb/amber_river_meanders.obj", "offset": Vector3(56.0, 0.0, 0.0)},
	{"district": "AmberValley", "tile": "amber_valley_terraces", "path": "res://assets/environment/terrain/expansion_150mb/amber_valley_terraces.obj", "offset": Vector3(84.0, 0.0, 0.0)},
	{"district": "AmberValley", "tile": "amber_wheat_basin", "path": "res://assets/environment/terrain/expansion_150mb/amber_wheat_basin.obj", "offset": Vector3(28.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "farm_irrigation_fields", "path": "res://assets/environment/terrain/expansion_150mb/farm_irrigation_fields.obj", "offset": Vector3(56.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "farmstead_lowlands", "path": "res://assets/environment/terrain/expansion_150mb/farmstead_lowlands.obj", "offset": Vector3(84.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "basalt_coast_shelves", "path": "res://assets/environment/terrain/expansion_150mb/basalt_coast_shelves.obj", "offset": Vector3(56.0, 0.0, 0.0)},
	{"district": "SapphireCoast", "tile": "coastal_bluff_west", "path": "res://assets/environment/terrain/expansion_150mb/coastal_bluff_west.obj", "offset": Vector3(84.0, 0.0, 0.0)},
	{"district": "SapphireCoast", "tile": "sapphire_headland_east", "path": "res://assets/environment/terrain/expansion_150mb/sapphire_headland_east.obj", "offset": Vector3(28.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "sapphire_tidal_flats", "path": "res://assets/environment/terrain/expansion_150mb/sapphire_tidal_flats.obj", "offset": Vector3(56.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "sapphire_wind_cliffs", "path": "res://assets/environment/terrain/expansion_150mb/sapphire_wind_cliffs.obj", "offset": Vector3(84.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "harbor_dredge_basin", "path": "res://assets/environment/terrain/expansion_300mb/harbor_dredge_basin.obj", "offset": Vector3(112.0, 0.0, 0.0)},
	{"district": "HarborCity", "tile": "heron_marsh_backwater", "path": "res://assets/environment/terrain/expansion_300mb/heron_marsh_backwater.obj", "offset": Vector3(140.0, 0.0, 0.0)},
	{"district": "HarborCity", "tile": "saltmarsh_lagoon_east", "path": "res://assets/environment/terrain/expansion_300mb/saltmarsh_lagoon_east.obj", "offset": Vector3(168.0, 0.0, 0.0)},
	{"district": "HarborCity", "tile": "riverstone_delta_bars", "path": "res://assets/environment/terrain/expansion_300mb/riverstone_delta_bars.obj", "offset": Vector3(196.0, 0.0, 0.0)},
	{"district": "PineHighlands", "tile": "pine_stone_pass", "path": "res://assets/environment/terrain/expansion_300mb/pine_stone_pass.obj", "offset": Vector3(112.0, 0.0, 0.0)},
	{"district": "PineHighlands", "tile": "pine_stone_ridge", "path": "res://assets/environment/terrain/expansion_300mb/pine_stone_ridge.obj", "offset": Vector3(140.0, 0.0, 0.0)},
	{"district": "PineHighlands", "tile": "cedar_cloud_summit", "path": "res://assets/environment/terrain/expansion_300mb/cedar_cloud_summit.obj", "offset": Vector3(168.0, 0.0, 0.0)},
	{"district": "PineHighlands", "tile": "windward_pine_escarpment", "path": "res://assets/environment/terrain/expansion_300mb/windward_pine_escarpment.obj", "offset": Vector3(196.0, 0.0, 0.0)},
	{"district": "AmberValley", "tile": "amber_dry_wash", "path": "res://assets/environment/terrain/expansion_300mb/amber_dry_wash.obj", "offset": Vector3(112.0, 0.0, 0.0)},
	{"district": "AmberValley", "tile": "copper_badlands_ridge", "path": "res://assets/environment/terrain/expansion_300mb/copper_badlands_ridge.obj", "offset": Vector3(140.0, 0.0, 0.0)},
	{"district": "AmberValley", "tile": "mesa_terrace_south", "path": "res://assets/environment/terrain/expansion_300mb/mesa_terrace_south.obj", "offset": Vector3(168.0, 0.0, 0.0)},
	{"district": "AmberValley", "tile": "ochre_dry_wash", "path": "res://assets/environment/terrain/expansion_300mb/ochre_dry_wash.obj", "offset": Vector3(196.0, 0.0, 0.0)},
	{"district": "SapphireCoast", "tile": "sapphire_salt_lagoon", "path": "res://assets/environment/terrain/expansion_300mb/sapphire_salt_lagoon.obj", "offset": Vector3(112.0, 0.0, 0.0)},
	{"district": "SapphireCoast", "tile": "sapphire_tidal_bench", "path": "res://assets/environment/terrain/expansion_300mb/sapphire_tidal_bench.obj", "offset": Vector3(140.0, 0.0, 0.0)},
	{"district": "SapphireCoast", "tile": "sapphire_tidepools_north", "path": "res://assets/environment/terrain/expansion_300mb/sapphire_tidepools_north.obj", "offset": Vector3(168.0, 0.0, 0.0)},
	{"district": "SapphireCoast", "tile": "coral_shelf_headland", "path": "res://assets/environment/terrain/expansion_300mb/coral_shelf_headland.obj", "offset": Vector3(196.0, 0.0, 0.0)},
	{"district": "HarborCity", "tile": "marsh_channel_west", "path": "res://assets/environment/terrain/expansion_150mb/marsh_channel_west.obj", "offset": Vector3(112.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "willow_marsh_islands", "path": "res://assets/environment/terrain/expansion_150mb/willow_marsh_islands.obj", "offset": Vector3(140.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "river_delta_east", "path": "res://assets/environment/terrain/expansion_150mb/river_delta_east.obj", "offset": Vector3(168.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "wetland_reed_plain", "path": "res://assets/environment/terrain/expansion_150mb/wetland_reed_plain.obj", "offset": Vector3(196.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "lake_mirror_basin", "path": "res://assets/environment/terrain/expansion_150mb/lake_mirror_basin.obj", "offset": Vector3(224.0, 0.0, 28.0)},
	{"district": "HarborCity", "tile": "willow_village_outer_hills", "path": "res://assets/environment/terrain/expansion_150mb/willow_village_outer_hills.obj", "offset": Vector3(252.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "cedar_plateau_west", "path": "res://assets/environment/terrain/expansion_150mb/cedar_plateau_west.obj", "offset": Vector3(112.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "granite_crown_east", "path": "res://assets/environment/terrain/expansion_150mb/granite_crown_east.obj", "offset": Vector3(140.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "granite_foothill_east", "path": "res://assets/environment/terrain/expansion_150mb/granite_foothill_east.obj", "offset": Vector3(168.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "granite_ravine_west", "path": "res://assets/environment/terrain/expansion_150mb/granite_ravine_west.obj", "offset": Vector3(196.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "granite_ridge_summit", "path": "res://assets/environment/terrain/expansion_150mb/granite_ridge_summit.obj", "offset": Vector3(224.0, 0.0, 28.0)},
	{"district": "PineHighlands", "tile": "mountain_pass_upper", "path": "res://assets/environment/terrain/expansion_150mb/mountain_pass_upper.obj", "offset": Vector3(252.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "desert_mesa_fields", "path": "res://assets/environment/terrain/expansion_150mb/desert_mesa_fields.obj", "offset": Vector3(112.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "desert_wash_plateau", "path": "res://assets/environment/terrain/expansion_150mb/desert_wash_plateau.obj", "offset": Vector3(140.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "orchard_copse_hills", "path": "res://assets/environment/terrain/expansion_150mb/orchard_copse_hills.obj", "offset": Vector3(168.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "orchard_ridge_south", "path": "res://assets/environment/terrain/expansion_150mb/orchard_ridge_south.obj", "offset": Vector3(196.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "orchard_terraces_north", "path": "res://assets/environment/terrain/expansion_150mb/orchard_terraces_north.obj", "offset": Vector3(224.0, 0.0, 28.0)},
	{"district": "AmberValley", "tile": "red_canyon_rim_north", "path": "res://assets/environment/terrain/expansion_150mb/red_canyon_rim_north.obj", "offset": Vector3(252.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "basalt_coastal_spur", "path": "res://assets/environment/terrain/expansion_150mb/basalt_coastal_spur.obj", "offset": Vector3(112.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "sapphire_coast_rock_shelf", "path": "res://assets/environment/terrain/expansion_150mb/sapphire_coast_rock_shelf.obj", "offset": Vector3(140.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "sapphire_wind_headland", "path": "res://assets/environment/terrain/expansion_300mb/sapphire_wind_headland.obj", "offset": Vector3(168.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "seagrass_coastal_plain", "path": "res://assets/environment/terrain/expansion_300mb/seagrass_coastal_plain.obj", "offset": Vector3(196.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "whitecliff_staircase", "path": "res://assets/environment/terrain/expansion_300mb/whitecliff_staircase.obj", "offset": Vector3(224.0, 0.0, 28.0)},
	{"district": "SapphireCoast", "tile": "red_bridge_ravine_east", "path": "res://assets/environment/terrain/expansion_300mb/red_bridge_ravine_east.obj", "offset": Vector3(252.0, 0.0, 28.0)},
]

var _regions: Node3D
var _player: Node3D
var _active_tiles: Dictionary = {}
var _pending_path := ""
var _pending_tile_data: Dictionary = {}
var _attached_count := 0
var _collision_count := 0
var _streaming_enabled := true

func _ready() -> void:
	_regions = get_parent().get_node_or_null("OpenWorldRegions") as Node3D
	if _regions == null:
		push_warning("Terrain expansion: OpenWorldRegions node was not found.")
		set_process(false)
		return
	# The player is created later in main.gd. Wait until the first process
	# frame that can find it; never preload distant district geometry at boot.
	set_process(true)


func _process(_delta: float) -> void:
	if not _streaming_enabled or not is_instance_valid(_regions):
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if not is_instance_valid(_player):
			return

	_unload_distant_tiles()
	_finish_pending_load()
	if _pending_path.is_empty():
		_request_nearest_tile()


func _request_nearest_tile() -> void:
	if _active_tiles.size() >= MAX_ACTIVE_TILES:
		return

	var nearest_data: Dictionary = {}
	var nearest_distance := TILE_LOAD_RADIUS
	for tile_data in TERRAIN_TILES:
		var tile_name := str(tile_data["tile"])
		if _active_tiles.has(tile_name):
			continue
		if not _pending_path.is_empty() and str(_pending_tile_data.get("tile", "")) == tile_name:
			continue
		var distance := _distance_to_player(tile_data)
		if distance <= nearest_distance:
			nearest_distance = distance
			nearest_data = tile_data

	if nearest_data.is_empty():
		return

	var path := str(nearest_data["path"])
	if not ResourceLoader.exists(path):
		push_error("Terrain expansion: missing terrain resource " + path)
		return
	var request_error := ResourceLoader.load_threaded_request(
		path, "", true, ResourceLoader.CACHE_MODE_IGNORE
	)
	if request_error != OK:
		push_error("Terrain expansion: could not queue " + str(nearest_data["tile"]) + " (error %d)." % request_error)
		return
	_pending_path = path
	_pending_tile_data = nearest_data.duplicate(true)


func _finish_pending_load() -> void:
	if _pending_path.is_empty():
		return

	var status := ResourceLoader.load_threaded_get_status(_pending_path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		push_error("Terrain expansion: threaded load failed for " + _pending_path)
		_clear_pending_load()
		return
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		return

	var path := _pending_path
	var tile_data := _pending_tile_data.duplicate(true)
	_clear_pending_load()
	var source := ResourceLoader.load_threaded_get(path)
	if source == null:
		push_error("Terrain expansion: loaded resource is null: " + path)
		return
	if is_instance_valid(_player) and _distance_to_player(tile_data) <= TILE_UNLOAD_RADIUS:
		var district := _regions.get_node_or_null(str(tile_data["district"])) as Node3D
		if district != null:
			_attach_tile(district, str(tile_data["tile"]), source, tile_data["offset"])


func _clear_pending_load() -> void:
	_pending_path = ""
	_pending_tile_data.clear()


func _unload_distant_tiles() -> void:
	var remove_names: Array[String] = []
	for tile_name in _active_tiles.keys():
		var record: Dictionary = _active_tiles[tile_name]
		var world_position: Vector3 = record["world_position"]
		if _player.global_position.distance_to(world_position) <= TILE_UNLOAD_RADIUS:
			continue
		var visual := record.get("visual") as Node
		var collision := record.get("collision") as Node
		if is_instance_valid(visual):
			visual.queue_free()
		if is_instance_valid(collision):
			collision.queue_free()
			_collision_count = maxi(0, _collision_count - 1)
		_attached_count = maxi(0, _attached_count - 1)
		remove_names.append(str(tile_name))
	for tile_name in remove_names:
		_active_tiles.erase(tile_name)


func _distance_to_player(tile_data: Dictionary) -> float:
	if not is_instance_valid(_player):
		return INF
	var district := _regions.get_node_or_null(str(tile_data["district"])) as Node3D
	if district == null:
		return INF
	var local_position: Vector3 = tile_data["offset"]
	return _player.global_position.distance_to(district.to_global(local_position))


func _attach_tile(district: Node3D, tile_name: String, source: Resource, offset: Vector3) -> void:
	if _active_tiles.has(tile_name):
		return
	var terrain_mesh := _extract_mesh(source)
	if terrain_mesh == null:
		push_error("Terrain expansion: could not load mesh " + tile_name)
		return

	var tile := MeshInstance3D.new()
	tile.name = "ExpansionTerrain_" + tile_name
	tile.mesh = terrain_mesh
	tile.position = offset + Vector3(0.0, 0.08, 0.0)
	tile.scale = Vector3(0.18, 0.10, 0.18)
	tile.visibility_range_end = 420.0
	tile.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	tile.add_to_group("world_terrain_chunks")
	district.add_child(tile)

	var collision_body: StaticBody3D = null
	var collision_shape := terrain_mesh.create_trimesh_shape()
	if collision_shape == null:
		push_warning("Terrain expansion: collision generation failed for " + tile_name)
	else:
		collision_body = StaticBody3D.new()
		collision_body.name = "ExpansionTerrainCollision_" + tile_name
		collision_body.position = tile.position
		collision_body.scale = tile.scale
		collision_body.collision_layer = 1
		collision_body.collision_mask = 1
		var collision := CollisionShape3D.new()
		collision.name = "TerrainCollisionShape"
		collision.shape = collision_shape
		collision_body.add_child(collision)
		district.add_child(collision_body)
		_collision_count += 1

	_active_tiles[tile_name] = {
		"visual": tile,
		"collision": collision_body,
		"world_position": district.to_global(offset),
	}
	_attached_count += 1
	print("GTA_GHIBLI_TERRAIN_TILE_ATTACHED tile=", tile_name, " count=", _attached_count)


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


# Deterministic full-content path used only by the terrain integration test.
# Runtime gameplay uses distance-based threaded loading and unloading instead.
func load_all_tiles_for_test() -> void:
	_streaming_enabled = false
	if not is_instance_valid(_regions):
		return
	for tile_data in TERRAIN_TILES:
		var tile_name := str(tile_data["tile"])
		if _active_tiles.has(tile_name):
			continue
		var path := str(tile_data["path"])
		var source := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if source == null:
			push_error("Terrain expansion test: missing mesh " + tile_name)
			continue
		var district := _regions.get_node_or_null(str(tile_data["district"])) as Node3D
		if district != null:
			_attach_tile(district, tile_name, source, tile_data["offset"])


func get_declared_tile_count() -> int:
	return TERRAIN_TILES.size()


func get_streaming_limit() -> int:
	return MAX_ACTIVE_TILES


func is_streaming_idle() -> bool:
	return _pending_path.is_empty()


func get_attached_count() -> int:
	return _attached_count


func get_collision_count() -> int:
	return _collision_count
