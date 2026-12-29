extends Node3D

class_name PrototypeFreightTrain

## Drives the greybox cargo train through the station approach and releases its blocks.

signal freight_cleared

enum State {
	APPROACHING_SIDING_ENTRY,
	WAITING_FOR_PLAYER_PASS,
	CLEARED,
}

const OCCUPANT_ID: StringName = &"freight_train"
const FREIGHT_FRONT_EXTENT: float = 6.0
const FREIGHT_REAR_EXTENT: float = 11.0
const ORIENTATION_LOOKAHEAD: float = 0.5
const CHECKPOINT_ROUTE_DISTANCE_TOLERANCE: float = 0.2
const PASS_CLEARANCE_MARGIN: float = 2.0
const MINIMUM_PASSING_SIDING_OFFSET: float = 4.5

@export var route_motion: PrototypeTrainMotion
@export var track_blocks_root: Node3D
@export var siding_track_blocks_root: Node3D
@export_range(0.0, 1000.0, 0.1) var start_route_distance: float = 53.0
@export_range(0.0, 1000.0, 0.1) var siding_transition_start_route_distance: float = 56.0
@export_range(0.0, 1000.0, 0.1) var siding_entry_route_distance: float = 60.0
@export_range(0.1, 6.0, 0.1) var travel_speed: float = 0.8
@export_range(0.0, 12.0, 0.1) var passing_siding_lateral_offset: float = 5.0
@export_range(-1.0, 1.0, 0.01) var track_vertical_offset: float = -0.44

var _state: State = State.APPROACHING_SIDING_ENTRY
var _route_distance: float = 0.0
var _track_blocks: Array[PrototypeTrackBlock] = []
var _siding_track_blocks: Array[PrototypeTrackBlock] = []


func _ready() -> void:
	if not is_instance_valid(route_motion) or not route_motion.has_route():
		_disable_for_invalid_setup(
			"PrototypeFreightTrain requires a train controller with a valid route."
		)
		return
	if not is_instance_valid(track_blocks_root):
		_disable_for_invalid_setup("PrototypeFreightTrain requires mainline track blocks.")
		return
	if not is_instance_valid(siding_track_blocks_root):
		_disable_for_invalid_setup("PrototypeFreightTrain requires passing-siding track blocks.")
		return
	if (
		not is_finite(start_route_distance)
		or not is_finite(siding_transition_start_route_distance)
		or not is_finite(siding_entry_route_distance)
		or not is_finite(travel_speed)
		or not is_finite(passing_siding_lateral_offset)
		or start_route_distance < 0.0
		or siding_transition_start_route_distance < start_route_distance
		or siding_transition_start_route_distance >= siding_entry_route_distance
		or siding_entry_route_distance <= start_route_distance
		or siding_entry_route_distance > route_motion.get_route_length()
		or travel_speed <= 0.0
		or passing_siding_lateral_offset < MINIMUM_PASSING_SIDING_OFFSET
	):
		_disable_for_invalid_setup("PrototypeFreightTrain passing-siding setup is invalid.")
		return

	for child: Node in track_blocks_root.get_children():
		if child is PrototypeTrackBlock:
			_track_blocks.append(child as PrototypeTrackBlock)
	if _track_blocks.is_empty():
		_disable_for_invalid_setup("PrototypeFreightTrain requires mainline track blocks.")
		return
	for child: Node in siding_track_blocks_root.get_children():
		if child is PrototypeTrackBlock:
			_siding_track_blocks.append(child as PrototypeTrackBlock)
	if _siding_track_blocks.is_empty():
		_disable_for_invalid_setup("PrototypeFreightTrain requires passing-siding blocks.")
		return

	_track_blocks.sort_custom(Callable(self, "_compare_blocks_by_start_distance"))
	_siding_track_blocks.sort_custom(Callable(self, "_compare_blocks_by_start_distance"))
	_route_distance = start_route_distance
	_update_train_transform()
	_update_block_occupancy(false)


func _compare_blocks_by_start_distance(
	first_block: PrototypeTrackBlock,
	second_block: PrototypeTrackBlock
) -> bool:
	return first_block.start_route_distance < second_block.start_route_distance


