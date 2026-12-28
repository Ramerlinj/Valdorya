extends Node3D

class_name PrototypeFreightTrain

## Drives the greybox cargo train through the station approach and releases its blocks.

signal freight_cleared

enum State {
	APPROACHING_STATION,
	DWELLING,
	CLEARED,
}

const OCCUPANT_ID: StringName = &"freight_train"
const FREIGHT_FRONT_EXTENT: float = 6.0
const FREIGHT_REAR_EXTENT: float = 11.0
const ORIENTATION_LOOKAHEAD: float = 0.5

@export var route_motion: PrototypeTrainMotion
@export var track_blocks_root: Node3D
@export_range(0.0, 1000.0, 0.1) var start_route_distance: float = 53.0
@export_range(0.0, 1000.0, 0.1) var exit_route_distance: float = 60.0
@export_range(0.1, 6.0, 0.1) var travel_speed: float = 0.8
@export_range(0.0, 60.0, 0.1) var station_dwell_seconds: float = 12.0

var _state: State = State.APPROACHING_STATION
var _route_distance: float = 0.0
var _dwell_remaining: float = 0.0
var _track_blocks: Array[PrototypeTrackBlock] = []


func _ready() -> void:
	if not is_instance_valid(route_motion) or not route_motion.has_route():
		_disable_for_invalid_setup(
			"PrototypeFreightTrain requires a train controller with a valid route."
		)
		return
	if not is_instance_valid(track_blocks_root):
		_disable_for_invalid_setup("PrototypeFreightTrain requires a track block root.")
		return
	if (
		exit_route_distance <= start_route_distance
		or exit_route_distance > route_motion.get_route_length()
	):
		_disable_for_invalid_setup("PrototypeFreightTrain route distances are invalid.")
		return

	for child: Node in track_blocks_root.get_children():
		if child is PrototypeTrackBlock:
			_track_blocks.append(child as PrototypeTrackBlock)
	if _track_blocks.is_empty():
		_disable_for_invalid_setup("PrototypeFreightTrain requires at least one track block.")
		return

	_route_distance = start_route_distance
	_update_train_transform()
	_update_block_occupancy()


func _disable_for_invalid_setup(error_message: String) -> void:
	push_error(error_message)
	visible = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _state == State.APPROACHING_STATION:
		_route_distance = move_toward(
			_route_distance,
			exit_route_distance,
			travel_speed * delta
		)
		_update_train_transform()
		_update_block_occupancy()
		if _route_distance >= exit_route_distance:
			_state = State.DWELLING
			_dwell_remaining = station_dwell_seconds
	elif _state == State.DWELLING:
		_dwell_remaining = maxf(_dwell_remaining - delta, 0.0)
		if is_zero_approx(_dwell_remaining):
			_clear_route()

	if _state != State.CLEARED:
		_check_player_train_collision()


func _update_train_transform() -> void:
	global_position = route_motion.get_route_position_at_distance(_route_distance)
	var look_distance: float = minf(
		_route_distance + ORIENTATION_LOOKAHEAD,
		route_motion.get_route_length()
	)
	var direction: Vector3 = (
		route_motion.get_route_position_at_distance(look_distance) - global_position
	)
	if direction.length_squared() > 0.0001:
		look_at(global_position + direction.normalized(), Vector3.UP)


func _update_block_occupancy() -> void:
	var train_front_distance: float = _route_distance + FREIGHT_FRONT_EXTENT
	var train_rear_distance: float = _route_distance - FREIGHT_REAR_EXTENT
	for track_block: PrototypeTrackBlock in _track_blocks:
		track_block.update_occupancy(
			train_front_distance,
			train_rear_distance,
			OCCUPANT_ID
		)


func _check_player_train_collision() -> void:
	if not is_instance_valid(route_motion):
		return

	var freight_rear_distance: float = _route_distance - FREIGHT_REAR_EXTENT
	if route_motion.get_front_route_distance() >= freight_rear_distance:
		route_motion.handle_freight_collision(freight_rear_distance)


func _clear_route() -> void:
	for track_block: PrototypeTrackBlock in _track_blocks:
		track_block.set_occupant_present(OCCUPANT_ID, false)
	if is_instance_valid(route_motion):
		route_motion.release_freight_collision_wait()
	_state = State.CLEARED
	visible = false
	set_physics_process(false)
	freight_cleared.emit()


## Reports whether the freight train still occupies or is approaching the route.
func is_active() -> bool:
	return _state != State.CLEARED
