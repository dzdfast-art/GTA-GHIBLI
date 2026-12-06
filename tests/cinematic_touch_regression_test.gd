extends SceneTree

const CINEMATIC_DIRECTOR_SCRIPT = preload("res://scripts/missions/cinematic_director.gd")


func _initialize() -> void:
	call_deferred("_run_cinematic_touch_test")


func _run_cinematic_touch_test() -> void:
	var director := CINEMATIC_DIRECTOR_SCRIPT.new() as CanvasLayer
	root.add_child(director)
	await process_frame

	var lines: Array = director.get("_lines")
	if lines.is_empty():
		_fail("Opening story lines were not loaded.")
		return

	for node_name in ["_top_bar", "_bottom_bar", "_chapter", "_title", "_subtitle", "_hint"]:
		var control := director.get(node_name) as Control
		if control == null:
			_fail("Cinematic UI control %s was not created." % node_name)
			return
		if control.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			_fail("Cinematic UI control %s can still consume touch input." % node_name)
			return

	if not bool(director.get("_active")):
		_fail("Opening cinematic did not start.")
		return
	if not is_instance_valid(director.get("_player")) or director.get("_player") == null:
		# The isolated test has no player, which is acceptable; the cinematic
		# must still accept input and complete its subtitle sequence.
		pass

	for touch_number in range(lines.size()):
		var touch := InputEventScreenTouch.new()
		touch.index = 1
		touch.pressed = true
		touch.position = Vector2(
			root.get_viewport().get_visible_rect().size.x * 0.80,
			root.get_viewport().get_visible_rect().size.y * 0.95
		)
		director.call("_input", touch)
		await process_frame

	if bool(director.get("_active")):
		_fail("Touch skip did not finish all opening lines and restore gameplay.")
		return
	if int(director.get("_index")) < lines.size():
		_fail("Cinematic did not advance through every story line.")
		return

	print("CINEMATIC_TOUCH_REGRESSION_PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error("CINEMATIC_TOUCH_REGRESSION_FAIL: " + message)
	quit(1)
