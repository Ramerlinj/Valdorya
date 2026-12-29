extends AnimatableBody3D

class_name PrototypeTrainMotion

## Moves the greybox train body as a physics-synchronized moving platform.

signal travel_speed_changed(speed: float)
signal target_speed_changed(speed: float)
signal emergency_brake_changed(is_engaged: bool)
signal route_status_changed(status: String)
signal station_arrived(station_name: String)
signal checkpoint_restored(station_name: String)
signal freight_collision_occurred(component_name: String, remaining_integrity: float)
signal derailment_occurred
signal speed_advisory_changed(advisory: String, severity: int)
signal stop_guidance_changed(guidance: String, severity: int)

const MAX_SPEED_KMH: float = 40.0
const MAX_TRAVEL_SPEED: float = MAX_SPEED_KMH / 3.6
const THROTTLE_STEP_KMH: float = 5.0
const THROTTLE_STEP: float = THROTTLE_STEP_KMH / 3.6
const INITIAL_SPEED_KMH: float = 15.0
const INITIAL_TRAVEL_SPEED: float = INITIAL_SPEED_KMH / 3.6
const ACCELERATION_RATE: float = 0.6
const SERVICE_BRAKE_RATE: float = 1.1
const EMERGENCY_BRAKE_RATE: float = 1.8
const STATION_APPROACH_MARGIN: float = 0.1
const ROUTE_POINT_REACHED_DISTANCE: float = 0.1
const TRAIN_FRONT_EXTENT: float = 24.0
const TRAIN_REAR_EXTENT: float = 8.0
const CAB_ROUTE_OFFSET: float = 12.0
const OCCUPANT_ID: StringName = &"player_train"
const FREIGHT_COLLISION_DAMAGE: float = 65.0
const DERAILMENT_DAMAGE: float = 45.0
const DERAILMENT_DANGER_MULTIPLIER: float = 1.8
const DERAILMENT_REQUIRED_SECONDS: float = 1.5
const SPEED_LIMIT_DISPLAY_DISTANCE: float = 300.0
const SPEED_LIMIT_HIGH_OVERSPEED_MULTIPLIER: float = 1.3

@export_range(0.0, 13.0, 0.1) var travel_speed: float = 4.2
@export var cab_collision_body: AnimatableBody3D
@export var route_root: Node3D
@export var track_blocks_root: Node3D
@export var control_panel_label: Label3D
@export var damageable_component: PrototypeTrainDamageableComponent
@export var departure_interlock: PrototypeTrainDepartureInterlock
@export var speed_limit_sign_label: Label3D
@export_group("Límite de velocidad de prueba")
@export_range(0.0, 2500.0, 0.5) var speed_limit_start_route_distance: float = 1100.0
@export_range(0.0, 2500.0, 0.5) var speed_limit_end_route_distance: float = 1300.0
@export_range(0.1, 13.0, 0.1) var speed_limit_meters_per_second: float = 5.556
@export_range(0.0, 200.0, 0.5) var speed_limit_warning_margin: float = 50.0

var _target_speed: float = 4.2
var _speed_control_enabled: bool = false
var _emergency_brake_engaged: bool = false
var _route_points: Array[Marker3D] = []
var _track_blocks: Array[PrototypeTrackBlock] = []
var _route_point_index: int = 0
var _route_distance_travelled: float = 0.0
var _at_station: bool = false
var _route_status: String = ""
var _waiting_for_freight_clear: bool = false
var _derailment_danger_duration: float = 0.0
var _derailed: bool = false
var _checkpoint_restore_pending: bool = false
var _checkpoint_restore_sync_frames: int = 0
var _checkpoint_restore_station_name: String = ""
var _speed_limit_zone_valid: bool = false
var _speed_advisory_text: String = ""
var _speed_advisory_severity: int = 0
var _stop_guidance_text: String = ""
var _stop_guidance_severity: int = 0
var _last_station_name: String = ""
var _last_station_route_distance: float = -1.0
var _last_station_next_route_point_index: int = -1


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
	if is_instance_valid(departure_interlock):
		if not departure_interlock.interlock_status_changed.is_connected(
			_update_control_panel
		):
			departure_interlock.interlock_status_changed.connect(_update_control_panel)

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

	var initial_checkpoint_name: String = (
		str(_route_points[0].name).trim_prefix("RoutePoint_").replace("_", " ")
	)
	_record_station_checkpoint(initial_checkpoint_name, 0.0, mini(1, _route_points.size()))
	_speed_limit_zone_valid = _validate_speed_limit_zone()
	_update_speed_limit_sign()
	_set_route_status(_get_route_status())
	_update_track_block_occupancy(false)
	_update_speed_advisory()
	_update_stop_guidance()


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
	_emergency_brake_engaged = false
	_set_route_status("Ruta no disponible")
	_update_track_block_occupancy(false)
	_update_control_panel()
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _checkpoint_restore_pending:
		if _checkpoint_restore_sync_frames > 0:
			_checkpoint_restore_sync_frames -= 1
		else:
			_checkpoint_restore_pending = false
			checkpoint_restored.emit(_checkpoint_restore_station_name)

	if _derailed:
		return

	_update_route_stop_speed_limit()
	if _speed_control_enabled:
		var previous_speed: float = travel_speed
		var speed_change_rate: float = ACCELERATION_RATE
		if _emergency_brake_engaged:
			speed_change_rate = EMERGENCY_BRAKE_RATE
		elif _target_speed < travel_speed:
			speed_change_rate = SERVICE_BRAKE_RATE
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
	_update_speed_advisory()
	_update_stop_guidance()
	_update_derailment_danger(delta)


