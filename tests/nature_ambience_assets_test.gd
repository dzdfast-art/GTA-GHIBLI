extends SceneTree

const AMBIENCE_SCRIPT = preload("res://scripts/audio/nature_ambience.gd")
const EXPECTED_THEMES := ["dawn", "forest_day", "night", "coast", "rain", "storm"]

var _ambience: Node

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	var ambience := Node.new()
	ambience.set_script(AMBIENCE_SCRIPT)
	_ambience = ambience
	root.add_child(ambience)
	await process_frame
	await process_frame
	if str(ambience.get("_field_recording_theme")) != "dawn":
		await _fail("The dawn ambience track was not selected at the opening game hour.")
		return
	var player := ambience.get("_field_recording_player") as AudioStreamPlayer
	if player == null or not (player.stream is AudioStreamWAV):
		await _fail("The dawn PCM audio asset did not load into the audio player.")
		return
	for theme in EXPECTED_THEMES:
		var paths: PackedStringArray = ambience.call("get_field_recording_paths", theme)
		if paths.size() != 6:
			await _fail("Expected six sequential ambience variations for theme: " + theme)
			return
		for path in paths:
			if not ResourceLoader.exists(path):
				await _fail("An ambience variation is missing: " + path)
				return
			var asset := ResourceLoader.load(path, "AudioStreamWAV", ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamWAV
			if asset == null or asset.mix_rate != 22050 or not asset.stereo:
				await _fail("An ambience variation is not stereo 22050 Hz PCM WAV: " + path)
				return
			if asset.get_length() < 20.0 or asset.get_length() > 23.0:
				await _fail("An ambience variation has an unexpected duration: " + path)
				return
			asset = null
	if str(ambience.get("_field_recording_theme")) != "dawn":
		await _fail("The opening ambience theme changed unexpectedly during validation.")
		return
	ambience.call("set_biome", "coast")
	await create_timer(0.2).timeout
	if str(ambience.get("_field_recording_theme")) != "coast":
		await _fail("Coastal ambience was not selected for the coastal biome.")
		return
	ambience.call("set_weather", "rain")
	await create_timer(0.2).timeout
	if str(ambience.get("_field_recording_theme")) != "rain":
		await _fail("Rain ambience did not override the biome ambience.")
		return
	ambience.call("set_weather", "storm")
	await create_timer(0.2).timeout
	if str(ambience.get("_field_recording_theme")) != "storm":
		await _fail("Storm ambience was not selected.")
		return
	ambience.call("set_weather", "clear")
	await create_timer(0.2).timeout
	if str(ambience.get("_field_recording_theme")) != "coast":
		await _fail("Clearing the weather did not restore coastal ambience.")
		return
	await _cleanup_fixture()
	print("PASS: Six original stereo ambience variations per theme load and switch by time, biome and weather; playback and loaded resources released.")
	quit(0)

func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	await _cleanup_fixture()
	quit(1)


func _cleanup_fixture() -> void:
	if is_instance_valid(_ambience):
		_ambience.free()
		_ambience = null
	await process_frame
	await process_frame
	# AudioStreamPlayer stop commands are consumed by the mixer thread.
	# Let the generator and the final WAV playback release their references before exit.
	await create_timer(0.75).timeout
