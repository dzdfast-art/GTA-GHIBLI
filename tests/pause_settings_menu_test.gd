extends SceneTree

const MENU_SCRIPT = preload("res://scripts/ui/pause_settings_menu.gd")
const REMOTE_VOICE_PREFERENCES = preload("res://scripts/systems/remote_voice_preferences.gd")

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.add_to_group("quality_managed_world_environment")
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.add_to_group("quality_managed_sun")
	root.add_child(sun)

	var menu: CanvasLayer = MENU_SCRIPT.new() as CanvasLayer
	root.add_child(menu)
	await process_frame
	if menu.get_node_or_null("PauseAndSettingsOverlay") == null:
		_fail("Pause overlay was not created.")
		return
	if menu.get_node_or_null("PauseTouchButton") == null:
		_fail("Android pause touch button was not created.")
		return
	if menu.get_node_or_null("PauseAndSettingsOverlay/PauseMenu") == null:
		_fail("Pause menu page was not created.")
		return
	if menu.get_node_or_null("PauseAndSettingsOverlay/SettingsMenu") == null:
		_fail("Settings page was not created.")
		return

	menu.call("_on_quality_selected", 0)
	if world.environment.glow_enabled or sun.shadow_enabled or sun.directional_shadow_max_distance != 32.0:
		_fail("Low graphics preset did not disable glow/shadows and shorten shadow distance.")
		return
	menu.call("_on_quality_selected", 2)
	if not world.environment.glow_enabled or not sun.shadow_enabled or sun.directional_shadow_max_distance != 55.0:
		_fail("High graphics preset did not enable glow/shadows and restore shadow distance.")
		return

	var movement_event := InputEventAction.new()
	movement_event.action = &"ui_up"
	movement_event.pressed = true
	menu.call("_unhandled_input", movement_event)
	if bool(menu.call("_can_capture_menu_navigation")):
		_fail("Hidden pause menu incorrectly captures player movement navigation.")
		return

	menu.call("toggle_pause")
	if not bool(menu.call("_can_capture_menu_navigation")):
		_fail("Visible main pause menu does not accept navigation.")
		return
	var previous_selection := int(menu.get("_selected_menu_index"))
	menu.call("_unhandled_input", movement_event)
	if int(menu.get("_selected_menu_index")) != posmod(previous_selection - 1, 7):
		_fail("Visible pause menu did not move its selection for ui_up.")
		return
	if not get_root().get_tree().paused:
		_fail("Opening pause did not pause the game.")
		return
	menu.call("_show_map")
	var map_page := menu.get_node_or_null("PauseAndSettingsOverlay/MapMenu") as Control
	if map_page == null or not map_page.visible:
		_fail("Selecting MAP did not open the world map page.")
		return
	var map_canvas := map_page.get_node_or_null("MapFrame/MapCanvas")
	if map_canvas == null or not map_canvas.has_method("get_region_markers"):
		_fail("The MAP page does not contain the interactive world map canvas.")
		return
	var map_markers: Array = map_canvas.call("get_region_markers")
	if map_markers.size() != 5:
		_fail("The world map must include Willow Village and all four open-world districts.")
		return
	menu.call("_show_main_menu")
	if not (menu.get_node("PauseAndSettingsOverlay/PauseMenu") as Control).visible:
		_fail("Returning from the map did not restore the pause menu.")
		return
	menu.call("_show_settings")
	if not (menu.get_node("PauseAndSettingsOverlay/SettingsMenu") as Control).visible:
		_fail("Settings page did not open.")
		return

	var remote_voice_option := menu.find_child("AllowRemoteVoiceDownloads", true, false) as CheckButton
	var privacy_notice := menu.find_child("ExternalVoicePrivacyNotice", true, false) as Label
	if remote_voice_option == null or privacy_notice == null:
		_fail("External voice opt-in control or player privacy disclosure is missing.")
		return
	if remote_voice_option.button_pressed or bool(REMOTE_VOICE_PREFERENCES.is_enabled()):
		_fail("External voice downloads must be disabled by default.")
		return
	if not privacy_notice.text.contains("resource2.heygen.ai") or not privacy_notice.text.contains("IP address"):
		_fail("The player privacy disclosure does not identify the voice provider and network metadata.")
		return

	menu.call("_on_remote_voice_toggled", true)
	menu.call("_save_settings")
	if not bool(REMOTE_VOICE_PREFERENCES.is_enabled()):
		_fail("Explicit opt-in did not persist the external voice preference.")
		return
	menu.call("_on_remote_voice_toggled", false)
	menu.call("_save_settings")
	if bool(REMOTE_VOICE_PREFERENCES.is_enabled()):
		_fail("Opt-out did not disable external voice requests.")
		return

	menu.call("_close_menu")
	if get_root().get_tree().paused:
		_fail("Closing pause did not resume the game.")
		return
	print("PASS: pause menu, settings page, pause/resume and save.")
	quit(0)

func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
