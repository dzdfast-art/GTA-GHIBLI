extends SceneTree

const VOICE_AUDIO_VALIDATOR = preload("res://scripts/systems/voice_audio_validator.gd")

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	if VOICE_AUDIO_VALIDATOR.is_valid_mp3_payload(PackedByteArray()):
		_fail("Empty audio payload was accepted.")
		return
	if VOICE_AUDIO_VALIDATOR.is_valid_mp3_payload(PackedByteArray([0x00, 0x01, 0x02, 0x03])):
		_fail("Non-MP3 bytes were accepted.")
		return
	if VOICE_AUDIO_VALIDATOR.is_valid_mp3_payload(PackedByteArray([0xFF, 0xFB, 0x00, 0x64])):
		_fail("MP3 frame with a reserved bitrate index was accepted.")
		return

	var mpeg_frame := PackedByteArray([0xFF, 0xFB, 0x90, 0x64])
	if not VOICE_AUDIO_VALIDATOR.is_valid_mp3_payload(mpeg_frame):
		_fail("A valid MPEG audio frame header was rejected.")
		return

	var id3_payload := PackedByteArray([
		0x49, 0x44, 0x33, 0x04, 0x00, 0x00,
		0x00, 0x00, 0x00, 0x00,
		0xFF, 0xFB, 0x90, 0x64
	])
	if not VOICE_AUDIO_VALIDATOR.is_valid_mp3_payload(id3_payload):
		_fail("A valid ID3 header followed by an MPEG frame was rejected.")
		return

	var truncated_id3 := PackedByteArray([0x49, 0x44, 0x33, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
	if VOICE_AUDIO_VALIDATOR.is_valid_mp3_payload(truncated_id3):
		_fail("An ID3 header without an audio frame was accepted.")
		return

	var oversized := PackedByteArray()
	oversized.resize(VOICE_AUDIO_VALIDATOR.MAX_VOICE_BYTES + 1)
	oversized[0] = 0xFF
	oversized[1] = 0xFB
	oversized[2] = 0x90
	oversized[3] = 0x64
	if VOICE_AUDIO_VALIDATOR.is_valid_mp3_payload(oversized):
		_fail("An audio payload larger than the cache limit was accepted.")
		return

	print("PASS: voice MP3 frame, ID3 metadata, truncation and size boundaries.")
	quit(0)

func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
