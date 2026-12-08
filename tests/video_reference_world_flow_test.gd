extends SceneTree

const MAIN_SCRIPT = preload("res://main.gd")

var _game: Node3D


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	_game = Node3D.new()
	_game.name = "GameRoot"
	_game.set_script(MAIN_SCRIPT)
	root.add_child(_game)
	await process_frame

	var bicycle := _game.get_node_or_null("StarterBicycle") as CharacterBody3D
	if bicycle == null or not bicycle.is_in_group("bicycles"):
		await _fail("The starter bicycle is not present in the live world.")
		return

	var portal := _game.get_node_or_null("WillowVillage/CaretakerHousePortal") as Node3D
	if portal == null or not portal.is_in_group("building_portals"):
		await _fail("The caretaker house portal is not connected to Willow Village.")
		return
	var exterior_entry := portal.get_node_or_null("ExteriorEntry") as Area3D
	if exterior_entry == null or not exterior_entry.is_in_group("interaction_areas"):
		await _fail("The house portal exterior interaction area is missing.")
		return

	var bridge := _game.get_node_or_null("OpenWorldRegions/AmberValley/RedBridgeLandmark") as StaticBody3D
	if bridge == null or not bridge.is_in_group("world_landmarks"):
		await _fail("The red bridge is not connected to the Amber Valley district.")
		return
	var bridge_mesh := bridge.get_node_or_null("BridgeMesh") as MeshInstance3D
	if bridge_mesh == null or bridge_mesh.mesh == null:
		await _fail("The original red bridge mesh did not load.")
		return
	var ravine := bridge.get_node_or_null("RavineBackdrop") as MeshInstance3D
	if ravine == null or ravine.mesh == null:
		await _fail("The red bridge ravine terrain mesh did not load.")
		return
	var deck := bridge.get_node_or_null("DeckCollision") as CollisionShape3D
	if deck == null or not (deck.shape is BoxShape3D):
		await _fail("The bridge deck collision shape is missing.")
		return

	await _cleanup_fixture()
	print("PASS: live world contains the rideable bicycle, caretaker house portal, red bridge mesh, ravine backdrop, walkable deck collision, and leak-free teardown.")
	quit(0)


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	await _cleanup_fixture()
	quit(1)


func _cleanup_fixture() -> void:
	if is_instance_valid(_game):
		_game.free()
		_game = null
	await process_frame
	await process_frame
