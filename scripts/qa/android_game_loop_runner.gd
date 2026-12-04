extends Node

## Firebase Test Lab Game Loop runner.
## 1: four-way joystick and camera assertions.
## 2: 90-second gameplay + memory soak.
## 3: 90-second terrain-streaming + memory soak.
## Android metrics unavailable to the OS are kept as JSON null.

const SAMPLE_SECONDS := 5.0
const MOVES := [
	{"name":"forward","drag":Vector2(0,-55),"input":Vector2(0,-1)},
	{"name":"backward","drag":Vector2(0,55),"input":Vector2(0,1)},
	{"name":"left","drag":Vector2(-55,0),"input":Vector2(-1,0)},
	{"name":"right","drag":Vector2(55,0),"input":Vector2(1,0)},
]
const LOOKS := [
	{"name":"left","drag":Vector2(-40,0),"axis":"yaw"},
	{"name":"right","drag":Vector2(40,0),"axis":"yaw"},
	{"name":"up","drag":Vector2(0,-40),"axis":"pitch"},
	{"name":"down","drag":Vector2(0,40),"axis":"pitch"},
]

var _plugin: Object
var _scenario := 0
var _start_usec := 0
var _running := false
var _finished := false
var _failures: Array[String] = []
var _movement_results: Array[Dictionary] = []
var _camera_results: Array[Dictionary] = []
var _memory_samples: Array[Dictionary] = []
var _frame_stats: Array[Dictionary] = []
var _window_frames := 0
var _window_elapsed := 0.0
var _window_delta_sum := 0.0
var _window_delta_max := 0.0
var _sample_elapsed := 0.0
var _terrain_peak := 0


func _ready() -> void:
	set_process(true)
	call_deferred("_start")


func _process(delta: float) -> void:
	if not _running or _finished:
		return
	_window_frames += 1
	_window_elapsed += delta
	_window_delta_sum += delta
	_window_delta_max = maxf(_window_delta_max, delta)
	_sample_elapsed += delta
	if _sample_elapsed >= SAMPLE_SECONDS:
		_capture_sample()
		_capture_frame_window()
		_sample_elapsed = 0.0


func _start() -> void:
	if not Engine.has_singleton("GtaGhibliGameLoop"):
		_failures.append("Native Game Loop plugin singleton is missing.")
		_finish_report()
		return
	_plugin = Engine.get_singleton("GtaGhibliGameLoop")
	if not bool(_plugin.call("isGameLoopRequested")):
		queue_free()
		return
	_scenario = int(_plugin.call("getScenario"))
	if _scenario < 1 or _scenario > 3:
		_failures.append("Unsupported Test Lab scenario: %d" % _scenario)
		_finish_report()
		return

	_start_usec = Time.get_ticks_usec()
	_running = true
	print("GTA_GHIBLI_GAME_LOOP_STARTED scenario=", _scenario)
	await get_tree().process_frame
	await get_tree().process_frame
	_finish_intro()

	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var controls := get_tree().get_first_node_in_group("mobile_controls") as CanvasLayer
	var joystick: Control = null
	var camera: Node3D = null
	if controls != null:
		joystick = controls.get_node_or_null("HUD/MovementJoystick") as Control
	if player != null:
		camera = player.get_node_or_null("CameraPivot") as Node3D
	if player == null:
		_failures.append("Player node was not available.")
	if joystick == null:
		_failures.append("Virtual movement joystick was not available.")
	if camera == null:
		_failures.append("Third-person camera pivot was not available.")

	var checks := {"movement": [], "camera": []}
	if _scenario == 1 and player != null and joystick != null and camera != null:
		checks = await _run_controls(player, joystick, camera)

	var soak_seconds := 15
	if _scenario == 2 or _scenario == 3:
		soak_seconds = 90

	var terrain := get_tree().root.find_child("TerrainExpansionRuntime", true, false)
	if _scenario == 3:
		if terrain == null:
			_failures.append("TerrainExpansionRuntime was not found.")
		else:
			await _wait_for_terrain(terrain)

	if soak_seconds > 0 and player != null:
		await _run_soak(player, camera, terrain, soak_seconds)

	_capture_sample()
	_capture_frame_window()
	if _scenario == 3 and terrain != null and terrain.has_method("get_attached_count"):
		var active := int(terrain.call("get_attached_count"))
		if active == 0:
			_failures.append("No terrain tiles were attached during scenario 3.")
		if active > int(terrain.call("get_streaming_limit")):
			_failures.append("Active terrain tiles exceeded the streaming limit.")

	var report := _make_report(checks, soak_seconds)
	var written := bool(_plugin.call("writeOutputJson", JSON.stringify(report, "\t")))
	if not written:
		_failures.append("Test Lab output URI write failed; attempting app-local fallback.")
		var fallback := FileAccess.open("user://gta_ghibli_game_loop_result.json", FileAccess.WRITE)
		if fallback != null:
			fallback.store_string(JSON.stringify(_make_report(checks, soak_seconds), "\t"))
			fallback.close()
			print("GTA_GHIBLI_GAME_LOOP_FALLBACK=user://gta_ghibli_game_loop_result.json")

	_finished = true
	_running = false
	print("GTA_GHIBLI_GAME_LOOP_RESULT status=", report.get("status", "UNKNOWN"),
		" scenario=", _scenario,
		" movements=", _movement_results.size(),
		" camera_checks=", _camera_results.size(),
		" memory_samples=", _memory_samples.size(),
		" failures=", _failures.size())
	_plugin.call("finishGameLoop")