func _disable_for_invalid_setup(error_message: String) -> void:
	push_error(error_message)
	visible = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _state == State.APPROACHING_SIDING_ENTRY:
		_route_distance = move_toward(
			_route_distance,
			siding_entry_route_distance,
			travel_speed * delta
		)
		_update_train_transform()
		_update_block_occupancy()
		_check_player_train_collision()
		if _route_distance >= siding_entry_route_distance:
			_state = State.WAITING_FOR_PLAYER_PASS
			_update_train_transform()
			_update_block_occupancy()
			if is_instance_valid(route_motion):
				route_motion.release_freight_collision_wait()
	elif _state == State.WAITING_FOR_PLAYER_PASS:
		if _has_player_cleared_freight():
			_clear_route()
		else:
			_update_block_occupancy()


func _update_train_transform() -> void:
	var route_distance: float = clampf(
		_route_distance,
		0.0,
		route_motion.get_route_length()
	)
	var train_position: Vector3 = _get_siding_track_position(route_distance)
	var look_distance: float = minf(
		route_distance + ORIENTATION_LOOKAHEAD,
		route_motion.get_route_length()
	)
	var direction: Vector3 = _get_siding_track_position(look_distance) - train_position
	if direction.length_squared() <= 0.0001 and route_distance > ORIENTATION_LOOKAHEAD:
		var look_behind_distance: float = route_distance - ORIENTATION_LOOKAHEAD
		direction = train_position - _get_siding_track_position(look_behind_distance)
	global_position = train_position
	if direction.length_squared() > 0.0001:
		look_at(global_position + direction.normalized(), Vector3.UP)


func _get_siding_track_position(route_distance: float) -> Vector3:
	var clamped_route_distance: float = clampf(
		route_distance,
		0.0,
		route_motion.get_route_length()
	)
	var route_position: Vector3 = route_motion.get_route_position_at_distance(
		clamped_route_distance
	)
	var look_distance: float = minf(
		clamped_route_distance + ORIENTATION_LOOKAHEAD,
		route_motion.get_route_length()
	)
	var direction: Vector3 = (
		route_motion.get_route_position_at_distance(look_distance) - route_position
	)
	if (
		direction.length_squared() <= 0.0001
		and clamped_route_distance > ORIENTATION_LOOKAHEAD
	):
		var look_behind_distance: float = clamped_route_distance - ORIENTATION_LOOKAHEAD
		direction = route_position - route_motion.get_route_position_at_distance(
			look_behind_distance
		)

	var lateral_progress: float = smoothstep(
		siding_transition_start_route_distance,
		siding_entry_route_distance,
		clamped_route_distance
	)
	var side_direction: Vector3 = direction.cross(Vector3.UP).normalized()
	return (
		route_position
		+ side_direction * passing_siding_lateral_offset * lateral_progress
		+ Vector3(0.0, track_vertical_offset, 0.0)
	)


func _update_block_occupancy(play_alerts: bool = true) -> void:
	var train_front_distance: float = _route_distance + FREIGHT_FRONT_EXTENT
	var train_rear_distance: float = _route_distance - FREIGHT_REAR_EXTENT
	if _state == State.APPROACHING_SIDING_ENTRY:
		for track_block: PrototypeTrackBlock in _track_blocks:
			track_block.update_occupancy(
				train_front_distance,
				train_rear_distance,
				OCCUPANT_ID
			)
		for track_block: PrototypeTrackBlock in _siding_track_blocks:
			if train_front_distance >= siding_transition_start_route_distance:
				track_block.update_occupancy(
					train_front_distance,
					train_rear_distance,
					OCCUPANT_ID
				)
			else:
				track_block.set_occupant_present(OCCUPANT_ID, false)
	else:
		for track_block: PrototypeTrackBlock in _track_blocks:
			track_block.set_occupant_present(OCCUPANT_ID, false)
		for track_block: PrototypeTrackBlock in _siding_track_blocks:
			track_block.update_occupancy(
				train_front_distance,
				train_rear_distance,
				OCCUPANT_ID
			)

	_update_signal_aspects(_track_blocks, play_alerts)
	_update_signal_aspects(_siding_track_blocks, play_alerts)


func _update_signal_aspects(
	track_blocks: Array[PrototypeTrackBlock],
	play_alerts: bool = true
) -> void:
	for block_index: int in range(track_blocks.size()):
		var next_block_occupied: bool = false
		if block_index + 1 < track_blocks.size():
			next_block_occupied = track_blocks[block_index + 1].is_occupied
		track_blocks[block_index].update_signal_aspect(
			next_block_occupied,
			play_alerts
		)