func _update_derailment_danger(delta: float) -> void:
	if not _speed_limit_zone_valid:
		_derailment_danger_duration = 0.0
		return

	var front_route_distance: float = get_front_route_distance()
	if (
		front_route_distance < speed_limit_start_route_distance
		or front_route_distance > speed_limit_end_route_distance
		or travel_speed < speed_limit_meters_per_second * DERAILMENT_DANGER_MULTIPLIER
	):
		_derailment_danger_duration = 0.0
		return

	_derailment_danger_duration += delta
	if _derailment_danger_duration >= DERAILMENT_REQUIRED_SECONDS:
		_trigger_derailment()


func _trigger_derailment() -> void:
	if _derailed:
		return

	_derailed = true
	_derailment_danger_duration = 0.0
	travel_speed = 0.0
	_speed_control_enabled = true
	_set_target_speed(0.0)
	damageable_component.apply_damage(DERAILMENT_DAMAGE)
	_set_route_status("Descarrilamiento")
	_update_track_block_occupancy(false)
	_update_speed_advisory()
	_update_stop_guidance()
	travel_speed_changed.emit(travel_speed)
	_update_control_panel()
	derailment_occurred.emit()


func _update_track_block_occupancy(play_alerts: bool = true) -> void:
	var train_front_distance: float = _route_distance_travelled + TRAIN_FRONT_EXTENT
	var train_rear_distance: float = _route_distance_travelled - TRAIN_REAR_EXTENT
	for track_block: PrototypeTrackBlock in _track_blocks:
		track_block.update_occupancy(
			train_front_distance,
			train_rear_distance,
			OCCUPANT_ID
		)

	var cab_route_distance: float = _route_distance_travelled + CAB_ROUTE_OFFSET
	for block_index: int in range(_track_blocks.size()):
		var block: PrototypeTrackBlock = _track_blocks[block_index]
		var next_block_occupied: bool = false
		if block_index + 1 < _track_blocks.size():
			next_block_occupied = _track_blocks[block_index + 1].is_occupied_excluding(
				OCCUPANT_ID
			)
		var own_occupancy_after_signal: bool = (
			cab_route_distance > block.start_route_distance + 0.25
		)
		var signal_ahead: bool = block.start_route_distance > cab_route_distance + 0.25
		block.update_signal_aspect_for_observer(
			OCCUPANT_ID,
			own_occupancy_after_signal,
			next_block_occupied,
			play_alerts and signal_ahead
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
	_speed_control_enabled = true
	_set_target_speed(0.0)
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


## Reports whether the train is immobilized after a derailment.
func is_derailed() -> bool:
	return _derailed


## Returns the route distance at the front of the player train.
func get_front_route_distance() -> float:
	return _route_distance_travelled + TRAIN_FRONT_EXTENT


## Reports whether the rear of the train cleared a route distance and its safety margin.
func has_train_tail_cleared_route_distance(
	route_distance: float,
	clearance_margin: float = 0.0
) -> bool:
	if not is_finite(route_distance) or not is_finite(clearance_margin):
		return false

	return (
		_route_distance_travelled - TRAIN_REAR_EXTENT
		> route_distance + maxf(clearance_margin, 0.0)
	)


func _on_damageable_integrity_changed(
	_current_integrity: float,
	_maximum_integrity: float
) -> void:
	_update_control_panel()


## Returns distance, display name, and station flag for the next route stop.
func _get_next_stop_info() -> Dictionary[String, Variant]:
	var distance: float = 0.0
	var last_position: Vector3 = global_position
	for point_index: int in range(_route_point_index, _route_points.size()):
		var route_point: Marker3D = _route_points[point_index]
		distance += last_position.distance_to(route_point.global_position)
		last_position = route_point.global_position
		if _is_route_stop(route_point, point_index):
			var is_station: bool = route_point.is_in_group(&"train_station")
			var stop_name: String = (
				_get_station_name(route_point) if is_station else "fin de trayecto"
			)
			return {
				"found": true,
				"distance": maxf(distance, 0.0),
				"name": stop_name,
				"is_station": is_station,
			}
	return {"found": false, "distance": 0.0, "name": "", "is_station": false}


## Formats route distances in meters below 1 km and kilometers above it.
func format_distance(meters: float) -> String:
	if meters >= 1000.0:
		return "%.1f km" % (meters / 1000.0)
	return "%d m" % roundi(meters)


## Returns the current stop guidance text for HUD initialization.
func get_stop_guidance_text() -> String:
	return _stop_guidance_text


## Returns the stop guidance severity: 0 info, 1 braking/approach, 2 brake now, 3 derailed.
func get_stop_guidance_severity() -> int:
	return _stop_guidance_severity


func _update_stop_guidance() -> void:
	var info: Dictionary[String, Variant] = _get_next_stop_info()
	var next_text: String = ""
	var next_severity: int = 0
	if _derailed:
		next_text = "Descarrilado · recuperando el tren"
		next_severity = 3
	elif (
		_at_station
		and is_zero_approx(travel_speed)
		and is_zero_approx(_target_speed)
	):
		next_text = "Parada en %s" % _last_station_name
		next_severity = 0
	elif (
		is_route_complete()
		and is_zero_approx(travel_speed)
		and is_zero_approx(_target_speed)
	):
		next_text = "Fin del recorrido"
		next_severity = 0
	elif bool(info.get("found", false)):
		var stop_name: String = str(info.get("name", ""))
		var distance: float = float(info.get("distance", 0.0))
		var is_station: bool = bool(info.get("is_station", false))
		var max_kmh: int = roundi(MAX_SPEED_KMH)
		if distance <= 0.35 and is_zero_approx(travel_speed) and is_zero_approx(_target_speed):
			next_text = "Parada en %s" % stop_name if is_station else "Fin del recorrido"
			next_severity = 0
		else:
			var remaining: float = maxf(distance - STATION_APPROACH_MARGIN, 0.0)
			var safe_speed: float = sqrt(2.0 * SERVICE_BRAKE_RATE * remaining)
			var safe_kmh: int = mini(roundi(safe_speed * 3.6), max_kmh)
			var distance_text: String = format_distance(distance)
			if travel_speed > safe_speed + 0.35:
				next_text = "¡Frena! %s a %s · máx. %d km/h" % [
					("estación " + stop_name) if is_station else stop_name,
					distance_text,
					safe_kmh,
				]
				next_severity = 2
			elif is_station and distance <= 250.0:
				if _speed_control_enabled and _target_speed < travel_speed - 0.05:
					next_text = "Frenando para parar en %s · %s" % [stop_name, distance_text]
				else:
					next_text = "Aproximando a %s · %s · máx. %d km/h" % [
						stop_name,
						distance_text,
						safe_kmh,
					]
				next_severity = 1
			else:
				next_text = (
					("Próxima estación: %s · %s" if is_station else "Próximo destino: %s · %s")
					% [stop_name, distance_text]
				)
				next_severity = 0
	if next_text == _stop_guidance_text and next_severity == _stop_guidance_severity:
		return
	_stop_guidance_text = next_text
	_stop_guidance_severity = next_severity
	stop_guidance_changed.emit(_stop_guidance_text, _stop_guidance_severity)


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
		_set_target_speed(travel_speed)
	_speed_control_enabled = true
	var capped_target_speed: float = minf(_target_speed, safe_speed)
	if not is_equal_approx(capped_target_speed, _target_speed):
		_set_target_speed(capped_target_speed)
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
		_record_station_checkpoint(
			station_name,
			_route_distance_travelled,
			_route_point_index
		)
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


func _record_station_checkpoint(
	station_name: String,
	route_distance: float,
	next_route_point_index: int
) -> void:
	_last_station_name = station_name
	_last_station_route_distance = route_distance
	_last_station_next_route_point_index = next_route_point_index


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

	var speed_advisory_status: String = ""
	if not _speed_advisory_text.is_empty():
		speed_advisory_status = "\n" + _speed_advisory_text.to_upper()

	var interlock_status: String = ""
	if is_instance_valid(departure_interlock):
		var raw_interlock_status: String = departure_interlock.get_control_panel_status_text()
		if not raw_interlock_status.is_empty():
			interlock_status = "\n" + raw_interlock_status

	var damage_status: String = ""
	if (
		is_instance_valid(damageable_component)
		and damageable_component.is_damaged()
	):
		damage_status = "\n" + damageable_component.get_status_text()

	var train_state: String = "MANTENIENDO"
	if _emergency_brake_engaged:
		train_state = "FRENO EMERG."
	elif is_zero_approx(travel_speed) and is_zero_approx(_target_speed):
		train_state = "PARADO"
	elif _target_speed > travel_speed:
		train_state = "ACELERANDO"
	elif _target_speed < travel_speed:
		train_state = "FRENANDO"

	var panel_route_status: String = _route_status
	var next_stop_info: Dictionary[String, Variant] = _get_next_stop_info()
	var distance_suffix: String = ""
	if bool(next_stop_info.get("found", false)) and not _at_station:
		distance_suffix = " · " + format_distance(float(next_stop_info.get("distance", 0.0)))
	if panel_route_status.begins_with("Próxima estación: "):
		panel_route_status = (
			"HACIA " + panel_route_status.trim_prefix("Próxima estación: ").to_upper()
			+ distance_suffix
		)
	elif panel_route_status.begins_with("En estación: "):
		panel_route_status = (
			"ESTACIÓN: " + panel_route_status.trim_prefix("En estación: ").to_upper()
		)
	elif panel_route_status == "Fin del recorrido":
		panel_route_status = "FIN DE TRAYECTO"
	else:
		panel_route_status = panel_route_status.to_upper()

	control_panel_label.text = (
		"ACTUAL: %d km/h\nOBJETIVO: %d km/h\nESTADO: %s\n%s%s%s%s"
		% [
			roundi(travel_speed * 3.6),
			roundi(_target_speed * 3.6),
			train_state,
			panel_route_status,
			interlock_status,
			speed_advisory_status,
			damage_status
		]
	)


func _validate_speed_limit_zone() -> bool:
	if (
		speed_limit_start_route_distance < 0.0
		or speed_limit_end_route_distance <= speed_limit_start_route_distance
		or speed_limit_end_route_distance > get_route_length()
		or speed_limit_meters_per_second <= 0.0
		or speed_limit_warning_margin < 0.0
	):
		push_warning(
			"PrototypeTrainMotion speed-limit test zone is invalid; its advisory is disabled."
		)
		return false

	return true


func _update_speed_limit_sign() -> void:
	if not is_instance_valid(speed_limit_sign_label):
		return
	speed_limit_sign_label.text = "MAX\n%d km/h" % roundi(
		speed_limit_meters_per_second * 3.6
	)


func _update_speed_advisory() -> void:
	var advisory: Dictionary[String, Variant] = _calculate_speed_advisory()
	var next_text: String = str(advisory.get("text", ""))
	var next_severity: int = int(advisory.get("severity", 0))
	if next_text == _speed_advisory_text and next_severity == _speed_advisory_severity:
		return

	_speed_advisory_text = next_text
	_speed_advisory_severity = next_severity
	speed_advisory_changed.emit(_speed_advisory_text, _speed_advisory_severity)
	_update_control_panel()


func _calculate_speed_advisory() -> Dictionary[String, Variant]:
	if not _speed_limit_zone_valid:
		return {"text": "", "severity": 0}

	var front_route_distance: float = get_front_route_distance()
	var distance_to_zone: float = speed_limit_start_route_distance - front_route_distance
	var limit_kilometers_per_hour: int = roundi(speed_limit_meters_per_second * 3.6)
	var actual_speed: float = travel_speed
	var requested_speed: float = travel_speed
	if _speed_control_enabled:
		requested_speed = maxf(travel_speed, _target_speed)

	if front_route_distance >= speed_limit_start_route_distance:
		if front_route_distance > speed_limit_end_route_distance:
			return {"text": "", "severity": 0}
		if actual_speed > speed_limit_meters_per_second:
			var overspeed_severity: int = 2
			var overspeed_label: String = "EXCESO"
			if (
				actual_speed
				>= speed_limit_meters_per_second * SPEED_LIMIT_HIGH_OVERSPEED_MULTIPLIER
			):
				overspeed_severity = 3
				overspeed_label = "EXCESO ALTO"
			return {
				"text": "%s: %.1f / %d km/h"
					% [
						overspeed_label,
						actual_speed * 3.6,
						limit_kilometers_per_hour
					],
				"severity": overspeed_severity
			}
		if requested_speed > speed_limit_meters_per_second:
			return {
				"text": "Reduce objetivo: máx. %d km/h" % limit_kilometers_per_hour,
				"severity": 1
			}
		return {
			"text": "Límite: %d km/h" % limit_kilometers_per_hour,
			"severity": 0
		}

	if distance_to_zone > SPEED_LIMIT_DISPLAY_DISTANCE:
		return {"text": "", "severity": 0}

	var preview_text: String = "Límite %d km/h · en %d m" % [
		limit_kilometers_per_hour,
		ceili(distance_to_zone)
	]
	if requested_speed <= speed_limit_meters_per_second:
		return {"text": preview_text, "severity": 0}

	var braking_distance: float = maxf(
		(
			pow(requested_speed, 2.0)
			- pow(speed_limit_meters_per_second, 2.0)
		) / (2.0 * SERVICE_BRAKE_RATE),
		0.0
	)
	if distance_to_zone > braking_distance + speed_limit_warning_margin:
		return {"text": preview_text, "severity": 0}

	return {
		"text": "Frena: máx. %d km/h en %d m"
			% [limit_kilometers_per_hour, ceili(distance_to_zone)],
		"severity": 1
	}


## Returns the current speed-limit message for HUD initialization.
func get_speed_advisory_text() -> String:
	return _speed_advisory_text


## Returns the current speed advisory severity: 0 info, 1 brake, 2 overspeed, 3 high overspeed.
func get_speed_advisory_severity() -> int:
	return _speed_advisory_severity


## Returns the current route or station status for HUD initialization.
func get_route_status() -> String:
	return _route_status


## Returns whether the train has reached a station that can be used as a checkpoint.
func has_last_station_checkpoint() -> bool:
	return not _last_station_name.is_empty()


## Returns a copy of the in-memory last station checkpoint, or empty before route setup.
func get_last_station_checkpoint() -> Dictionary[String, Variant]:
	if not has_last_station_checkpoint():
		return {}

	return {
		"station_name": _last_station_name,
		"route_distance": _last_station_route_distance,
		"next_route_point_index": _last_station_next_route_point_index,
	}


## Validates that checkpoint data still matches the last checkpoint recorded by this route.
func can_restore_station_checkpoint(checkpoint: Dictionary[String, Variant]) -> bool:
	if not has_route() or not has_last_station_checkpoint() or checkpoint.is_empty():
		return false

	var station_name_value: Variant = checkpoint.get("station_name", "")
	var route_distance_value: Variant = checkpoint.get("route_distance", -1.0)
	var next_point_index_value: Variant = checkpoint.get("next_route_point_index", -1)
	if (
		typeof(station_name_value) != TYPE_STRING
		or typeof(route_distance_value) not in [TYPE_FLOAT, TYPE_INT]
		or typeof(next_point_index_value) != TYPE_INT
	):
		return false

	var checkpoint_route_distance: float = float(route_distance_value)
	var next_route_point_index: int = int(next_point_index_value)
	return (
		str(station_name_value) == _last_station_name
		and not _last_station_name.is_empty()
		and is_equal_approx(checkpoint_route_distance, _last_station_route_distance)
		and is_finite(checkpoint_route_distance)
		and checkpoint_route_distance >= 0.0
		and checkpoint_route_distance <= get_route_length()
		and next_route_point_index == _last_station_next_route_point_index
		and next_route_point_index >= 0
		and next_route_point_index <= _route_points.size()
	)


## Restores route state from validated checkpoint data without repairing train damage.
func restore_station_checkpoint(checkpoint: Dictionary[String, Variant]) -> bool:
	if not can_restore_station_checkpoint(checkpoint):
		return false

	var station_name: String = _last_station_name
	var checkpoint_route_distance: float = _last_station_route_distance
	var next_route_point_index: int = _last_station_next_route_point_index
	var checkpoint_position: Vector3 = get_route_position_at_distance(
		checkpoint_route_distance
	)
	var movement_offset: Vector3 = checkpoint_position - global_position

	global_position = checkpoint_position
	if is_instance_valid(cab_collision_body):
		cab_collision_body.global_position += movement_offset
	_route_distance_travelled = checkpoint_route_distance
	_route_point_index = next_route_point_index
	_at_station = (
		_route_point_index > 0
		and _route_points[_route_point_index - 1].is_in_group(&"train_station")
	)
	travel_speed = 0.0
	_speed_control_enabled = true
	_set_target_speed(0.0)
	set_emergency_brake(false)
	_waiting_for_freight_clear = false
	_derailment_danger_duration = 0.0
	_derailed = false
	if is_instance_valid(departure_interlock):
		departure_interlock.restore_for_checkpoint(_at_station)

	if _at_station:
		_set_route_status("En estación: %s" % station_name)
	else:
		_set_route_status(_get_route_status())
	_update_track_block_occupancy(false)
	_update_speed_advisory()
	travel_speed_changed.emit(travel_speed)
	_update_control_panel()
	_checkpoint_restore_station_name = station_name
	_checkpoint_restore_sync_frames = 1
	_checkpoint_restore_pending = true
	_update_stop_guidance()
	return true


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
	if (
		not has_route()
		or is_route_complete()
		or _waiting_for_freight_clear
		or _derailed
		or is_station_departure_blocked()
		or _emergency_brake_engaged
	):
		return
	if not _speed_control_enabled or _target_speed < travel_speed:
		_set_target_speed(travel_speed)
	_speed_control_enabled = true
	_set_target_speed(minf(_target_speed + THROTTLE_STEP, MAX_TRAVEL_SPEED))
	if _at_station:
		_at_station = false
		_set_route_status(_get_route_status())
	_update_control_panel()


## Reports whether the train is at a station stop or station checkpoint.
func is_at_station() -> bool:
	return _at_station


## Reports whether a station interlock currently prevents departing.
func is_station_departure_blocked() -> bool:
	return (
		is_instance_valid(departure_interlock)
		and departure_interlock.is_departure_blocked()
	)


## Sets or releases the latched emergency/service brake without starting the train.
func set_emergency_brake(enabled: bool) -> void:
	if enabled and _derailed:
		return
	if _emergency_brake_engaged == enabled:
		return
	_emergency_brake_engaged = enabled
	_speed_control_enabled = true
	if enabled:
		_set_target_speed(0.0)
	emergency_brake_changed.emit(_emergency_brake_engaged)
	_update_control_panel()


## Toggles the latched emergency/service brake; releasing stays possible after derailment.
func toggle_emergency_brake() -> void:
	if _derailed and not _emergency_brake_engaged:
		return
	set_emergency_brake(not _emergency_brake_engaged)


## Compatibility helper: applies the latched emergency/service brake.
func apply_service_brake() -> void:
	if _derailed:
		return
	set_emergency_brake(true)


## Reports whether the throttle lever is currently allowed to change target speed.
func can_adjust_lever_speed() -> bool:
	return (
		has_route()
		and not is_route_complete()
		and not _waiting_for_freight_clear
		and not _derailed
		and not is_station_departure_blocked()
		and not _emergency_brake_engaged
	)


## Sets the requested speed directly from the draggable cab throttle lever.
func set_target_speed_from_lever(requested_speed: float) -> bool:
	if not can_adjust_lever_speed():
		return false
	_speed_control_enabled = true
	_set_target_speed(clampf(requested_speed, 0.0, MAX_TRAVEL_SPEED))
	if _at_station and _target_speed > 0.0:
		_at_station = false
		_set_route_status(_get_route_status())
	_update_control_panel()
	return true


## Returns the currently requested target speed.
func get_target_speed() -> float:
	return _target_speed


## Reports whether the latched emergency/service brake is applied.
func is_emergency_brake_engaged() -> bool:
	return _emergency_brake_engaged


## Reports whether the train is slowing toward a lower target speed.
func is_braking() -> bool:
	return _speed_control_enabled and _target_speed < travel_speed


## Compatibility alias for callers that queried whether the brake was set.
func is_service_brake_set() -> bool:
	return _emergency_brake_engaged


func _set_target_speed(new_speed: float) -> void:
	var clamped_speed: float = clampf(new_speed, 0.0, MAX_TRAVEL_SPEED)
	if is_equal_approx(_target_speed, clamped_speed):
		return
	_target_speed = clamped_speed
	target_speed_changed.emit(_target_speed)
