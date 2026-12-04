extends Node

## Runs only in the dedicated qa_android_game_loop export.
## Scenario 1 measures in-engine joystick displacement and camera rotation.
## Scenario 2 records Android/Godot memory and terrain-streaming observations.
## Output is written only to the logFile URI supplied by Firebase Test Lab.

const TEST_LOOP_ACTION := "com.google.intent.action.TEST_LOOP"
const SCENARIO_CONTROLS := 1
const SCENARIO_MEMORY := 2
const MEMORY_SAMPLE_INTERVAL_SECONDS := 5.0
const MEMORY_SAMPLES_PER_DISTRICT := 4
const MOVEMENT_FRAMES := 24
const MOVEMENT_DIRECTIONS := [
	{"name": "forward", "relative": Vector2(0.0, -55.0), "input": Vector2(0.0, -1.0)},
	{"name": "backward", "relative": Vector2(0.0, 55.0), "input": Vector2(0.0, 1.0)},
	{"name": "left", "relative": Vector2(-55.0, 0.0), "input": Vector2(-1.0, 0.0)},
	{"name": "right", "relative": Vector2(55.0, 0.0), "input": Vector2(1.0, 0.0)},
]
const CAMERA_DIRECTIONS := [
	{"name": "left", "relative": Vector2(-45.0, 0.0), "axis": "yaw", "sign": 1.0},
	{"name": "right", "relative": Vector2(45.0, 0.0), "axis": "yaw", "sign": -1.0},
	{"name": "up", "relative": Vector2(0.0, -40.0), "axis": "pitch", "sign": 1.0},
	{"name": "down", "relative": Vector2(0.0, 40.0), "axis": "pitch", "sign": -1.0},
]
const MEMORY_DISTRICTS := ["HarborCity", "PineHighlands", "AmberValley", "SapphireCoast"]

var _activity
var _log_uri
var _start_timestamp_usec := 0
var _frame_sampling_enabled := false
var _frame_delta_total := 0.0
var _frame_count := 0


func _ready() -> void:
	if not OS.has_feature("qa_android_game_loop") or not OS.has_feature("android"):
		queue_free()
		return
	call_deferred("_start_if_game_loop_intent")


func _process(delta: float) -> void:
	if _frame_sampling_enabled:
		_frame_delta_total += delta
		_frame_count += 1


func _start_if_game_loop_intent() -> void:
	var android_runtime = Engine.get_singleton("AndroidRuntime")
	if android_runtime == null:
		print("GTA_GHIBLI_GAME_LOOP_UNAVAILABLE: AndroidRuntime singleton is missing.")
		queue_free()
		return

	_activity = android_runtime.getActivity()
	if _activity == null:
		print("GTA_GHIBLI_GAME_LOOP_UNAVAILABLE: Android Activity is missing.")
		queue_free()
		return

	var launch_intent = _activity.getIntent()
	if launch_intent == null:
		queue_free()
		return

	var action_value = launch_intent.getAction()
	if action_value == null or str(action_value) != TEST_LOOP_ACTION:
		queue_free()
		return

	var scenario := int(launch_intent.getIntExtra("scenario", 0))
	_log_uri = launch_intent.getData()
	_start_timestamp_usec = _unix_time_usec()
	print("GTA_GHIBLI_GAME_LOOP_STARTED scenario=", scenario)

	match scenario:
		SCENARIO_CONTROLS:
			await _run_controls_scenario()
		SCENARIO_MEMORY:
			await _run_memory_scenario()
		_:
			await _finish_run({
				"name": "GTA GHIBLI Game Loop - Unknown Scenario",
				"start_timestamp": _start_timestamp_usec,
				"driver_info": "Godot 4.7 Android Game Loop QA",
				"result_status": "FAIL",
				"failure": "Unsupported scenario number: %d" % scenario,
				"frame_stats": [],
			})


func _skip_opening_cinematic() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var current_scene := get_tree().current_scene
	if current_scene == null:
		return
	var cinematic := current_scene.get_node_or_null("StoryCinematic")
	if cinematic != null and cinematic.has_method("_finish"):
		cinematic.call("_finish")
		await get_tree().create_timer(0.8).timeout


