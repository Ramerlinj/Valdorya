extends Node3D

class_name PrototypePassengerService

## Coordinates deterministic blockout passengers boarding and alighting at one station stop.

const DOOR_PLATFORM_OFFSET: Vector3 = Vector3(-2.15, 0.0, 1.4)
const PHASE_SPLIT: float = 0.5
const DOOR_PASSABLE_PROGRESS: float = 0.5
const TRAIN_MOVING_SPEED: float = 0.05
const STATION_STATUS_PREFIX: String = "En estación: "

@export var train_motion: PrototypeTrainMotion
@export var train_doors: PrototypeTrainDoors
@export var station_platform: Node3D
@export var station_name: String = "Pinoazul"

var _passengers: Array[PrototypePassenger] = []
var _sequence_started: bool = false
var _sequence_time: float = 0.0
var _platform_landing_world: Vector3 = Vector3.ZERO
var _door_train_local: Vector3 = Vector3.ZERO


func _ready() -> void:
	if (
		not is_instance_valid(train_motion)
		or not is_instance_valid(train_doors)
		or not is_instance_valid(station_platform)
	):
		push_error("PrototypePassengerService requires train motion, doors, and a station platform.")
		set_physics_process(false)
		return

	for child: Node in get_children():
		if child is PrototypePassenger:
			_passengers.append(child as PrototypePassenger)

	if _passengers.is_empty():
		push_error("PrototypePassengerService requires at least one passenger child.")
		set_physics_process(false)
		return

	if not train_motion.checkpoint_restored.is_connected(_on_checkpoint_restored):
		train_motion.checkpoint_restored.connect(_on_checkpoint_restored)

	reset_for_checkpoint()


func _physics_process(delta: float) -> void:
	var train_moving: bool = absf(train_motion.travel_speed) > TRAIN_MOVING_SPEED
	var at_service_station: bool = (
		train_motion.is_at_station()
		and train_motion.get_route_status() == STATION_STATUS_PREFIX + station_name
		and train_doors.is_station_service_active()
	)
	if (
		not _sequence_started
		and not train_moving
		and at_service_station
		and _is_doorway_passable()
	):
		_begin_service()

	if _sequence_started and at_service_station and _is_doorway_passable():
		_sequence_time += delta

	for passenger: PrototypePassenger in _passengers:
		_update_passenger(passenger, delta, train_moving, at_service_station)


func _begin_service() -> void:
	_sequence_started = true
	_sequence_time = 0.0
	_platform_landing_world = station_platform.to_global(DOOR_PLATFORM_OFFSET)
	_door_train_local = train_motion.to_local(_platform_landing_world)


func _update_passenger(
	passenger: PrototypePassenger,
	delta: float,
	train_moving: bool,
	at_service_station: bool
) -> void:
	match passenger.state:
		PrototypePassenger.State.WAITING_ON_PLATFORM:
			passenger.set_walking(false, 0.0)
			_place_on_platform(passenger)
			if (
				_sequence_started
				and passenger.boards_at_station
				and _sequence_time >= passenger.board_delay
				and at_service_station
				and _is_doorway_passable()
				and not train_moving
			):
				passenger.state = PrototypePassenger.State.BOARDING
				passenger.transfer_progress = 0.0
		PrototypePassenger.State.ON_PLATFORM:
			passenger.set_walking(false, 0.0)
			_place_on_platform(passenger)
		PrototypePassenger.State.ON_BOARD:
			passenger.set_walking(false, 0.0)
			_place_on_board(passenger)
			if (
				_sequence_started
				and passenger.alights_at_station
				and _sequence_time >= passenger.alight_delay
				and at_service_station
				and _is_doorway_passable()
				and not train_moving
			):
				passenger.state = PrototypePassenger.State.ALIGHTING
				passenger.transfer_progress = 0.0
		PrototypePassenger.State.BOARDING:
			if not _is_doorway_passable():
				_resolve_interrupted_transfer(passenger, true)
				return
			if train_moving and passenger.transfer_progress < PHASE_SPLIT:
				_abort_transfer(passenger, PrototypePassenger.State.WAITING_ON_PLATFORM)
				return
			_advance_transfer(passenger, delta, true)
		PrototypePassenger.State.ALIGHTING:
			if not _is_doorway_passable():
				_resolve_interrupted_transfer(passenger, false)
				return
			if train_moving and passenger.transfer_progress < PHASE_SPLIT:
				_abort_transfer(passenger, PrototypePassenger.State.ON_BOARD)
				return
			_advance_transfer(passenger, delta, false)


func _is_doorway_passable() -> bool:
	return (
		train_doors.are_doors_open()
		and train_doors.get_open_progress() >= DOOR_PASSABLE_PROGRESS
	)


func _resolve_interrupted_transfer(passenger: PrototypePassenger, is_boarding: bool) -> void:
	if passenger.transfer_progress < PHASE_SPLIT:
		_abort_transfer(
			passenger,
			(
				PrototypePassenger.State.WAITING_ON_PLATFORM
				if is_boarding
				else PrototypePassenger.State.ON_BOARD
			)
		)
		return
	_finish_transfer(passenger, is_boarding)


func _advance_transfer(
	passenger: PrototypePassenger,
	delta: float,
	is_boarding: bool
) -> void:
	var previous_position: Vector3 = passenger.global_position
	passenger.transfer_progress = minf(
		passenger.transfer_progress + delta / maxf(passenger.transfer_duration, 0.01),
		1.0
	)
	var next_position: Vector3 = (
		_get_boarding_position(passenger, passenger.transfer_progress)
		if is_boarding
		else _get_alighting_position(passenger, passenger.transfer_progress)
	)
	passenger.global_position = next_position
	_face_movement(passenger, next_position - previous_position)
	passenger.set_walking(true, passenger.transfer_progress * TAU * 2.0)

	if passenger.transfer_progress < 1.0:
		return

	_finish_transfer(passenger, is_boarding)


