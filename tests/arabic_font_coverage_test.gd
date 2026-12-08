extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var theme := load("res://assets/ui/default_theme.tres") as Theme
	if theme == null:
		_fail("The shared Arabic-capable UI theme could not be loaded.")
		return

	var font: Font = theme.default_font
	if font == null:
		_fail("The shared UI theme has no default font.")
		return

	var required_codepoints: Array[int] = [
		0x0627, # alef
		0x0644, # lam
		0x0639, # ain
		0x0631, # reh
		0x0628, # beh
		0x064A, # yeh
		0x0629, # teh marbuta
		0x062C, # jeem
		0x0632, # zain
		0x0626, # yeh with hamza
		0x0645, # meem
		0x0646, # noon
		0x0647  # heh
	]
	for codepoint in required_codepoints:
		if not font.has_char(codepoint):
			_fail("Arabic font is missing U+%04X." % codepoint)
			return

	var configured_theme := str(ProjectSettings.get_setting("gui/theme/custom", ""))
	if configured_theme != "res://assets/ui/default_theme.tres":
		_fail("The project-wide custom theme is not configured.")
		return

	print("PASS: shared Godot theme contains the pinned Arabic font.")
	print("PASS: required Arabic glyph coverage is present.")
	print("NOTE: this test checks glyph coverage; visual shaping is verified by the Chromium screenshot artifact.")
	quit(0)


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