func _finish_intro() -> void:
	var intro := get_tree().root.find_child("StoryCinematic", true, false)
	if intro != null and intro.has_method("_finish"):
		intro.call("_finish")


func _run_controls(player: CharacterBody3D, joystick: Control, camera: Node3D) -> Dictionary:
	for i in range(MOVES.size()):
		var item: Dictionary = MOVES[i]
		var result: Dictionary = await _test_move(player, joystick, item, 400 + i)
		_movement_results.append(result)
		if not bool(result.get("passed", false)):
			_failures.append("Joystick %s failed: %s" % [item["name"], result.get("reason","movement assertion failed")])
		for frame in range(6):
			await get_tree().physics_frame

	var view_size := get_viewport().get_visible_rect().size
	for i in range(LOOKS.size()):
		var item: Dictionary = LOOKS[i]
		var result: Dictionary = await _test_look(camera, view_size, item, 500 + i)
		_camera_results.append(result)
		if not bool(result.get("passed", false)):
			_failures.append("Camera %s did not rotate on the expected axis." % item["name"])
	return {"movement": _movement_results.duplicate(true), "camera": _camera_results.duplicate(true)}


func _test_move(player: CharacterBody3D, joystick: Control, item: Dictionary, finger: int) -> Dictionary:
	var game_camera := player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if game_camera == null:
		return {"name":item["name"],"passed":false,"reason":"Camera3D missing"}
	var center: Vector2 = joystick.get_global_transform_with_canvas() * (joystick.size * 0.5)
	var press := InputEventScreenTouch.new()
	press.index = finger
	press.pressed = true
	press.position = center
	joystick.call("_input", press)
	var drag := InputEventScreenDrag.new()
	drag.index = finger
	drag.position = center + item["drag"]
	drag.relative = item["drag"]
	joystick.call("_input", drag)

	var basis: Basis = game_camera.global_basis
	var input_vector: Vector2 = item["input"]
	var expected := basis.x * input_vector.x + (-basis.z) * -input_vector.y
	expected.y = 0.0
	expected = expected.normalized()
	var before: Vector3 = player.global_position
	for frame in range(20):
		await get_tree().physics_frame
	var after: Vector3 = player.global_position
	var release := InputEventScreenTouch.new()
	release.index = finger
	release.pressed = false
	release.position = drag.position
	joystick.call("_input", release)

	var moved := after - before
	moved.y = 0.0
	var distance := moved.length()
	var alignment := 0.0
	if distance > 0.001 and expected.length() > 0.001:
		alignment = moved.normalized().dot(expected)
	var passed := distance >= 0.08 and alignment >= 0.20
	return {
		"name":str(item["name"]),
		"passed":passed,
		"distance_m":distance,
		"direction_alignment":alignment,
		"reason":"" if passed else "distance/alignment below threshold",
	}


func _test_look(camera: Node3D, view_size: Vector2, item: Dictionary, finger: int) -> Dictionary:
	var origin := Vector2(view_size.x * 0.82, view_size.y * 0.50)
	var before: Vector3 = camera.global_rotation
	var press := InputEventScreenTouch.new()
	press.index = finger
	press.pressed = true
	press.position = origin
	camera.call("_unhandled_input", press)
	var drag := InputEventScreenDrag.new()
	drag.index = finger
	drag.position = origin + item["drag"]
	drag.relative = item["drag"]
	camera.call("_unhandled_input", drag)
	await get_tree().process_frame
	var after: Vector3 = camera.global_rotation
	var release := InputEventScreenTouch.new()
	release.index = finger
	release.pressed = false
	release.position = drag.position
	camera.call("_unhandled_input", release)

	var change := absf(wrapf(after.y - before.y, -PI, PI)) if item["axis"] == "yaw" else absf(after.x - before.x)
	return {
		"name":str(item["name"]),
		"axis":str(item["axis"]),
		"passed":change >= 0.01,
		"rotation_change_rad":change,
	}