func _run_controls_scenario() -> void:
	await _skip_opening_cinematic()

	var checks: Array[Dictionary] = []
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var controls := get_tree().get_first_node_in_group("mobile_controls") as CanvasLayer
	if player == null or controls == null:
		checks.append({
			"name": "gameplay_nodes_available",
			"passed": false,
			"detail": "Player or mobile_controls group was not found.",
		})
		await _finish_controls_report(checks)
		return

	var joystick := controls.get_node_or_null("HUD/MovementJoystick") as Control
	var camera_pivot := player.get_node_or_null("CameraPivot") as Node3D
	var player_camera := player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if joystick == null or camera_pivot == null or player_camera == null:
		checks.append({
			"name": "control_nodes_available",
			"passed": false,
			"detail": "Movement joystick, camera pivot, or player camera is missing.",
		})
		await _finish_controls_report(checks)
		return

	checks.append({
		"name": "camera_world_transform_isolated",
		"passed": camera_pivot.is_set_as_top_level(),
		"detail": "Camera pivot must be top-level and independent of player yaw.",
	})

	var touch_index := 100
	for direction in MOVEMENT_DIRECTIONS:
		player.velocity = Vector3.ZERO
		await get_tree().physics_frame

		var expected_input: Vector2 = direction["input"]
		var expected_world_direction := _world_direction(player_camera, expected_input)
		var camera_before: Vector3 = camera_pivot.global_rotation
		var start_position: Vector3 = player.global_position
		var joystick_center: Vector2 = joystick.get_global_transform_with_canvas() * (joystick.size * 0.5)
		var release_position := _press_joystick(
			joystick, joystick_center, direction["relative"], touch_index
		)

		for frame_index in range(MOVEMENT_FRAMES):
			await get_tree().physics_frame

		var movement: Vector3 = player.global_position - start_position
		movement.y = 0.0
		var movement_projection := movement.dot(expected_world_direction)
		var camera_after: Vector3 = camera_pivot.global_rotation
		var yaw_change := absf(wrapf(camera_after.y - camera_before.y, -PI, PI))
		var pitch_change := absf(camera_after.x - camera_before.x)
		var movement_passed := movement_projection >= 0.12
		var camera_stable := yaw_change < 0.001 and pitch_change < 0.001

		_release_joystick(joystick, touch_index, release_position)
		await get_tree().physics_frame
		var action_released := not Input.is_action_pressed(_movement_action_for(str(direction["name"])))
		player.velocity = Vector3.ZERO

		checks.append({
			"name": "joystick_%s" % direction["name"],
			"passed": movement_passed and camera_stable and action_released,
			"movement_projection_m": movement_projection,
			"camera_yaw_change_rad_during_walk": yaw_change,
			"camera_pitch_change_rad_during_walk": pitch_change,
			"input_released": action_released,
			"detail": "Measured player displacement against the camera-relative requested world direction.",
		})
		touch_index += 1

	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	for direction in CAMERA_DIRECTIONS:
		var start_rotation: Vector3 = camera_pivot.global_rotation
		var touch_position := Vector2(viewport_size.x * 0.82, viewport_size.y * 0.50)
		var touch := InputEventScreenTouch.new()
		touch.index = touch_index
		touch.pressed = true
		touch.position = touch_position
		camera_pivot.call("_unhandled_input", touch)

		var drag := InputEventScreenDrag.new()
		drag.index = touch_index
		drag.position = touch_position + direction["relative"]
		drag.relative = direction["relative"]
		camera_pivot.call("_unhandled_input", drag)

		var end_rotation: Vector3 = camera_pivot.global_rotation
		var measured_change := wrapf(end_rotation.y - start_rotation.y, -PI, PI) \
			if direction["axis"] == "yaw" else end_rotation.x - start_rotation.x
		var expected_sign := float(direction["sign"])
		var camera_passed := measured_change * expected_sign > 0.001

		var release := InputEventScreenTouch.new()
		release.index = touch_index
		release.pressed = false
		release.position = drag.position
		camera_pivot.call("_unhandled_input", release)

		checks.append({
			"name": "camera_%s" % direction["name"],
			"passed": camera_passed,
			"axis": direction["axis"],
			"measured_rotation_change_rad": measured_change,
			"detail": "Camera pivot rotation was measured after a right-zone touch drag.",
		})
		touch_index += 1

	await _finish_controls_report(checks)


func _finish_controls_report(checks: Array[Dictionary]) -> void:
	var all_passed := not checks.is_empty()
	for check in checks:
		if not bool(check.get("passed", false)):
			all_passed = false

	await _finish_run({
		"name": "GTA GHIBLI Game Loop - Joystick and Camera Regression",
		"start_timestamp": _start_timestamp_usec,
		"driver_info": "Godot 4.7 Android; in-engine GDScript assertions",
		"result_status": "PASS" if all_passed else "FAIL",
		"checks": checks,
		"check_count": checks.size(),
		"passed_check_count": _count_passed(checks),
		"failed_check_count": checks.size() - _count_passed(checks),
		"frame_stats": [],
	})


