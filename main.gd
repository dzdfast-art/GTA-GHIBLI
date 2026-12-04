extends Node3D

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const VILLAGE_SCENE: PackedScene = preload("res://scenes/world/willow_village.tscn")
const STARTER_CAR_SCENE: PackedScene = preload("res://scenes/vehicles/starter_car.tscn")
const STARTER_BICYCLE_SCENE: PackedScene = preload("res://scenes/vehicles/starter_bicycle.tscn")
const RED_BRIDGE_SCENE: PackedScene = preload("res://scenes/world/red_bridge_landmark.tscn")
const MOBILE_CONTROLS_SCRIPT = preload("res://scripts/ui/mobile_controls.gd")
const PAUSE_SETTINGS_MENU_SCRIPT = preload("res://scripts/ui/pause_settings_menu.gd")
const MISSION_MANAGER_SCRIPT = preload("res://scripts/missions/mission_manager.gd")
const MISSION_002_RUNTIME_SCRIPT = preload("res://scripts/missions/mission_002_runtime.gd")
const MISSION_003_RUNTIME_SCRIPT = preload("res://scripts/missions/mission_003_runtime.gd")
const MISSION_004_RUNTIME_SCRIPT = preload("res://scripts/missions/mission_004_runtime.gd")
const SIDE_ACTIVITY_DIRECTOR_SCRIPT = preload("res://scripts/world/side_activity_director.gd")
const CINEMATIC_DIRECTOR_SCRIPT = preload("res://scripts/missions/cinematic_director.gd")
const AMBIENCE_SCRIPT = preload("res://scripts/audio/nature_ambience.gd")
const WORLD_CLOCK_SCRIPT = preload("res://scripts/world/world_clock.gd")
const OPEN_WORLD_REGIONS_SCRIPT = preload("res://scripts/world/open_world_regions.gd")
const TERRAIN_EXPANSION_SCRIPT = preload("res://scripts/world/terrain_expansion_runtime.gd")
const PLAYER_NEEDS_SCRIPT = preload("res://scripts/systems/player_needs.gd")
const CONSUMABLE_INVENTORY_SCRIPT = preload("res://scripts/systems/consumable_inventory.gd")
const PLAYER_WALLET_SCRIPT = preload("res://scripts/systems/player_wallet.gd")
const WILDLIFE_DIRECTOR_SCRIPT = preload("res://scripts/world/wildlife_director.gd")
const STORY_CHARACTER_DIRECTOR_SCRIPT = preload("res://scripts/characters/story_character_director.gd")
const WORLD_WEATHER_SCRIPT = preload("res://scripts/world/world_weather.gd")
const GRAPHICS_UPGRADE_SCRIPT = preload("res://scripts/graphics/ghibli_environment_upgrade.gd")
const PLAYER_STATUS_SCRIPT = preload("res://scripts/systems/player_status.gd")
const REFERENCE_HUD_SCRIPT = preload("res://scripts/ui/reference_hud_overlay.gd")
const ANDROID_GAME_LOOP_RUNNER_SCRIPT = preload("res://scripts/qa/android_game_loop_runner.gd")

func _ready() -> void:
	_create_world()
	_create_world_clock()
	_create_village()
	_create_open_world_regions()
	_create_red_bridge()
	_create_graphics_upgrade()
	_create_wildlife()
	_create_player()
	_create_story_characters()
	_create_player_needs()
	_create_starter_car()
	_create_starter_bicycle()
	_create_mobile_controls()
	_create_reference_hud()
	_create_pause_settings_menu()
	_create_mission_manager()
	_create_mission_002_runtime()
	_create_mission_003_runtime()
	_create_mission_004_runtime()
	_create_story_cinematic()
	_create_nature_ambience()
	_create_world_weather()
	_create_side_activity_director()
	_start_android_game_loop_if_requested()
	call_deferred("_mark_main_ready")


func _mark_main_ready() -> void:
	# Do not report readiness at the Godot splash screen or before the main
	# scene has completed at least one rendered frame on a graphical device.
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	print("GTA_GHIBLI_MAIN_READY")


