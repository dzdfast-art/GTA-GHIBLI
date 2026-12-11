extends SceneTree

const APPROVED_VOICE_URL_PREFIX := "https://resource2.heygen.ai/"

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	var file := FileAccess.open("res://data/characters/world_dialogue_ar.json", FileAccess.READ)
	if file == null:
		_fail("Arabic dialogue data file is missing.")
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		_fail("Arabic dialogue JSON is invalid.")
		return
	var total := 0
	for character_id in parsed.get("characters", {}):
		if str(character_id).length() > 64 or not str(character_id).is_valid_identifier():
			_fail("Character ID is unsafe for local voice caching: " + str(character_id))
			return
		for line in parsed.characters[character_id].get("lines", []):
			total += 1
			var line_id := str(line.get("line_id", ""))
			if line_id.length() > 64 or not line_id.is_valid_identifier():
				_fail("Dialogue line ID is unsafe for local voice caching: " + line_id)
				return
			var audio_url := str(line.get("audio_url", ""))
			if not audio_url.is_empty() and (not audio_url.begins_with(APPROVED_VOICE_URL_PREFIX) or audio_url.contains("@")):
				_fail("Dialogue audio URL is outside the approved HTTPS host: " + line_id)
				return
			if not line.has("emotion_id") or not line.has("performance_direction_ar") or not line.has("performance_recording_status"):
				_fail("Dialogue line lacks emotion performance metadata: " + str(line.get("line_id", "unknown")))
				return
	if total < 20:
		_fail("Expected the existing character dialogue library to contain at least 20 lines.")
		return
	var mira_file := FileAccess.open("res://data/dialogue/mira_intro_ar.json", FileAccess.READ)
	if mira_file == null:
		_fail("Mira dialogue data file is missing.")
		return
	var mira_data = JSON.parse_string(mira_file.get_as_text())
	if not mira_data is Dictionary:
		_fail("Mira dialogue JSON is invalid.")
		return
	var mira_greeting: Dictionary = mira_data.get("greeting", {})
	var mira_line_id := str(mira_greeting.get("line_id", ""))
	var mira_audio_url := str(mira_greeting.get("audio_url", ""))
	if mira_line_id.length() > 64 or not mira_line_id.is_valid_identifier():
		_fail("Mira dialogue line ID is unsafe for local voice caching.")
		return
	if not mira_audio_url.is_empty() and (not mira_audio_url.begins_with(APPROVED_VOICE_URL_PREFIX) or mira_audio_url.contains("@")):
		_fail("Mira voice URL is outside the approved HTTPS host.")
		return
	print("PASS: %d Arabic dialogue lines have approved HTTPS voice URLs and safe cache IDs." % total)
	quit(0)

func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
