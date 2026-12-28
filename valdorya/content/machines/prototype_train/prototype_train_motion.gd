extends AnimatableBody3D

class_name PrototypeTrainMotion

## Moves the greybox train body as a physics-synchronized moving platform.

signal travel_speed_changed(speed: float)
signal route_status_changed(status: String)
signal station_arrived(station_name: String)
signal freight_collision_occurred(component_name: String, remaining_integrity: float)

const MAX_TRAVEL_SPEED: float = 6.0
const THROTTLE_STEP: float = 0.6
const ACCELERATION_RATE: float = 0.8
const SERVICE_BRAKE_RATE: float = 2.4
const STATION_APPROACH_MARGIN: float = 0.1
const ROUTE_POINT_REACHED_DISTANCE: float = 0.1
const TRAIN_FRONT_EXTENT: float = 24.0
const TRAIN_REAR_EXTENT: float = 8.0
const OCCUPANT_ID: StringName = &"player_train"
const FREIGHT_COLLISION_DAMAGE: float = 65.0

@export_range(0.0, 6.0, 0.1) var travel_speed: float = 1.2
@export var cab_collision_body: AnimatableBody3D
@export var route_root: Node3D
@export var track_blocks_root: Node3D
@export var control_panel_label: Label3D
@export var damageable_component: PrototypeTrainDamageableComponent

var _target_speed: float = 1.2
var _speed_control_enabled: bool = false
var _route_points: Array[Marker3D] = []
var _track_blocks: Array[PrototypeTrackBlock] = []
var _route_point_index: int = 0
var _route_distance_travelled: float = 0.0
var _at_station: bool = false
var _route_status: String = ""
var _waiting_for_freight_clear: bool = false


func _ready() -> void:
	_target_speed = travel_speed
	if is_instance_valid(track_blocks_root):
		for child: Node in track_blocks_root.get_children():
			if child is PrototypeTrackBlock:
				_track_blocks.append(child as PrototypeTrackBlock)
	_track_blocks.sort_custom(Callable(self, "_compare_track_blocks_by_start_distance"))

	if not is_instance_valid(damageable_component):
		_disable_for_invalid_route(
			"PrototypeTrainMotion requires a damageable component for freight collisions."
		)
		return
	damageable_component.integrity_changed.connect(_on_damageable_integrity_changed)

	if not is_instance_valid(route_root):
		_disable_for_invalid_route(
			"PrototypeTrainMotion requires a route root with Marker3D route points."
		)
		return

	for child: Node in route_root.get_children():
		if child is Marker3D:
			_route_points.append(child as Marker3D)

	if _route_points.is_empty():
		_disable_for_invalid_route("PrototypeTrainMotion route root has no Marker3D route points.")
		return

	_set_route_status(_get_route_status())
	_update_track_block_occupancy(false)


func _compare_track_blocks_by_start_distance(
	first_block: PrototypeTrackBlock,
	second_block: PrototypeTrackBlock
) -> bool:
	return first_block.start_route_distance < second_block.start_route_distance


func _disable_for_invalid_route(error_message: String) -> void:
	push_error(error_message)
	travel_speed = 0.0
	_target_speed = 0.0
	_speed_control_enabled = true
	_set_route_status("Ruta no disponible")
	_update_track_block_occupancy(false)
	_update_control_panel()
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_update_route_stop_speed_limit()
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
			_update_control_panel()

	var movement_offset: Vector3 = Vector3.ZERO
	if travel_speed > 0.0 and _route_point_index < _route_points.size():
		var route_point: Marker3D = _route_points[_route_point_index]
		var offset_to_route_point: Vector3 = route_point.global_position - global_position
		var remaining_distance: float = offset_to_route_point.length()
		if remaining_distance > ROUTE_POINT_REACHED_DISTANCE:
			var movement_distance: float = minf(travel_speed * delta, remaining_distance)
			movement_offset = offset_to_route_point.normalized() * movement_distance
		global_position += movement_offset

	if is_instance_valid(cab_collision_body):
		cab_collision_body.global_position += movement_offset
	_route_distance_travelled += movement_offset.length()
	_advance_route_point_if_reached()
	_update_track_block_occupancy()


