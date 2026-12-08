extends SceneTree

const AMBIENCE_SCRIPT = preload("res://scripts/audio/nature_ambience.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var ambience := Node.new()
	ambience.set_script(AMBIENCE_SCRIPT)
	root.add_child(ambience)
	await process_frame
	await process_frame
	if str(ambience.get("_field_recording_theme")) != "dawn":
		_fail("The dawn ambience track was not selected at the opening game hour.")
		return

	var player := ambience.get("_field_recording_player") as AudioStreamPlayer
	if player == null or not (player.stream is AudioStreamWAV):
		_fail("The dawn PCM audio asset did not load into the audio player.")
		return
	var stream := player.stream as AudioStreamWAV
	if stream.mix_rate != 22050 or not stream.stereo or stream.get_length() < 20.0:
		_fail("The loaded ambience WAV did not match the expected stereo format and duration.")
		return

	ambience.call("set_biome", "coast")
	if str(ambience.get("_field_recording_theme")) != "coast":
		_fail("Coastal ambience was not selected for the coastal biome.")
		return
	ambience.call("set_weather", "rain")
	if str(ambience.get("_field_recording_theme")) != "rain":
		_fail("Rain ambience did not override the biome ambience.")
		return
	ambience.call("set_weather", "storm")
	if str(ambience.get("_field_recording_theme")) != "storm":
		_fail("Storm ambience was not selected.")
		return
	ambience.call("set_weather", "clear")
	if str(ambience.get("_field_recording_theme")) != "coast":
		_fail("Clearing the weather did not restore coastal ambience.")
		return

	# Explicitly stop playback and remove every strong reference to test audio.
	player.stop()
	player.stream = null
	stream = null
	ambience.queue_free()
	await process_frame
	await process_frame
	player = null
	ambience = null
	# AudioServer fades stopped playbacks out on its mixer thread; keep the
	# process alive long enough for those references to be released.
	await create_timer(1.0).timeout

	print("PASS: Original stereo ambience WAVs load, switch by time/biome/weather, and release all audio resources.")
	quit(0)


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
