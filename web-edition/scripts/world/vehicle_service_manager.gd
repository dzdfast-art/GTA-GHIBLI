extends RefCounted
class_name GhibliVehicleServiceManager

var cost_per_durability: float = 2.0


func quote_repair(vehicle: Variant, wallet: int) -> Dictionary:
	if wallet < 0 or not is_finite(cost_per_durability) or cost_per_durability <= 0.0:
		return {"ok": false, "reason": "invalid_transaction", "wallet": wallet}
	if vehicle == null or not is_instance_valid(vehicle):
		return {"ok": false, "reason": "unsupported_vehicle", "wallet": wallet}
	if not vehicle.has_method("get_damage_snapshot") or not vehicle.has_method("repair_to_full"):
		return {"ok": false, "reason": "unsupported_vehicle", "wallet": wallet}
	var damage: Variant = vehicle.call("get_damage_snapshot")
	if not damage is Dictionary:
		return {"ok": false, "reason": "invalid_vehicle_state", "wallet": wallet}
	var maximum := float(damage.get("max_durability", 0.0))
	var durability := float(damage.get("durability", -1.0))
	if not is_finite(maximum) or not is_finite(durability) or maximum <= 0.0 or durability < 0.0 or durability > maximum:
		return {"ok": false, "reason": "invalid_vehicle_state", "wallet": wallet}
	var missing := maximum - durability
	if missing <= 0.001:
		return {"ok": false, "reason": "no_repair_needed", "wallet": wallet, "cost": 0}
	var cost := ceili(missing * cost_per_durability)
	if wallet < cost:
		return {"ok": false, "reason": "insufficient_funds", "wallet": wallet, "cost": cost, "missing": missing}
	return {
		"ok": true,
		"reason": "ready",
		"wallet": wallet,
		"wallet_after": wallet - cost,
		"cost": cost,
		"missing": missing
	}


func repair_vehicle(vehicle: Variant, wallet: int) -> Dictionary:
	var quote: Dictionary = quote_repair(vehicle, wallet)
	if not bool(quote.get("ok", false)):
		return quote
	var previous_damage: Dictionary = vehicle.call("get_damage_snapshot")
	var restored := float(vehicle.call("repair_to_full"))
	if not is_finite(restored) or restored <= 0.0:
		return {"ok": false, "reason": "no_repair_needed", "wallet": wallet, "cost": 0}
	return {
		"ok": true,
		"reason": "repaired",
		"wallet": wallet,
		"wallet_after": int(quote.get("wallet_after", wallet)),
		"cost": int(quote.get("cost", 0)),
		"restored": restored,
		"previous_damage": previous_damage
	}
