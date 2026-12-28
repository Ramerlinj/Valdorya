extends AnimatableBody3D

class_name PrototypeTrainMotion

## Moves the greybox train body as a physics-synchronized moving platform.

signal travel_speed_changed(speed: float)

const MAX_TRAVEL_SPEED: float = 6.0
const THROTTLE_STEP: float = 0.6
const ACCELERATION_RATE: float = 0.8
const SERVICE_BRAKE_RATE: float = 2.4

@export_range(0.0, 6.0, 0.1) var travel_speed: float = 1.2
@export var cab_collision_body: AnimatableBody3D

var _target_speed: float = 1.2
var _speed_control_enabled: bool = false


func _ready() -> void:
	_target_speed = travel_speed


func _physics_process(delta: float) -> void:
	if _speed_control_enabled:
		var previous_speed: float = travel_speed
		var speed_change_rate: float = (
			SERVICE_BRAKE_RATE if _target_speed < travel_speed else ACCELERATION_RATE
		)
		travel_speed = move_toward(
			travel_speed,
			_target_speed,
			speed_change_rate * delta
		)
		if not is_equal_approx(previous_speed, travel_speed):
			travel_speed_changed.emit(travel_speed)

	var movement_offset: Vector3 = Vector3.ZERO
	if travel_speed > 0.0:
		movement_offset = Vector3(0.0, 0.0, -travel_speed * delta)
		global_position += movement_offset

	if is_instance_valid(cab_collision_body):
		cab_collision_body.global_position += movement_offset


## Raises the requested speed by one throttle notch.
func increase_target_speed() -> void:
	if not _speed_control_enabled or _target_speed < travel_speed:
		_target_speed = travel_speed
	_speed_control_enabled = true
	_target_speed = minf(_target_speed + THROTTLE_STEP, MAX_TRAVEL_SPEED)


## Requests a service stop using the train's normal braking rate.
func apply_service_brake() -> void:
	_speed_control_enabled = true
	_target_speed = 0.0
