extends Node

## Runs in-app scenarios only when the native Android bridge confirms a Game Loop Intent.

const GAME_LOOP_SINGLETON := "GameLoopBridge"
const SCENARIO_STARTUP := 1
const SCENARIO_PERFORMANCE := 2
const PERFORMANCE_DURATION_SECONDS := 12.0
const SINGLETON_WAIT_FRAME_LIMIT := 180


func run_if_requested() -> void:
	print("GTA_GHIBLI_GAME_LOOP_RUNNER_START platform=%s" % OS.get_name())
	if OS.get_name() != "Android":
		print("GTA_GHIBLI_GAME_LOOP_SKIP reason=not_android")
		return

	# Godot 4.7 registers Java plugin methods on the render thread. The Android
	# Activity can receive TEST_LOOP before the native singleton is exposed to
	# GDScript, so wait instead of making a one-shot early check.
	var waited_frames := 0
	while not Engine.has_singleton(GAME_LOOP_SINGLETON) and waited_frames < SINGLETON_WAIT_FRAME_LIMIT:
		await get_tree().process_frame
		waited_frames += 1

	if not Engine.has_singleton(GAME_LOOP_SINGLETON):
		push_error(
			"GTA_GHIBLI_GAME_LOOP_BRIDGE_MISSING waited_frames=%d" % waited_frames
		)
		return

	var bridge: Object = Engine.get_singleton(GAME_LOOP_SINGLETON)
	var loop_active := bool(bridge.call("isGameLoopActive"))
	print(
		"GTA_GHIBLI_GAME_LOOP_BRIDGE_READY waited_frames=%d active=%s scenario=%d" %
		[waited_frames, str(loop_active).to_lower(), int(bridge.call("getScenario"))]
	)
	if not loop_active:
		print("GTA_GHIBLI_GAME_LOOP_SKIP reason=no_test_loop_intent")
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

	# _mark_main_ready() only reaches this runner after process_frame and
	# frame_post_draw. Use the frames already rendered by that point; waiting
	# for 30 more frames makes the startup test exceed its deadline on slow
	# software-rendered emulators.
	var rendered_frames := Engine.get_frames_drawn()
	var sample_start_usec := Time.get_ticks_usec()
	var frame_stats := _make_frame_sample(0, sample_start_usec)
	passed = passed and rendered_frames > 0

	return {
		"status": "pass" if passed else "fail",
		"checks": checks,
		"rendered_frames": rendered_frames,
		"fps": Engine.get_frames_per_second(),
		"static_memory_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"render_objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"frame_stats": frame_stats,
	}


func _run_performance_scenario(start_ticks_usec: int) -> Dictionary:
	var frame_stats: Array[Dictionary] = []
	var fps_values: Array[float] = []
	var max_static_memory := 0
	var last_sample_usec := Time.get_ticks_usec()
	var last_sample_frames := Engine.get_frames_drawn()
	var elapsed := 0.0
	var rendered_frames_total := 0

	while elapsed < PERFORMANCE_DURATION_SECONDS:
		await get_tree().create_timer(1.0).timeout
		var now_usec := Time.get_ticks_usec()
		var now_frames := Engine.get_frames_drawn()
		elapsed = float(now_usec - start_ticks_usec) / 1000000.0

		var fps := float(Engine.get_frames_per_second())
		var static_memory := int(Performance.get_monitor(Performance.MEMORY_STATIC))
		var render_objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		var frame_delta := maxi(now_frames - last_sample_frames, 0)
		var time_delta_usec := maxi(now_usec - last_sample_usec, 1)
		var average_frame_time_ns := int(float(time_delta_usec) * 1000.0 / float(maxi(frame_delta, 1)))

		fps_values.append(fps)
		max_static_memory = maxi(max_static_memory, static_memory)
		rendered_frames_total += frame_delta
		frame_stats.append({
			"timestamp": now_usec - start_ticks_usec,
			"avg_frame_time": average_frame_time_ns,
			"nb_swap": frame_delta,
			"fps": fps,
			"static_memory_bytes": static_memory,
			"render_objects": render_objects,
		})
		last_sample_usec = now_usec
		last_sample_frames = now_frames

	var min_fps := fps_values[0] if not fps_values.is_empty() else 0.0
	var max_fps := min_fps
	var sum_fps := 0.0
	for fps in fps_values:
		min_fps = minf(min_fps, fps)
		max_fps = maxf(max_fps, fps)
		sum_fps += fps

	var process_alive := is_instance_valid(get_parent()) and get_parent().is_inside_tree()
	return {
		"status": "pass" if process_alive and not frame_stats.is_empty() and rendered_frames_total > 0 else "fail",
		"process_alive_at_end": process_alive,
		"rendered_frames": rendered_frames_total,
		"sample_count": frame_stats.size(),
		"min_fps": min_fps,
		"average_fps": sum_fps / float(maxi(fps_values.size(), 1)),
		"max_fps": max_fps,
		"max_static_memory_bytes": max_static_memory,
		"frame_stats": frame_stats,
	}


func _make_frame_sample(start_frames: int, start_usec: int) -> Array[Dictionary]:
	var elapsed_usec := maxi(Time.get_ticks_usec() - start_usec, 1)
	var drawn_frames := maxi(Engine.get_frames_drawn() - start_frames, 0)
	var fps := float(Engine.get_frames_per_second())
	var average_frame_time_ns := int(float(elapsed_usec) * 1000.0 / float(maxi(drawn_frames, 1)))
	return [{
		"timestamp": elapsed_usec,
		"avg_frame_time": average_frame_time_ns,
		"nb_swap": drawn_frames,
		"fps": fps,
		"static_memory_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"render_objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
	}]