func _create_world() -> void:
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_color = Color(0.78, 0.84, 0.92)
	environment.ambient_light_energy = 0.82
	environment.ambient_light_sky_contribution = 0.72
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.04
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 1.12
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.70, 0.79, 0.82)
	environment.fog_density = 0.0025
	environment.fog_sun_scatter = 0.12
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.20, 0.34, 0.52)
	sky_material.sky_horizon_color = Color(0.70, 0.78, 0.86)
	sky_material.ground_bottom_color = Color(0.18, 0.22, 0.20)
	sky_material.ground_horizon_color = Color(0.58, 0.63, 0.60)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.glow_enabled = true
	environment.glow_intensity = 0.28
	environment.glow_strength = 0.35
	world_environment.environment = environment
	world_environment.add_to_group("quality_managed_world_environment")
	add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.2
	sun.add_to_group("quality_managed_sun")
	add_child(sun)
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	ground.collision_layer = 1
	ground.collision_mask = 1
	add_child(ground)
	var ground_mesh := MeshInstance3D.new()
	ground_mesh.name = "GroundVisual"
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(260.0, 1.0, 200.0)
	ground_mesh.mesh = box_mesh
	ground_mesh.position.y = -0.5
	var grass_material := StandardMaterial3D.new()
	grass_material.albedo_color = Color(0.32, 0.50, 0.32)
	grass_material.roughness = 1.0
	ground_mesh.material_override = grass_material
	ground.add_child(ground_mesh)
	var ground_collision := CollisionShape3D.new()
	ground_collision.name = "GroundCollision"
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(260.0, 1.0, 200.0)
	ground_collision.shape = ground_shape
	ground_collision.position.y = -0.5
	ground.add_child(ground_collision)

func _create_village() -> void:
	var village: Node3D = VILLAGE_SCENE.instantiate() as Node3D
	village.name = "WillowVillage"
	add_child(village)

func _create_player() -> void:
	var player: CharacterBody3D = PLAYER_SCENE.instantiate() as CharacterBody3D
	player.name = "Player"
	player.add_to_group("player")
	if OS.has_feature("qa_terrain_memory"):
		player.position = Vector3(-82.0, 0.95, -54.0)
		print("GTA_GHIBLI_QA_TERRAIN_MEMORY_SPAWN")
	else:
		player.position = Vector3(0.0, 0.95, -18.0)
	player.rotation.y = PI
	add_child(player)

func _create_starter_car() -> void:
	var car: CharacterBody3D = STARTER_CAR_SCENE.instantiate() as CharacterBody3D
	car.name = "StarterCar"
	car.position = Vector3(5.0, 0.0, -14.6)
	add_child(car)

func _create_starter_bicycle() -> void:
	var bicycle: CharacterBody3D = STARTER_BICYCLE_SCENE.instantiate() as CharacterBody3D
	bicycle.name = "StarterBicycle"
	bicycle.position = Vector3(-2.6, 0.0, -18.0)
	bicycle.rotation.y = PI
	add_child(bicycle)

func _create_mobile_controls() -> void:
	var mobile_controls: CanvasLayer = MOBILE_CONTROLS_SCRIPT.new() as CanvasLayer
	mobile_controls.name = "MobileControls"
	add_child(mobile_controls)

func _create_mission_manager() -> void:
	var player := get_node_or_null("Player") as Node3D
	var mira := get_node_or_null("WillowVillage/MiraCaretaker")
	var mission_manager: CanvasLayer = MISSION_MANAGER_SCRIPT.new() as CanvasLayer
	mission_manager.name = "MissionManager"
	add_child(mission_manager)
	mission_manager.setup(player, mira)

func _create_nature_ambience() -> void:
	var ambience: Node = AMBIENCE_SCRIPT.new()
	ambience.name = "NatureAmbience"
	ambience.set("biome", "village")
	add_child(ambience)

func _create_mission_002_runtime() -> void:
	var player := get_node_or_null("Player") as CharacterBody3D
	var vehicle := get_node_or_null("StarterCar") as CharacterBody3D
	var mission_runtime: CanvasLayer = MISSION_002_RUNTIME_SCRIPT.new() as CanvasLayer
	mission_runtime.name = "Mission002Runtime"
	add_child(mission_runtime)
	mission_runtime.setup(player, vehicle)

func _create_story_cinematic() -> void:
	var cinematic: CanvasLayer = CINEMATIC_DIRECTOR_SCRIPT.new() as CanvasLayer
	cinematic.name = "StoryCinematic"
	add_child(cinematic)

func _create_mission_003_runtime() -> void:
	var player := get_node_or_null("Player") as CharacterBody3D
	var mission_runtime: CanvasLayer = MISSION_003_RUNTIME_SCRIPT.new() as CanvasLayer
	mission_runtime.name = "Mission003Runtime"
	add_child(mission_runtime)
	mission_runtime.setup(player)