func _wait_for_terrain(terrain: Node) -> void:
	if not terrain.has_method("get_attached_count"):
		_failures.append("Terrain streamer has no get_attached_count diagnostic.")
		return
	for attempt in range(24):
		_terrain_peak = maxi(_terrain_peak, int(terrain.call("get_attached_count")))
		if _terrain_peak > 0:
			return
		await get_tree().create_timer(0.5).timeout
	_failures.append("No terrain tile streamed during the initial 12-second window.")


func _run_soak(player: CharacterBody3D, camera: Node3D, terrain: Node, seconds: int) -> void:
	var actions: Array[StringName] = [&"ui_up", &"ui_right", &"ui_down", &"ui_left"]
	var elapsed := 0
	var index := 0
	while elapsed < seconds:
		Input.action_press(actions[index % actions.size()])
		await get_tree().create_timer(2.0).timeout
		Input.action_release(actions[index % actions.size()])
		if camera != null and is_instance_valid(camera) and camera.has_method("_apply_look"):
			camera.call("_apply_look", Vector2(10.0, -3.0 if index % 2 == 0 else 3.0))
		if terrain != null and is_instance_valid(terrain) and terrain.has_method("get_attached_count"):
			_terrain_peak = maxi(_terrain_peak, int(terrain.call("get_attached_count")))
		await get_tree().create_timer(2.0).timeout
		elapsed += 4
		index += 1
		if not is_instance_valid(player):
			_failures.append("Player node disappeared during soak.")
			return


func _capture_sample() -> void:
	var sample: Dictionary = {}
	if _plugin != null:
		var parsed = JSON.parse_string(str(_plugin.call("getMemorySnapshotJson")))
		if parsed is Dictionary:
			sample = parsed
		else:
			sample["native_metrics_parse_error"] = true
	sample["elapsed_seconds"] = float(Time.get_ticks_usec() - _start_usec) / 1000000.0
	sample["godot_static_memory_bytes"] = OS.get_static_memory_usage()
	sample["godot_static_memory_peak_bytes"] = OS.get_static_memory_peak_usage()
	sample["godot_fps"] = Engine.get_frames_per_second()
	sample["terrain_active_tiles"] = _current_terrain_tiles()
	_memory_samples.append(sample)


func _capture_frame_window() -> void:
	if _window_elapsed <= 0.0:
		return
	var average := _window_delta_sum / maxf(1.0, float(_window_frames))
	_frame_stats.append({
		"timestamp": Time.get_ticks_usec() - _start_usec,
		"avg_frame_time": int(average * 1000000000.0),
		"nb_swap": _window_frames,
		"fps_avg": float(_window_frames) / maxf(_window_elapsed, 0.001),
		"max_frame_time_ns": int(_window_delta_max * 1000000000.0),
		"threads": [],
	})
	_window_frames = 0
	_window_elapsed = 0.0
	_window_delta_sum = 0.0
	_window_delta_max = 0.0


func _current_terrain_tiles() -> int:
	var terrain := get_tree().root.find_child("TerrainExpansionRuntime", true, false)
	if terrain != null and terrain.has_method("get_attached_count"):
		var count := int(terrain.call("get_attached_count"))
		_terrain_peak = maxi(_terrain_peak, count)
		return count
	return 0


func _make_report(control_checks: Dictionary, soak_seconds: int) -> Dictionary:
	return {
		"name":"GTA GHIBLI Android Game Loop",
		"start_timestamp":Time.get_unix_time_from_system() * 1000000.0,
		"driver_info":"Godot 4.7; Android native Game Loop plugin; scenario %d" % _scenario,
		"scenario":_scenario,
		"status":"FAILED" if not _failures.is_empty() else "PASS",
		"duration_seconds":float(Time.get_ticks_usec() - _start_usec) / 1000000.0,
		"requested_soak_seconds":soak_seconds,
		"control_checks":control_checks,
		"movement_checks":_movement_results,
		"camera_checks":_camera_results,
		"memory_samples":_memory_samples,
		"terrain_peak_active_tiles":_terrain_peak,
		"frame_stats":_frame_stats,
		"failures":_failures,
		"metrics_note":"Unavailable Android metrics remain null. Process PSS/swap, system RAM/swap, and Godot allocator values are reported as separate measurements.",
	}


func _finish_report() -> void:
	_finished = true
	_running = false
	if _plugin != null:
		_plugin.call("writeOutputJson", JSON.stringify(_make_report({}, 0), "\t"))
		_plugin.call("finishGameLoop")
	else:
		push_error("GTA_GHIBLI_GAME_LOOP_FAILED: " + "; ".join(_failures))
