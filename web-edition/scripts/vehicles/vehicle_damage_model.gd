extends RefCounted
class_name GhibliVehicleDamageModel

var durability: float = 100.0
var max_durability: float = 100.0
var impact_threshold: float = 4.0
var damage_per_speed: float = 2.5


func configure(values: Dictionary) -> bool:
	var maximum := float(values.get("max_durability", max_durability))
	var threshold := float(values.get("impact_threshold", impact_threshold))
	var rate := float(values.get("damage_per_speed", damage_per_speed))
	if not is_finite(maximum) or not is_finite(threshold) or not is_finite(rate):
		return false
	if maximum <= 0.0 or threshold < 0.0 or rate < 0.0:
		return false
	max_durability = maximum
	durability = clampf(durability, 0.0, maximum)
	impact_threshold = threshold
	damage_per_speed = rate
	return true


func apply_impact(relative_speed: float, damage_multiplier: float = 1.0) -> Dictionary:
	if not is_finite(relative_speed) or not is_finite(damage_multiplier):
		return {"valid": false, "damage": 0.0, "durability": durability, "disabled": is_disabled()}
	if relative_speed < 0.0 or damage_multiplier < 0.0:
		return {"valid": false, "damage": 0.0, "durability": durability, "disabled": is_disabled()}
	var excess_speed := maxf(0.0, relative_speed - impact_threshold)
	var damage := minf(durability, excess_speed * damage_per_speed * damage_multiplier)
	durability = maxf(0.0, durability - damage)
	return {"valid": true, "damage": damage, "durability": durability, "disabled": is_disabled()}


func repair(amount: float) -> float:
	if not is_finite(amount) or amount <= 0.0:
		return 0.0
	var before := durability
	durability = minf(max_durability, durability + amount)
	return durability - before


func snapshot() -> Dictionary:
	return {
		"durability": durability,
		"max_durability": max_durability,
		"impact_threshold": impact_threshold,
		"damage_per_speed": damage_per_speed
	}


func restore(snapshot_value: Variant) -> bool:
	if not snapshot_value is Dictionary:
		return false
	var maximum_value: Variant = snapshot_value.get("max_durability", null)
	var durability_value: Variant = snapshot_value.get("durability", null)
	var threshold_value: Variant = snapshot_value.get("impact_threshold", null)
	var rate_value: Variant = snapshot_value.get("damage_per_speed", null)
	for value in [maximum_value, durability_value, threshold_value, rate_value]:
		if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
			return false
	var maximum := float(maximum_value)
	var saved_durability := float(durability_value)
	var threshold := float(threshold_value)
	var rate := float(rate_value)
	if not is_finite(maximum) or not is_finite(saved_durability) or not is_finite(threshold) or not is_finite(rate):
		return false
	if maximum <= 0.0 or saved_durability < 0.0 or saved_durability > maximum or threshold < 0.0 or rate < 0.0:
		return false
	max_durability = maximum
	durability = saved_durability
	impact_threshold = threshold
	damage_per_speed = rate
	return true


func is_disabled() -> bool:
	return durability <= 0.0


func get_condition_ratio() -> float:
	return clampf(durability / max_durability, 0.0, 1.0)