func _update_track_block_occupancy(play_alerts: bool = true) -> void:
	var train_front_distance: float = _route_distance_travelled + TRAIN_FRONT_EXTENT
	var train_rear_distance: float = _route_distance_travelled - TRAIN_REAR_EXTENT
	for track_block: PrototypeTrackBlock in _track_blocks:
		track_block.update_occupancy(
			train_front_distance,
			train_rear_distance,
			OCCUPANT_ID
		)

	for block_index: int in range(_track_blocks.size()):
		var next_block_occupied: bool = false
		if block_index + 1 < _track_blocks.size():
			next_block_occupied = _track_blocks[block_index + 1].is_occupied
		_track_blocks[block_index].update_signal_aspect(
			next_block_occupied,
			play_alerts
		)


## Stops at the freight train's rear and damages the front coupling.
func handle_freight_collision(freight_rear_route_distance: float) -> void:
	if _waiting_for_freight_clear:
		return

	var contact_route_distance: float = maxf(
		freight_rear_route_distance - TRAIN_FRONT_EXTENT,
		0.0
	)
	var contact_position: Vector3 = get_route_position_at_distance(contact_route_distance)
	global_position = contact_position
	if is_instance_valid(cab_collision_body):
		cab_collision_body.global_position = contact_position
	_route_distance_travelled = contact_route_distance

	travel_speed = 0.0
	_target_speed = 0.0
	_speed_control_enabled = true
	_waiting_for_freight_clear = true
	damageable_component.apply_damage(FREIGHT_COLLISION_DAMAGE)
	_set_route_status(
		"Colisión: %s dañado" % damageable_component.component_display_name.to_lower()
	)
	_update_track_block_occupancy()
	travel_speed_changed.emit(travel_speed)
	freight_collision_occurred.emit(
		damageable_component.component_display_name,
		damageable_component.current_integrity
	)


## Allows the train to depart after the freight train releases the route.
func release_freight_collision_wait() -> void:
	if not _waiting_for_freight_clear:
		return

	_waiting_for_freight_clear = false
	_set_route_status(_get_route_status())
	_update_control_panel()


## Reports whether the train is held for the freight train to clear.
func is_waiting_for_freight_clear() -> bool:
	return _waiting_for_freight_clear


## Returns the route distance at the front of the player train.
func get_front_route_distance() -> float:
	return _route_distance_travelled + TRAIN_FRONT_EXTENT


func _on_damageable_integrity_changed(
	_current_integrity: float,
	_maximum_integrity: float
) -> void:
	_update_control_panel()


func _update_route_stop_speed_limit() -> void:
	if _route_point_index >= _route_points.size():
		return

	var distance_to_stop: float = 0.0
	var last_route_position: Vector3 = global_position
	var next_stop_found: bool = false
	for point_index: int in range(_route_point_index, _route_points.size()):
		var route_point: Marker3D = _route_points[point_index]
		distance_to_stop += last_route_position.distance_to(route_point.global_position)
		last_route_position = route_point.global_position
		if _is_route_stop(route_point, point_index):
			next_stop_found = true
			break

	if not next_stop_found:
		return

	var stopping_distance: float = maxf(distance_to_stop - STATION_APPROACH_MARGIN, 0.0)
	var safe_speed: float = sqrt(2.0 * SERVICE_BRAKE_RATE * stopping_distance)
	var requested_speed: float = _target_speed if _speed_control_enabled else travel_speed
	var projected_speed: float = maxf(travel_speed, requested_speed)
	if projected_speed <= safe_speed:
		return

	if not _speed_control_enabled:
		_target_speed = travel_speed
	_speed_control_enabled = true
	var capped_target_speed: float = minf(_target_speed, safe_speed)
	if not is_equal_approx(capped_target_speed, _target_speed):
		_target_speed = capped_target_speed
		_update_control_panel()


func _advance_route_point_if_reached() -> void:
	if _route_point_index >= _route_points.size():
		return

	var route_point: Marker3D = _route_points[_route_point_index]
	var distance_to_route_point: float = global_position.distance_to(route_point.global_position)
	if distance_to_route_point > ROUTE_POINT_REACHED_DISTANCE:
		return

	var reached_station: bool = route_point.is_in_group(&"train_station")
	var reached_route_stop: bool = _is_route_stop(route_point, _route_point_index)
	if reached_route_stop and travel_speed > 0.0:
		return

	_route_point_index += 1
	if reached_station:
		_at_station = true
		var station_name: String = _get_station_name(route_point)
		_set_route_status("En estación: %s" % station_name)
		station_arrived.emit(station_name)
	elif is_route_complete():
		_at_station = false
		_set_route_status("Fin del recorrido")
	elif not _at_station:
		_set_route_status(_get_route_status())


