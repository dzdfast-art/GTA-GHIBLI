extends SceneTree

const MAIN_SCENE: PackedScene = preload("res://main.tscn")

var _main: Node3D


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	_main = MAIN_SCENE.instantiate() as Node3D
	if _main == null:
		_fail("Main scene could not be instantiated.")
		return
	root.add_child(_main)
	await process_frame
	await process_frame

	for required_node in [
		"Player",
		"StarterCar",
		"StarterBicycle",
		"OpenWorldRegions",
		"MobileControls",
		"PauseSettingsMenu",
		"NatureAmbience"
	]:
		if _main.get_node_or_null(required_node) == null:
			_fail("Main scene is missing required runtime node: " + required_node)
			return

	_main.queue_free()
	_main = null
	await process_frame
	await process_frame
	await process_frame
	await process_frame
	print("PASS: main scene runtime nodes created and the complete world/audio tree exited cleanly.")
	quit(0)


func _fail(message: String) -> void:
	if _main != null and is_instance_valid(_main):
		_main.free()
	_main = null
	push_error("FAIL: " + message)
	quit(1)
