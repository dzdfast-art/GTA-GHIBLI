extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var registry_script := load("res://scripts/world/world_repair_registry.gd")
	if registry_script == null:
		_fail("World repair registry script could not be loaded.")
		return
	var registry: RefCounted = registry_script.new()
	if not bool(registry.call("register_station", "marsa_signal", "Marsa Signal Relay", Vector3(-81.0, 0.0, 17.0))):
		_fail("The registry rejected a valid repair station.")
		return
	if not bool(registry.call("register_station", "pine_signal", "Pine Signal Relay", Vector3(16.0, 0.0, -18.0))):
		_fail("The registry rejected a second repair station.")
		return
	if not bool(registry.call("register_station", "amber_signal", "Amber Signal Relay", Vector3(115.0, 0.0, -18.0), "damaged")):
		_fail("The registry rejected a valid damaged station.")
		return
	if bool(registry.call("register_station", "marsa_signal", "Duplicate", Vector3.ZERO)):
		_fail("The registry accepted a duplicate station ID.")
		return
	if bool(registry.call("set_station_state", "unknown_station", "powered")):
		_fail("The registry accepted a state change for an unknown station.")
		return
	if bool(registry.call("set_station_state", "marsa_signal", "hacked")):
		_fail("The registry accepted an unsupported station state.")
		return
	if not bool(registry.call("set_station_state", "marsa_signal", "powered")):
		_fail("A valid repair station could not be powered.")
		return
	var snapshot: Dictionary = registry.call("snapshot")
	if snapshot != {"amber_signal": "damaged", "marsa_signal": "powered", "pine_signal": "offline"}:
		_fail("The repair registry snapshot did not preserve each station state.")
		return

	var restored: RefCounted = registry_script.new()
	for station_id in ["marsa_signal", "pine_signal", "amber_signal"]:
		if not bool(restored.call("register_station", station_id, station_id, Vector3.ZERO)):
			_fail("A second registry could not register its station definitions.")
			return
	if not bool(restored.call("restore", snapshot)):
		_fail("The repair registry could not restore a valid station-state snapshot.")
		return
	if not bool(restored.call("is_station_powered", "marsa_signal")):
		_fail("The powered station state was not restored.")
		return
	if str(restored.call("get_station_state", "amber_signal")) != "damaged":
		_fail("The damaged station state was not restored.")
		return
	if str(restored.call("get_station_state", "pine_signal")) != "offline":
		_fail("The offline station state was not restored.")
		return
	if bool(restored.call("restore", {"marsa_signal": "powered", "unknown_station": "damaged"})):
		_fail("The registry accepted an unknown station in a save snapshot.")
		return
	if not bool(restored.call("reset_all")):
		_fail("The registry could not reset all stations to offline.")
		return
	for station_id in ["marsa_signal", "pine_signal", "amber_signal"]:
		if str(restored.call("get_station_state", station_id)) != "offline":
			_fail("A station remained powered after the registry reset.")
			return

	print("PASS: the reusable world repair registry validates IDs/states, snapshots, restores and resets stations.")
	quit(0)


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
