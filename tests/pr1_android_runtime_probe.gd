extends Node

## Verification-only runtime telemetry. This script is attached as a temporary
## autoload only to the x86_64 emulator APK built by PR1 diagnostic CI.

var _elapsed: float = 0.0


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < 0.20:
		return
	_elapsed = 0.0

	var player := get_tree().get_first_node_in_group("player") as Node3D
	var camera := get_tree().get_first_node_in_group("third_person_cameras") as Node3D
	if player == null or camera == null:
		print("PR1_RUNTIME_METRIC|READY=0")
		return

	var position: Vector3 = player.global_position
	var rotation: Vector3 = camera.global_rotation
	print(
		"PR1_RUNTIME_METRIC|p=%.4f,%.4f,%.4f|yaw=%.6f|pitch=%.6f"
		% [position.x, position.y, position.z, rotation.y, rotation.x]
	)