func _create_mission_004_runtime() -> void:
	var player := get_node_or_null("Player") as CharacterBody3D
	var mission_runtime: CanvasLayer = MISSION_004_RUNTIME_SCRIPT.new() as CanvasLayer
	mission_runtime.name = "Mission004Runtime"
	add_child(mission_runtime)
	mission_runtime.setup(player)

func _create_side_activity_director() -> void:
	var player := get_node_or_null("Player") as CharacterBody3D
	var director: CanvasLayer = SIDE_ACTIVITY_DIRECTOR_SCRIPT.new() as CanvasLayer
	director.name = "SideActivityDirector"
	add_child(director)
	director.setup(player)


func _create_player_needs() -> void:
	var player := get_node_or_null("Player") as CharacterBody3D
	if player == null:
		return
	var wallet: Node = PLAYER_WALLET_SCRIPT.new()
	wallet.name = "PlayerWallet"
	wallet.set("initial_balance", 24873)
	player.add_child(wallet)
	var needs: Node = PLAYER_NEEDS_SCRIPT.new()
	needs.name = "PlayerNeeds"
	player.add_child(needs)
	var inventory: Node = CONSUMABLE_INVENTORY_SCRIPT.new()
	inventory.name = "ConsumableInventory"
	player.add_child(inventory)
	var status: Node = PLAYER_STATUS_SCRIPT.new()
	status.name = "PlayerStatus"
	player.add_child(status)


func _create_world_clock() -> void:
	var clock: Node = WORLD_CLOCK_SCRIPT.new()
	clock.name = "WorldClock"
	add_child(clock)


func _create_open_world_regions() -> void:
	var regions: Node3D = OPEN_WORLD_REGIONS_SCRIPT.new() as Node3D
	regions.name = "OpenWorldRegions"
	add_child(regions)
	var terrain_expansion: Node = TERRAIN_EXPANSION_SCRIPT.new()
	terrain_expansion.name = "TerrainExpansionRuntime"
	add_child(terrain_expansion)

func _create_red_bridge() -> void:
	var amber_valley := get_node_or_null("OpenWorldRegions/AmberValley") as Node3D
	if amber_valley == null:
		push_warning("Amber Valley is not ready; red bridge landmark was not spawned.")
		return
	var bridge := RED_BRIDGE_SCENE.instantiate() as StaticBody3D
	if bridge == null:
		push_warning("Red bridge scene could not be instantiated.")
		return
	bridge.name = "RedBridgeLandmark"
	bridge.position = Vector3.ZERO
	bridge.rotation.y = deg_to_rad(-58.0)
	bridge.add_to_group("world_landmarks")
	amber_valley.add_child(bridge)


func _create_story_characters() -> void:
	var director: Node3D = STORY_CHARACTER_DIRECTOR_SCRIPT.new() as Node3D
	director.name = "StoryCharacterDirector"
	add_child(director)

func _create_wildlife() -> void:
	var wildlife: Node3D = WILDLIFE_DIRECTOR_SCRIPT.new() as Node3D
	wildlife.name = "WildlifeDirector"
	add_child(wildlife)


func _create_world_weather() -> void:
	var weather: Node3D = WORLD_WEATHER_SCRIPT.new() as Node3D
	weather.name = "WorldWeather"
	add_child(weather)


func _create_pause_settings_menu() -> void:
	var pause_menu: CanvasLayer = PAUSE_SETTINGS_MENU_SCRIPT.new() as CanvasLayer
	pause_menu.name = "PauseSettingsMenu"
	add_child(pause_menu)


func _create_graphics_upgrade() -> void:
	var upgrade: Node3D = GRAPHICS_UPGRADE_SCRIPT.new() as Node3D
	upgrade.name = "GhibliVisualPass"
	add_child(upgrade)


func _create_reference_hud() -> void:
	var reference_hud: CanvasLayer = REFERENCE_HUD_SCRIPT.new() as CanvasLayer
	reference_hud.name = "ReferenceHUD"
	add_child(reference_hud)


func _start_android_game_loop_if_requested() -> void:
	# QA-only entry point; normal builds preserve the existing game startup.
	if not OS.has_feature("qa_gameloop"):
		return
	if not Engine.has_singleton("GtaGhibliGameLoop"):
		push_error("GTA_GHIBLI_GAME_LOOP_PLUGIN_MISSING")
		return
	var game_loop_plugin: Object = Engine.get_singleton("GtaGhibliGameLoop")
	if not bool(game_loop_plugin.call("isGameLoopRequested")):
		return
	var runner: Node = ANDROID_GAME_LOOP_RUNNER_SCRIPT.new()
	runner.name = "AndroidGameLoopRunner"
	add_child(runner)
