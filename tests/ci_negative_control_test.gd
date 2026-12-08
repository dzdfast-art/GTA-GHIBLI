extends SceneTree


func _initialize() -> void:
	push_error("CI_NEGATIVE_CONTROL: this failure is intentional and must be rejected by the leak-check runner.")
	quit(1)
