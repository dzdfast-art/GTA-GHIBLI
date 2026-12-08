extends SceneTree

const MAIN_SCENE: PackedScene = preload("res://main.tscn")


func _initialize() -> void:
	call_deferred("_run_lifecycle_test")


func _run_lifecycle_test() -> void:
	var main_instance := MAIN_SCENE.instantiate()
	if main_instance == null:
		_fail("The main scene could not be instantiated.")
		return
	root.add_child(main_instance)
	for frame_index in range(180):
		await process_frame

	var ambience := main_instance.get_node_or_null("NatureAmbience")
	if ambience == null:
		_fail("The main scene did not create its NatureAmbience node.", main_instance)
		return
	var recording_player := ambience.get("_field_recording_player") as AudioStreamPlayer
	if recording_player == null or recording_player.stream == null:
		_fail("The main scene did not initialize its original field-recording player.", main_instance)
		return

	main_instance.queue_free()
	await process_frame
	await process_frame
	if is_instance_valid(main_instance):
		_fail("The main scene instance remained alive after queue_free().")
		return
	main_instance = null
	# Let AudioServer complete its fade-out deletion for scene-owned audio.
	await create_timer(1.0).timeout

	print("PASS: Main scene ran for 180 frames, audio initialized, and all scene nodes/resources were released.")
	quit(0)


func _fail(message: String, instance: Node = null) -> void:
	if is_instance_valid(instance):
		instance.queue_free()
	push_error("FAIL: " + message)
	quit(1)
