extends AnimatableBody3D

class_name PrototypeTrainMotion

## Moves the greybox train body as a physics-synchronized moving platform.

@export_range(0.0, 6.0, 0.1) var travel_speed: float = 1.2


func _physics_process(delta: float) -> void:
	if travel_speed <= 0.0:
		return

	global_position += Vector3(0.0, 0.0, -travel_speed * delta)
