extends RefCounted
class_name GhibliWorldRepairRegistry

const VALID_STATES: Array[String] = ["offline", "powered", "damaged"]

var stations: Dictionary = {}


func register_station(station_id: String, display_name: String, position: Vector3, initial_state: String = "offline") -> bool:
	if station_id.is_empty() or display_name.is_empty() or stations.has(station_id):
		return false
	if not VALID_STATES.has(initial_state):
		return false
	stations[station_id] = {"display_name": display_name, "position": position, "state": initial_state}
	return true


func set_station_state(station_id: String, state: String) -> bool:
	if not stations.has(station_id) or not VALID_STATES.has(state):
		return false
	var record: Dictionary = stations[station_id]
	record["state"] = state
	stations[station_id] = record
	return true


func get_station_state(station_id: String) -> String:
	if not stations.has(station_id):
		return ""
	return str(stations[station_id].get("state", "offline"))


func is_station_powered(station_id: String) -> bool:
	return get_station_state(station_id) == "powered"


func get_station_ids() -> Array[String]:
	var result: Array[String] = []
	for station_id in stations:
		result.append(str(station_id))
	result.sort()
	return result


func reset_all(state: String = "offline") -> bool:
	if not VALID_STATES.has(state):
		return false
	for station_id in stations:
		set_station_state(str(station_id), state)
	return true


func snapshot() -> Dictionary:
	var result: Dictionary = {}
	for station_id in get_station_ids():
		result[station_id] = get_station_state(station_id)
	return result


func restore(snapshot_value: Variant) -> bool:
	if not snapshot_value is Dictionary:
		return false
	var normalized: Dictionary = {}
	for station_id_value in snapshot_value:
		var station_id := str(station_id_value)
		var state := str(snapshot_value[station_id_value])
		if not stations.has(station_id) or not VALID_STATES.has(state):
			return false
		normalized[station_id] = state
	for station_id in stations:
		set_station_state(str(station_id), str(normalized.get(station_id, "offline")))
	return true