func _run_memory_scenario() -> void:
	await _skip_opening_cinematic()

	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var current_scene := get_tree().current_scene
	var terrain = current_scene.get_node_or_null("TerrainExpansionRuntime") if current_scene != null else null
	var regions = current_scene.get_node_or_null("OpenWorldRegions") if current_scene != null else null

	if player == null or terrain == null or regions == null:
		await _finish_run({
			"name": "GTA GHIBLI Game Loop - Memory and Terrain Observation",
			"start_timestamp": _start_timestamp_usec,
			"driver_info": "Godot 4.7 Android; in-engine memory sampling",
			"result_status": "FAIL",
			"failure": "Player, TerrainExpansionRuntime, or OpenWorldRegions was not found.",
			"frame_stats": [],
		})
		return

	var samples: Array[Dictionary] = []
	_frame_sampling_enabled = true
	_frame_delta_total = 0.0
	_frame_count = 0
	var loop_start_usec := Time.get_ticks_usec()

	for district_name in MEMORY_DISTRICTS:
		var district := regions.get_node_or_null(district_name) as Node3D
		if district == null:
			samples.append({
				"timestamp": Time.get_ticks_usec() - loop_start_usec,
				"district": district_name,
				"sample_error": "District node was not found.",
			})
			continue

		player.velocity = Vector3.ZERO
		player.global_position = district.global_position + Vector3(0.0, 0.95, 0.0)
		print("GTA_GHIBLI_GAME_LOOP_DISTRICT=", district_name)

		for district_sample in range(MEMORY_SAMPLES_PER_DISTRICT):
			await get_tree().create_timer(MEMORY_SAMPLE_INTERVAL_SECONDS).timeout
			var elapsed_usec := Time.get_ticks_usec() - loop_start_usec
			var frame_total := _frame_count
			var avg_frame_time_ns = null
			var fps_estimate = null
			if frame_total > 0:
				avg_frame_time_ns = int((_frame_delta_total / float(frame_total)) * 1000000000.0)
				fps_estimate = float(frame_total) / MEMORY_SAMPLE_INTERVAL_SECONDS

			var memory_info := _read_system_meminfo()
			var sample := {
				"timestamp": elapsed_usec,
				"avg_frame_time": avg_frame_time_ns,
				"nb_swap": frame_total,
				"fps_estimate": fps_estimate,
				"district": district_name,
				"android_pss_kb": _read_android_pss_kb(),
				"mem_available_kb": memory_info.get("mem_available_kb"),
				"swap_total_kb": memory_info.get("swap_total_kb"),
				"swap_free_kb": memory_info.get("swap_free_kb"),
				"meminfo_readable": memory_info.get("readable", false),
				"godot_static_memory_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC)),
				"godot_object_count": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
				"active_terrain_tiles": int(terrain.call("get_attached_count")),
				"terrain_collision_count": int(terrain.call("get_collision_count")),
				"terrain_streaming_idle": bool(terrain.call("is_streaming_idle")),
			}
			samples.append(sample)
			print("GTA_GHIBLI_GAME_LOOP_MEMORY_SAMPLE=", JSON.stringify(sample))

			_frame_delta_total = 0.0
			_frame_count = 0

	_frame_sampling_enabled = false
	player.velocity = Vector3.ZERO

	var mem_available_values := _numeric_values(samples, "mem_available_kb")
	var swap_free_values := _numeric_values(samples, "swap_free_kb")
	var pss_values := _numeric_values(samples, "android_pss_kb")
	var fps_values := _numeric_values(samples, "fps_estimate")
	var terrain_values := _numeric_values(samples, "active_terrain_tiles")
	await _finish_run({
		"name": "GTA GHIBLI Game Loop - Memory and Terrain Observation",
		"start_timestamp": _start_timestamp_usec,
		"driver_info": "Godot 4.7 Android; four-district terrain streaming observation",
		"result_status": "OBSERVED_COMPLETED",
		"observation_duration_seconds": float(Time.get_ticks_usec() - loop_start_usec) / 1000000.0,
		"sample_count": samples.size(),
		"metrics_summary": {
			"min_mem_available_kb": _min_or_null(mem_available_values),
			"min_swap_free_kb": _min_or_null(swap_free_values),
			"max_android_pss_kb": _max_or_null(pss_values),
			"min_fps_estimate": _min_or_null(fps_values),
			"max_active_terrain_tiles": _max_or_null(terrain_values),
			"meminfo_sample_count": mem_available_values.size(),
			"android_pss_sample_count": pss_values.size(),
		},
		"threshold_policy": "No pass/fail memory threshold is applied until real-device baseline limits are defined. Null means the metric was not readable.",
		"frame_stats": samples,
	})


