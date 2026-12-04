extends Node

## Runs in-app scenarios only when the native Android bridge confirms a Game Loop Intent.

const GAME_LOOP_SINGLETON := "GameLoopBridge"
const SCENARIO_STARTUP := 1
const SCENARIO_PERFORMANCE := 2
const PERFORMANCE_DURATION_SECONDS := 12.0


func run_if_requested() -> void:
	if OS.get_name() != "Android" or not Engine.has_singleton(GAME_LOOP_SINGLETON):
		return

	var bridge: Object = Engine.get_singleton(GAME_LOOP_SINGLETON)
	if not bool(bridge.call("isGameLoopActive")):
		return

	await get_tree().process_frame
	var scenario := int(bridge.call("getScenario"))
	var start_unix_usec := int(Time.get_unix_time_from_system() * 1000000.0)
	var start_ticks_usec := Time.get_ticks_usec()
	var result: Dictionary

	match scenario:
		SCENARIO_STARTUP:
			result = await _run_startup_scenario()
		SCENARIO_PERFORMANCE:
			result = await _run_performance_scenario(start_ticks_usec)
		_:
			result = {
				"status": "fail",
				"error": "unsupported_scenario",
				"scenario": scenario,
			}

	result["name"] = "GTA GHIBLI Game Loop"
	result["scenario"] = scenario
	result["start_timestamp"] = start_unix_usec
	result["duration_usec"] = Time.get_ticks_usec() - start_ticks_usec

	var result_json := JSON.stringify(result)
	var output_written := bool(bridge.call("writeResult", result_json))
	var passed := str(result.get("status", "fail")) == "pass" and output_written
	print(
		"GTA_GHIBLI_GAME_LOOP_FINISHED scenario=%d status=%s output_written=%s" %
		[scenario, "PASS" if passed else "FAIL", str(output_written).to_lower()]
	)
	bridge.call("finishGameLoop")


func _run_startup_scenario() -> Dictionary:
	var required_nodes: Array[String] = [
		"Player",
		"WillowVillage",
		"StarterCar",
		"StarterBicycle",
		"MobileControls",
		"OpenWorldRegions",
		"WorldClock",
		"WorldWeather",
		"WildlifeDirector",
		"MissionManager",
	]
	var checks: Dictionary = {}
	var passed := true

	for node_path in required_nodes:
		var found := get_parent().get_node_or_null(node_path) != null
		checks[node_path] = found
		passed = passed and found

	var player := get_parent().get_node_or_null("Player")
	var camera := get_parent().get_node_or_null("Player/CameraPivot/SpringArm3D/Camera3D")
	var joystick := get_parent().get_node_or_null("MobileControls/HUD/MovementJoystick")
	checks["player_camera"] = camera is Camera3D
	checks["movement_joystick"] = joystick is Control
	passed = passed and camera is Camera3D and joystick is Control and player is CharacterBody3D

	for frame_index in range(30):
		await get_tree().process_frame

	return {
		"status": "pass" if passed else "fail",
		"checks": checks,
		"fps": Engine.get_frames_per_second(),
		"static_memory_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"render_objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"frame_stats": _single_frame_sample(),
	}


func _run_performance_scenario(start_ticks_usec: int) -> Dictionary:
	var frame_stats: Array[Dictionary] = []
	var fps_values: Array[float] = []
	var max_static_memory := 0
	var elapsed := 0.0

	while elapsed < PERFORMANCE_DURATION_SECONDS:
		await get_tree().create_timer(1.0).timeout
		elapsed = float(Time.get_ticks_usec() - start_ticks_usec) / 1000000.0
		var fps := float(Engine.get_frames_per_second())
		var static_memory := int(Performance.get_monitor(Performance.MEMORY_STATIC))
		var render_objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		fps_values.append(fps)
		max_static_memory = maxi(max_static_memory, static_memory)
		frame_stats.append({
			"timestamp": Time.get_ticks_usec() - start_ticks_usec,
			"avg_frame_time": int(1000000000.0 / maxf(fps, 1.0)),
			"nb_swap": frame_stats.size() + 1,
			"fps": fps,
			"static_memory_bytes": static_memory,
			"render_objects": render_objects,
		})

	var min_fps := fps_values[0] if not fps_values.is_empty() else 0.0
	var max_fps := min_fps
	var sum_fps := 0.0
	for fps in fps_values:
		min_fps = minf(min_fps, fps)
		max_fps = maxf(max_fps, fps)
		sum_fps += fps

	var process_alive := is_instance_valid(get_parent()) and get_parent().is_inside_tree()
	return {
		"status": "pass" if process_alive and not frame_stats.is_empty() else "fail",
		"process_alive_at_end": process_alive,
		"sample_count": frame_stats.size(),
		"min_fps": min_fps,
		"average_fps": sum_fps / float(maxi(fps_values.size(), 1)),
		"max_fps": max_fps,
		"max_static_memory_bytes": max_static_memory,
		"frame_stats": frame_stats,
	}


func _single_frame_sample() -> Array[Dictionary]:
	var fps := float(Engine.get_frames_per_second())
	return [{
		"timestamp": 0,
		"avg_frame_time": int(1000000000.0 / maxf(fps, 1.0)),
		"nb_swap": 1,
		"fps": fps,
		"static_memory_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"render_objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
	}]