func _finish_transfer(passenger: PrototypePassenger, is_boarding: bool) -> void:
	passenger.transfer_progress = 0.0
	passenger.set_walking(false, 0.0)
	if is_boarding:
		passenger.state = PrototypePassenger.State.ON_BOARD
		_place_on_board(passenger)
	else:
		passenger.state = PrototypePassenger.State.ON_PLATFORM
		_place_on_platform(passenger)


func _abort_transfer(passenger: PrototypePassenger, fallback_state: PrototypePassenger.State) -> void:
	passenger.state = fallback_state
	passenger.transfer_progress = 0.0
	passenger.set_walking(false, 0.0)
	if fallback_state == PrototypePassenger.State.ON_BOARD:
		_place_on_board(passenger)
	else:
		_place_on_platform(passenger)


func _get_boarding_position(passenger: PrototypePassenger, progress: float) -> Vector3:
	if progress <= PHASE_SPLIT:
		var platform_progress: float = smoothstep(0.0, 1.0, progress / PHASE_SPLIT)
		return station_platform.to_global(passenger.platform_spot).lerp(
			_platform_landing_world,
			platform_progress
		)

	var train_progress: float = smoothstep(
		0.0,
		1.0,
		(progress - PHASE_SPLIT) / (1.0 - PHASE_SPLIT)
	)
	return train_motion.to_global(
		_door_train_local.lerp(passenger.wagon_spot, train_progress)
	)


func _get_alighting_position(passenger: PrototypePassenger, progress: float) -> Vector3:
	if progress <= PHASE_SPLIT:
		var train_progress: float = smoothstep(0.0, 1.0, progress / PHASE_SPLIT)
		return train_motion.to_global(
			passenger.wagon_spot.lerp(_door_train_local, train_progress)
		)

	var platform_progress: float = smoothstep(
		0.0,
		1.0,
		(progress - PHASE_SPLIT) / (1.0 - PHASE_SPLIT)
	)
	return _platform_landing_world.lerp(
		station_platform.to_global(passenger.platform_spot),
		platform_progress
	)


func _place_on_platform(passenger: PrototypePassenger) -> void:
	passenger.global_position = station_platform.to_global(passenger.platform_spot)


func _place_on_board(passenger: PrototypePassenger) -> void:
	passenger.global_position = train_motion.to_global(passenger.wagon_spot)


func _face_movement(passenger: PrototypePassenger, movement: Vector3) -> void:
	if Vector2(movement.x, movement.z).length_squared() <= 0.000001:
		return
	passenger.rotation.y = atan2(-movement.x, -movement.z)


func _on_checkpoint_restored(_station_name: String) -> void:
	reset_for_checkpoint()


## Restores every passenger to the configuration defined for the start of the run.
func reset_for_checkpoint() -> void:
	_sequence_started = false
	_sequence_time = 0.0
	for passenger: PrototypePassenger in _passengers:
		passenger.transfer_progress = 0.0
		passenger.set_walking(false, 0.0)
		if passenger.starts_on_board:
			passenger.state = PrototypePassenger.State.ON_BOARD
			_place_on_board(passenger)
		elif passenger.boards_at_station:
			passenger.state = PrototypePassenger.State.WAITING_ON_PLATFORM
			_place_on_platform(passenger)
		else:
			passenger.state = PrototypePassenger.State.ON_PLATFORM
			_place_on_platform(passenger)


## Reports whether the station passenger transfer sequence has started.
func is_service_started() -> bool:
	return _sequence_started


## Reports whether every configured boarding/alighting transfer has completed.
func is_service_complete() -> bool:
	if not _sequence_started:
		return false
	for passenger: PrototypePassenger in _passengers:
		match passenger.state:
			PrototypePassenger.State.WAITING_ON_PLATFORM:
				if passenger.boards_at_station:
					return false
			PrototypePassenger.State.ON_BOARD:
				if passenger.alights_at_station:
					return false
			PrototypePassenger.State.BOARDING, PrototypePassenger.State.ALIGHTING:
				return false
			PrototypePassenger.State.ON_PLATFORM:
				pass
	return true


## Reports whether any passenger is currently crossing between platform and wagon.
func is_transfer_in_progress() -> bool:
	for passenger: PrototypePassenger in _passengers:
		if (
			passenger.state == PrototypePassenger.State.BOARDING
			or passenger.state == PrototypePassenger.State.ALIGHTING
		):
			return true
	return false


## Counts passengers currently riding inside the train.
func get_on_board_count() -> int:
	var count: int = 0
	for passenger: PrototypePassenger in _passengers:
		if passenger.state == PrototypePassenger.State.ON_BOARD:
			count += 1
	return count


## Counts passengers still waiting on the platform to board.
func get_waiting_platform_count() -> int:
	var count: int = 0
	for passenger: PrototypePassenger in _passengers:
		if passenger.state == PrototypePassenger.State.WAITING_ON_PLATFORM:
			count += 1
	return count


## Counts passengers who alighted and remain on the platform.
func get_on_platform_after_alighting_count() -> int:
	var count: int = 0
	for passenger: PrototypePassenger in _passengers:
		if passenger.state == PrototypePassenger.State.ON_PLATFORM:
			count += 1
	return count


## Returns a passenger by its scene display name, or null when it does not exist.
func get_passenger_by_name(passenger_name: String) -> PrototypePassenger:
	for passenger: PrototypePassenger in _passengers:
		if passenger.display_name == passenger_name:
			return passenger
	return null
