extends SceneTree

const MAIN_SCENE: PackedScene = preload("res://main.tscn")

var _main: Node3D


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	_main = MAIN_SCENE.instantiate() as Node3D
	if _main == null:
		await _fail("The main scene could not be instantiated.")
		return
	root.add_child(_main)
	for frame_index in range(180):
		await process_frame

	if _main.get_node_or_null("Player") == null:
		await _fail("The main scene did not create its player during the runtime smoke window.")
		return
	if _main.get_node_or_null("MobileControls") == null:
		await _fail("The main scene did not create mobile controls during the runtime smoke window.")
		return

	await _cleanup_fixture()
	print("PASS: main scene ran for 180 frames, exposed the player and mobile controls, and released its complete scene tree.")
	quit(0)


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	await _cleanup_fixture()
	quit(1)


func _cleanup_fixture() -> void:
	if is_instance_valid(_main):
		_main.free()
		_main = null
	await process_frame
	await process_frame
