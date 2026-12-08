extends SceneTree

const MENU_SCRIPT = preload("res://scripts/ui/pause_settings_menu.gd")

var _fixture: Node

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	_fixture = Node.new()
	_fixture.name = "PauseSettingsTestFixture"
	root.add_child(_fixture)

	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.add_to_group("quality_managed_world_environment")
	_fixture.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.add_to_group("quality_managed_sun")
	_fixture.add_child(sun)

	var menu: CanvasLayer = MENU_SCRIPT.new() as CanvasLayer
	_fixture.add_child(menu)
	await process_frame
	if menu.get_node_or_null("PauseAndSettingsOverlay") == null:
		await _fail("Pause overlay was not created.")
		return
	if menu.get_node_or_null("PauseTouchButton") == null:
		await _fail("Android pause touch button was not created.")
		return
	if menu.get_node_or_null("PauseAndSettingsOverlay/PauseMenu") == null:
		await _fail("Pause menu page was not created.")
		return
	if menu.get_node_or_null("PauseAndSettingsOverlay/SettingsMenu") == null:
		await _fail("Settings page was not created.")
		return

	menu.call("_on_quality_selected", 0)
	if world.environment.glow_enabled or sun.shadow_enabled or sun.directional_shadow_max_distance != 32.0:
		await _fail("Low graphics preset did not disable glow/shadows and shorten shadow distance.")
		return
	menu.call("_on_quality_selected", 2)
	if not world.environment.glow_enabled or not sun.shadow_enabled or sun.directional_shadow_max_distance != 55.0:
		await _fail("High graphics preset did not enable glow/shadows and restore shadow distance.")
		return

	var movement_event := InputEventAction.new()
	movement_event.action = &"ui_up"
	movement_event.pressed = true
	menu.call("_unhandled_input", movement_event)
	if bool(menu.call("_can_capture_menu_navigation")):
		await _fail("Hidden pause menu incorrectly captures player movement navigation.")
		return

	menu.call("toggle_pause")
	if not bool(menu.call("_can_capture_menu_navigation")):
		await _fail("Visible main pause menu does not accept navigation.")
		return
	var previous_selection := int(menu.get("_selected_menu_index"))
	menu.call("_unhandled_input", movement_event)
	if int(menu.get("_selected_menu_index")) != posmod(previous_selection - 1, 7):
		await _fail("Visible pause menu did not move its selection for ui_up.")
		return
	if not get_root().get_tree().paused:
		await _fail("Opening pause did not pause the game.")
		return
	menu.call("_show_map")
	var map_page := menu.get_node_or_null("PauseAndSettingsOverlay/MapMenu") as Control
	if map_page == null or not map_page.visible:
		await _fail("Selecting MAP did not open the world map page.")
		return
	var map_canvas := map_page.get_node_or_null("MapFrame/MapCanvas")
	if map_canvas == null or not map_canvas.has_method("get_region_markers"):
		await _fail("The MAP page does not contain the interactive world map canvas.")
		return
	var map_markers: Array = map_canvas.call("get_region_markers")
	if map_markers.size() != 5:
		await _fail("The world map must include Willow Village and all four open-world districts.")
		return
	menu.call("_show_main_menu")
	if not (menu.get_node("PauseAndSettingsOverlay/PauseMenu") as Control).visible:
		await _fail("Returning from the map did not restore the pause menu.")
		return
	menu.call("_show_settings")
	if not (menu.get_node("PauseAndSettingsOverlay/SettingsMenu") as Control).visible:
		await _fail("Settings page did not open.")
		return
	menu.call("_save_settings")
	menu.call("_close_menu")
	if get_root().get_tree().paused:
		await _fail("Closing pause did not resume the game.")
		return
	await _cleanup_fixture()
	print("PASS: pause menu, settings page, pause/resume, save, and fixture teardown.")
	quit(0)

func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	await _cleanup_fixture()
	quit(1)


func _cleanup_fixture() -> void:
	get_root().get_tree().paused = false
	if is_instance_valid(_fixture):
		_fixture.free()
		_fixture = null
	await process_frame
	await process_frame
