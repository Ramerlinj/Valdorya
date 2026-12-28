extends AnimatableBody3D

class_name PrototypeTrainMotion

## Moves the greybox train body as a physics-synchronized moving platform.

@export_range(0.0, 6.0, 0.1) var travel_speed: float = 1.2
@export var cab_collision_body: AnimatableBody3D


func _physics_process(delta: float) -> void:
	var movement_offset: Vector3 = Vector3.ZERO
	if travel_speed > 0.0:
		movement_offset = Vector3(0.0, 0.0, -travel_speed * delta)
		global_position += movement_offset

	if is_instance_valid(cab_collision_body):
		cab_collision_body.global_position += movement_offset
