extends RefCounted

const SETTINGS_PATH := "user://gta_ghibli_settings.cfg"

static func is_enabled() -> bool:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return false
	return bool(config.get_value("game", "allow_remote_voice", false))
