extends RefCounted

const MAX_VOICE_BYTES := 2097152

static func _is_mpeg_frame(body: PackedByteArray, offset: int) -> bool:
	if offset < 0 or offset + 4 > body.size():
		return false
	if body[offset] != 0xFF or (int(body[offset + 1]) & 0xE0) != 0xE0:
		return false
	var version_id := (int(body[offset + 1]) >> 3) & 0x03
	var layer_id := (int(body[offset + 1]) >> 1) & 0x03
	var bitrate_index := (int(body[offset + 2]) >> 4) & 0x0F
	var sample_rate_index := (int(body[offset + 2]) >> 2) & 0x03
	if version_id == 0x01 or layer_id == 0:
		return false
	if bitrate_index == 0 or bitrate_index == 0x0F:
		return false
	if sample_rate_index == 0x03:
		return false
	return true

static func is_valid_mp3_payload(body: PackedByteArray) -> bool:
	if body.size() < 4 or body.size() > MAX_VOICE_BYTES:
		return false
	var has_id3 := body.size() >= 10 and body[0] == 0x49 and body[1] == 0x44 and body[2] == 0x33
	if has_id3:
		var major_version := int(body[3])
		var revision := int(body[4])
		if major_version < 2 or major_version > 4 or revision == 0xFF:
			return false
		for index in range(6, 10):
			if (int(body[index]) & 0x80) != 0:
				return false
		var tag_size := (int(body[6]) << 21) | (int(body[7]) << 14) | (int(body[8]) << 7) | int(body[9])
		var frame_offset := 10 + tag_size
		if (int(body[5]) & 0x10) != 0:
			frame_offset += 10
		return _is_mpeg_frame(body, frame_offset)
	return _is_mpeg_frame(body, 0)