func _is_route_stop(route_point: Marker3D, point_index: int) -> bool:
	return (
		route_point.is_in_group(&"train_station")
		or point_index == _route_points.size() - 1
	)


func _get_station_name(route_point: Marker3D) -> String:
	return str(route_point.name).replace("Station_", "")


func _get_route_status() -> String:
	if _route_points.is_empty():
		return "Ruta no disponible"
	if _route_point_index >= _route_points.size():
		return "Fin del recorrido"

	for point_index: int in range(_route_point_index, _route_points.size()):
		var route_point: Marker3D = _route_points[point_index]
		if route_point.is_in_group(&"train_station"):
			return "Próxima estación: %s" % _get_station_name(route_point)

	return "En ruta"


func _set_route_status(status: String) -> void:
	if status == _route_status:
		return
	_route_status = status
	route_status_changed.emit(_route_status)
	_update_control_panel()


func _update_control_panel() -> void:
	if not is_instance_valid(control_panel_label):
		return

	var damage_status: String = ""
	if (
		is_instance_valid(damageable_component)
		and damageable_component.is_damaged()
	):
		damage_status = "\n" + damageable_component.get_status_text()

	var train_state: String = "MANTENIENDO"
	if is_zero_approx(travel_speed) and is_zero_approx(_target_speed):
		train_state = "PARADO"
	elif _target_speed > travel_speed:
		train_state = "ACELERANDO"
	elif _target_speed < travel_speed:
		train_state = "FRENANDO"

	var panel_route_status: String = _route_status
	if panel_route_status.begins_with("Próxima estación: "):
		panel_route_status = (
			"HACIA " + panel_route_status.trim_prefix("Próxima estación: ").to_upper()
		)
	elif panel_route_status.begins_with("En estación: "):
		panel_route_status = (
			"ESTACIÓN: " + panel_route_status.trim_prefix("En estación: ").to_upper()
		)
	else:
		panel_route_status = panel_route_status.to_upper()

	control_panel_label.text = (
		"ACTUAL: %.1f m/s\nOBJETIVO: %.1f m/s\nESTADO: %s\n%s%s"
		% [
			travel_speed,
			_target_speed,
			train_state,
			panel_route_status,
			damage_status
		]
	)


## Returns the current route or station status for HUD initialization.
func get_route_status() -> String:
	return _route_status


## Reports whether the train has a usable route.
func has_route() -> bool:
	return not _route_points.is_empty()


## Reports whether the train has reached the last route point.
func is_route_complete() -> bool:
	return has_route() and _route_point_index >= _route_points.size()


## Returns the total length of the route polyline.
func get_route_length() -> float:
	var route_length: float = 0.0
	for point_index: int in range(1, _route_points.size()):
		route_length += _route_points[point_index - 1].global_position.distance_to(
			_route_points[point_index].global_position
		)
	return route_length


## Returns the world position at a distance along the route polyline.
func get_route_position_at_distance(route_distance: float) -> Vector3:
	if _route_points.is_empty():
		return global_position

	var remaining_distance: float = maxf(route_distance, 0.0)
	var previous_position: Vector3 = _route_points[0].global_position
	for point_index: int in range(1, _route_points.size()):
		var next_position: Vector3 = _route_points[point_index].global_position
		var segment_length: float = previous_position.distance_to(next_position)
		if segment_length <= 0.001:
			previous_position = next_position
			continue
		if remaining_distance <= segment_length:
			return previous_position.lerp(
				next_position,
				remaining_distance / segment_length
			)
		remaining_distance -= segment_length
		previous_position = next_position

	return _route_points.back().global_position


## Raises the requested speed by one throttle notch.
func increase_target_speed() -> void:
	if not has_route() or is_route_complete() or _waiting_for_freight_clear:
		return
	if not _speed_control_enabled or _target_speed < travel_speed:
		_target_speed = travel_speed
	_speed_control_enabled = true
	_target_speed = minf(_target_speed + THROTTLE_STEP, MAX_TRAVEL_SPEED)
	if _at_station:
		_at_station = false
		_set_route_status(_get_route_status())
	_update_control_panel()


## Requests a service stop using the train's normal braking rate.
func apply_service_brake() -> void:
	_speed_control_enabled = true
	_target_speed = 0.0
	_update_control_panel()