func _press_joystick(joystick: Control, center: Vector2, relative: Vector2, index: int) -> Vector2:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = true
	touch.position = center
	joystick.call("_input", touch)

	var drag := InputEventScreenDrag.new()
	drag.index = index
	drag.position = center + relative
	drag.relative = relative
	joystick.call("_input", drag)
	return drag.position


func _release_joystick(joystick: Control, index: int, position: Vector2) -> void:
	var release := InputEventScreenTouch.new()
	release.index = index
	release.pressed = false
	release.position = position
	joystick.call("_input", release)


func _world_direction(player_camera: Camera3D, input_vector: Vector2) -> Vector3:
	var camera_right: Vector3 = player_camera.global_basis.x
	var camera_forward: Vector3 = -player_camera.global_basis.z
	camera_right.y = 0.0
	camera_forward.y = 0.0
	camera_right = camera_right.normalized()
	camera_forward = camera_forward.normalized()
	return (camera_right * input_vector.x + camera_forward * -input_vector.y).normalized()


func _movement_action_for(direction_name: String) -> StringName:
	match direction_name:
		"forward":
			return &"ui_up"
		"backward":
			return &"ui_down"
		"left":
			return &"ui_left"
		"right":
			return &"ui_right"
	return &""


func _read_system_meminfo() -> Dictionary:
	var result := {
		"readable": false,
		"mem_available_kb": null,
		"swap_total_kb": null,
		"swap_free_kb": null,
	}
	var file := FileAccess.open("/proc/meminfo", FileAccess.READ)
	if file == null:
		return result

	result["readable"] = true
	for line in file.get_as_text().split("\n"):
		var fields := line.strip_edges().replace("\t", " ").split(" ", false)
		if fields.size() < 2:
			continue
		var key := str(fields[0])
		var value := int(fields[1])
		match key:
			"MemAvailable:":
				result["mem_available_kb"] = value
			"SwapTotal:":
				result["swap_total_kb"] = value
			"SwapFree:":
				result["swap_free_kb"] = value
	return result


func _read_android_pss_kb():
	var wrapper = Engine.get_singleton("JavaClassWrapper")
	if wrapper == null:
		return null
	var debug_class = wrapper.wrap("android.os.Debug")
	if debug_class == null:
		return null
	var pss_kb := int(debug_class.getPss())
	return pss_kb if pss_kb > 0 else null


func _numeric_values(samples: Array[Dictionary], key: String) -> Array[float]:
	var values: Array[float] = []
	for sample in samples:
		var value = sample.get(key)
		if value != null and (value is int or value is float):
			values.append(float(value))
	return values


func _min_or_null(values: Array[float]):
	if values.is_empty():
		return null
	return values.min()


func _max_or_null(values: Array[float]):
	if values.is_empty():
		return null
	return values.max()


func _count_passed(checks: Array[Dictionary]) -> int:
	var count := 0
	for check in checks:
		if bool(check.get("passed", false)):
			count += 1
	return count


func _unix_time_usec() -> int:
	return int(Time.get_unix_time_from_system() * 1000000.0)


func _write_log_file(contents: String) -> bool:
	if _activity == null or _log_uri == null:
		return false
	var wrapper = Engine.get_singleton("JavaClassWrapper")
	if wrapper == null:
		return false

	var output_stream = _activity.getContentResolver().openOutputStream(_log_uri)
	if output_stream == null:
		return false
	var writer_class = wrapper.wrap("java.io.OutputStreamWriter")
	if writer_class == null:
		output_stream.close()
		return false
	var writer = writer_class.OutputStreamWriter(output_stream, "UTF-8")
	if writer == null:
		output_stream.close()
		return false

	writer.write(contents)
	writer.flush()
	writer.close()
	return true


func _finish_run(report: Dictionary) -> void:
	var payload := JSON.stringify(report, "\t")
	var log_written := _write_log_file(payload)
	print("GTA_GHIBLI_GAME_LOOP_LOG_FILE_WRITTEN=", log_written)
	if not log_written:
		print("GTA_GHIBLI_GAME_LOOP_RESULT_JSON=", payload)
		print("GTA_GHIBLI_GAME_LOOP_NOTE=No writable Test Lab logFile URI was supplied; result remains in logcat.")

	await get_tree().create_timer(0.5).timeout
	if _activity != null:
		_activity.finish()