func _check_player_train_collision() -> void:
	if not is_instance_valid(route_motion):
		return
	if _state != State.APPROACHING_SIDING_ENTRY:
		return
	if (
		_get_lateral_offset_at_route_distance(_route_distance)
		>= MINIMUM_PASSING_SIDING_OFFSET
	):
		return

	var freight_rear_distance: float = _route_distance - FREIGHT_REAR_EXTENT
	if route_motion.get_front_route_distance() >= freight_rear_distance:
		route_motion.handle_freight_collision(freight_rear_distance)


func _has_player_cleared_freight() -> bool:
	if not is_instance_valid(route_motion):
		return false

	return route_motion.has_train_tail_cleared_route_distance(
		_route_distance + FREIGHT_FRONT_EXTENT,
		PASS_CLEARANCE_MARGIN
	)


func _get_lateral_offset_at_route_distance(route_distance: float) -> float:
	var lateral_progress: float = smoothstep(
		siding_transition_start_route_distance,
		siding_entry_route_distance,
		route_distance
	)
	return passing_siding_lateral_offset * lateral_progress


func _clear_route(emit_cleared_signal: bool = true) -> void:
	for track_block: PrototypeTrackBlock in _track_blocks:
		track_block.set_occupant_present(OCCUPANT_ID, false)
	for track_block: PrototypeTrackBlock in _siding_track_blocks:
		track_block.set_occupant_present(OCCUPANT_ID, false)
	_update_signal_aspects(_track_blocks, false)
	_update_signal_aspects(_siding_track_blocks, false)
	if is_instance_valid(route_motion):
		route_motion.release_freight_collision_wait()
	_state = State.CLEARED
	visible = false
	set_physics_process(false)
	if emit_cleared_signal:
		freight_cleared.emit()


## Reports whether this freight route can be restored safely for a checkpoint distance.
func can_restore_for_checkpoint(checkpoint_route_distance: float) -> bool:
	if (
		not is_instance_valid(route_motion)
		or _track_blocks.is_empty()
		or _siding_track_blocks.is_empty()
		or not is_finite(checkpoint_route_distance)
		or checkpoint_route_distance < 0.0
		or checkpoint_route_distance > route_motion.get_route_length()
		or not is_finite(start_route_distance)
		or not is_finite(siding_transition_start_route_distance)
		or not is_finite(siding_entry_route_distance)
		or not is_finite(travel_speed)
		or not is_finite(passing_siding_lateral_offset)
		or start_route_distance < 0.0
		or siding_transition_start_route_distance < start_route_distance
		or siding_transition_start_route_distance >= siding_entry_route_distance
		or siding_entry_route_distance <= start_route_distance
		or siding_entry_route_distance > route_motion.get_route_length()
		or travel_speed <= 0.0
		or passing_siding_lateral_offset < MINIMUM_PASSING_SIDING_OFFSET
	):
		return false

	return (
		checkpoint_route_distance < start_route_distance
		or checkpoint_route_distance
			>= siding_entry_route_distance - CHECKPOINT_ROUTE_DISTANCE_TOLERANCE
	)


## Restores the freight approach or parked state appropriate for a checkpoint distance.
func restore_for_checkpoint(checkpoint_route_distance: float) -> bool:
	if not can_restore_for_checkpoint(checkpoint_route_distance):
		return false

	if checkpoint_route_distance < start_route_distance:
		_state = State.APPROACHING_SIDING_ENTRY
		_route_distance = start_route_distance
		visible = true
		_update_train_transform()
		_update_block_occupancy(false)
		set_physics_process(true)
		return true

	var clearance_threshold: float = (
		siding_entry_route_distance
		+ FREIGHT_FRONT_EXTENT
		+ PASS_CLEARANCE_MARGIN
	)
	if (
		checkpoint_route_distance - route_motion.TRAIN_REAR_EXTENT
		> clearance_threshold + CHECKPOINT_ROUTE_DISTANCE_TOLERANCE
	):
		_clear_route(false)
		return true

	_state = State.WAITING_FOR_PLAYER_PASS
	_route_distance = siding_entry_route_distance
	visible = true
	_update_train_transform()
	_update_block_occupancy(false)
	set_physics_process(true)
	return true


## Reports whether the freight train still occupies or is approaching the route.
func is_active() -> bool:
	return _state != State.CLEARED
