extends PrototypeTrainDepartureInterlock

class_name PrototypeTrainDoors

## Door control panel, sliding passenger doors, station departure interlock, and open-door wind effects.

signal door_state_changed(is_open: bool)
signal departure_confirmation_changed(is_confirmed: bool)

const WIND_STREAM: AudioStream = preload(
	"res://content/machines/train_doors/sounds/wind_draft.wav"
)
const DOOR_STREAM: AudioStream = preload(
	"res://content/machines/train_doors/sounds/door_slide.wav"
)
const SLIDE_DISTANCE: float = 0.7
const WIND_MIN_SPEED: float = 0.05
const WIND_MAX_SPEED: float = 6.0
const WIND_IDLE_VOLUME_DB: float = -36.0
const WIND_ACTIVE_VOLUME_DB: float = -6.0
const WIND_INTENSITY_RATE: float = 2.5
const WIND_ANIMATION_MIN_INTENSITY: float = 0.01
const STATUS_CLOSED: String = "PUERTAS CERRADAS"
const STATUS_OPEN: String = "PUERTAS ABIERTAS"
const STATUS_CLOSING: String = "CERRANDO PUERTAS"
const STATUS_AWAITING_CONFIRMATION: String = "CIERRE · CONFIRMAR SALIDA"
const STATUS_CONFIRMED: String = "SALIDA CONFIRMADA"
const PROMPT_OPEN: String = "Abrir puertas"
const PROMPT_CLOSE: String = "Cerrar puertas"
const PROMPT_CLOSING: String = "Puertas cerrando"
const PROMPT_CONFIRM: String = "Confirmar salida"
const DOOR_PASSABLE_PROGRESS: float = 0.5

@export var train_motion: PrototypeTrainMotion
@export var lever: PrototypeLever
@export var door_control: PrototypeDoorControl
@export var left_leaf: Node3D
@export var right_leaf: Node3D
@export var door_blocker: CollisionShape3D
@export var status_label: Label3D
@export var wind_audio_player: AudioStreamPlayer3D
@export var door_audio_player: AudioStreamPlayer3D
@export var curtains_root: Node3D
@export var papers_root: Node3D
@export_range(0.1, 3.0, 0.05) var door_travel_duration: float = 0.45

var _doors_open: bool = false
var _open_progress: float = 0.0
var _station_service_active: bool = false
var _departure_confirmed: bool = false
var _station_doors_opened: bool = false
var _wind_time: float = 0.0
var _wind_intensity: float = 0.0
var _left_leaf_rest_position: Vector3 = Vector3.ZERO
var _right_leaf_rest_position: Vector3 = Vector3.ZERO
var _curtain_nodes: Array[Node3D] = []
var _curtain_rest_transforms: Array[Transform3D] = []
var _paper_nodes: Array[Node3D] = []
var _paper_rest_transforms: Array[Transform3D] = []


func _ready() -> void:
	if (
		not is_instance_valid(train_motion)
		or not is_instance_valid(door_control)
		or not is_instance_valid(left_leaf)
		or not is_instance_valid(right_leaf)
		or not is_instance_valid(door_blocker)
		or not is_instance_valid(status_label)
		or not is_instance_valid(wind_audio_player)
		or not is_instance_valid(door_audio_player)
		or not is_instance_valid(curtains_root)
		or not is_instance_valid(papers_root)
	):
		push_error("PrototypeTrainDoors requires all door, control, UI, audio, and prop references.")
		set_physics_process(false)
		return

	_left_leaf_rest_position = left_leaf.position
	_right_leaf_rest_position = right_leaf.position
	for child: Node in curtains_root.get_children():
		if child is Node3D:
			var curtain: Node3D = child as Node3D
			_curtain_nodes.append(curtain)
			_curtain_rest_transforms.append(curtain.transform)
	for child: Node in papers_root.get_children():
		if child is Node3D:
			var paper: Node3D = child as Node3D
			_paper_nodes.append(paper)
			_paper_rest_transforms.append(paper.transform)

	_prepare_audio_streams()
	if is_instance_valid(lever) and not lever.state_changed.is_connected(_on_lever_state_changed):
		lever.state_changed.connect(_on_lever_state_changed)
	if not train_motion.station_arrived.is_connected(_on_station_arrived):
		train_motion.station_arrived.connect(_on_station_arrived)
	if not train_motion.route_status_changed.is_connected(_on_route_status_changed):
		train_motion.route_status_changed.connect(_on_route_status_changed)
	if not train_motion.derailment_occurred.is_connected(_on_derailment_occurred):
		train_motion.derailment_occurred.connect(_on_derailment_occurred)

	_close_doors_immediately()
	_update_status_ui()


func _prepare_audio_streams() -> void:
	var wind_stream: AudioStreamWAV = WIND_STREAM.duplicate() as AudioStreamWAV
	if wind_stream != null:
		wind_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wind_stream.loop_begin = 0
		wind_stream.loop_end = int(round(wind_stream.get_length() * wind_stream.mix_rate))
		wind_audio_player.stream = wind_stream
	door_audio_player.stream = DOOR_STREAM


func _physics_process(delta: float) -> void:
	var previous_progress: float = _open_progress
	var target_progress: float = 1.0 if _doors_open else 0.0
	if door_travel_duration > 0.0:
		_open_progress = move_toward(
			_open_progress,
			target_progress,
			delta / door_travel_duration
		)
	else:
		_open_progress = target_progress
	_apply_door_pose()
	if previous_progress > 0.001 and _open_progress <= 0.001:
		_update_status_ui()
	_update_wind_effects(delta)


func _apply_door_pose() -> void:
	var eased_progress: float = smoothstep(0.0, 1.0, _open_progress)
	var slide_offset: float = SLIDE_DISTANCE * eased_progress
	left_leaf.position = _left_leaf_rest_position - Vector3(0.0, 0.0, slide_offset)
	right_leaf.position = _right_leaf_rest_position + Vector3(0.0, 0.0, slide_offset)
	door_blocker.disabled = _open_progress >= DOOR_PASSABLE_PROGRESS


func _close_doors_immediately() -> void:
	_doors_open = false
	_open_progress = 0.0
	_apply_door_pose()
	_reset_wind_effects()
	_reset_air_motion_audio()
	if is_instance_valid(door_audio_player):
		door_audio_player.stop()


func _set_doors_open(is_open: bool, play_sound: bool = true) -> void:
	if _doors_open == is_open:
		_update_status_ui()
		return

	_doors_open = is_open
	if play_sound and is_instance_valid(door_audio_player):
		door_audio_player.stop()
		door_audio_player.play()
	door_state_changed.emit(_doors_open)
	_update_status_ui()


func _on_lever_state_changed(_is_active: bool) -> void:
	operate_central_lever()


## Advances the door control: open/close doors and confirm station departure when required.
func activate_door_control() -> void:
	if _doors_open:
		_set_doors_open(false)
		return

	if _station_service_active and not _departure_confirmed:
		if _station_doors_opened:
			if _open_progress > 0.001:
				return
			_set_departure_confirmed(true)
			_update_status_ui()
			return
		_station_doors_opened = true
		_set_doors_open(true)
		return

	if _station_service_active and _departure_confirmed:
		_set_departure_confirmed(false)
		_station_doors_opened = true
	_set_doors_open(true)


## Compatibility wrapper for earlier lever-driven callers and tests.
func operate_central_lever() -> void:
	activate_door_control()


## Reports whether the doors are currently commanded open.
func are_doors_open() -> bool:
	return _doors_open


## Returns the current door opening progress from 0.0 (closed) to 1.0 (fully open).
func get_open_progress() -> float:
	return _open_progress


## Reports whether the train is waiting for a station door service and departure confirmation.
func is_station_service_active() -> bool:
	return _station_service_active


## Reports whether departure from the current station has been confirmed.
func is_departure_confirmed() -> bool:
	return _departure_confirmed


## Reports whether this interlock currently prevents leaving the station.
func is_departure_blocked() -> bool:
	return _station_service_active and not _departure_confirmed


## Resets door and station-service state after a checkpoint return.
func restore_for_checkpoint(at_station: bool) -> void:
	var doors_were_open: bool = _doors_open
	_close_doors_immediately()
	_station_service_active = at_station
	_set_departure_confirmed(false)
	_station_doors_opened = false
	if doors_were_open:
		door_state_changed.emit(false)
	_update_status_ui()


## Returns a short status line for the cab control panel.
func get_control_panel_status_text() -> String:
	if _station_service_active and not _departure_confirmed:
		return "SALIDA BLOQUEADA · %s" % get_door_prompt().to_upper()

	var status: String = get_status_text()
	if status.begins_with("PUERTAS "):
		status = status.trim_prefix("PUERTAS ")
	return "PUERTAS: %s" % status


## Returns the current door status text for UI and tests.
func get_status_text() -> String:
	if _doors_open:
		return STATUS_OPEN
	if _station_service_active:
		if _departure_confirmed:
			return STATUS_CONFIRMED
		if _station_doors_opened:
			if _open_progress > 0.001:
				return STATUS_CLOSING
			return STATUS_AWAITING_CONFIRMATION
	return STATUS_CLOSED


## Returns the door-control interaction prompt for the current door state.
func get_door_prompt() -> String:
	if _doors_open:
		return PROMPT_CLOSE
	if _station_service_active and not _departure_confirmed and _station_doors_opened:
		if _open_progress > 0.001:
			return PROMPT_CLOSING
		return PROMPT_CONFIRM
	return PROMPT_OPEN


## Compatibility alias for earlier lever-prompt callers.
func get_lever_prompt() -> String:
	return get_door_prompt()


func _on_station_arrived(_station_name: String) -> void:
	_station_service_active = true
	_set_departure_confirmed(false)
	_station_doors_opened = _doors_open or _open_progress > 0.001
	_update_status_ui()


func _on_route_status_changed(status: String) -> void:
	if _station_service_active and not status.begins_with("En estación"):
		_station_service_active = false
		_set_departure_confirmed(false)
		_station_doors_opened = false
		_update_status_ui()


func _on_derailment_occurred() -> void:
	var doors_were_open: bool = _doors_open
	_close_doors_immediately()
	_station_service_active = false
	_set_departure_confirmed(false)
	_station_doors_opened = false
	if doors_were_open:
		door_state_changed.emit(false)
	_update_status_ui()


func _set_departure_confirmed(is_confirmed: bool) -> void:
	if _departure_confirmed == is_confirmed:
		return
	_departure_confirmed = is_confirmed
	departure_confirmation_changed.emit(_departure_confirmed)


func _update_status_ui() -> void:
	if is_instance_valid(status_label):
		status_label.text = get_status_text()
	if is_instance_valid(lever):
		lever.prompt_text = get_door_prompt()
	if is_instance_valid(door_control):
		door_control.refresh()
	interlock_status_changed.emit()


func _update_wind_effects(delta: float) -> void:
	var moving: bool = (
		is_instance_valid(train_motion)
		and absf(train_motion.travel_speed) > WIND_MIN_SPEED
	)
	var target_intensity: float = 0.0
	if _doors_open and moving and _open_progress > WIND_ANIMATION_MIN_INTENSITY:
		target_intensity = clampf(
			absf(train_motion.travel_speed) / WIND_MAX_SPEED,
			0.15,
			1.0
		)
	_wind_intensity = move_toward(
		_wind_intensity,
		target_intensity,
		delta * WIND_INTENSITY_RATE
	)

	var wind_active: bool = _doors_open and moving
	if is_instance_valid(wind_audio_player):
		if wind_active:
			if not wind_audio_player.playing:
				wind_audio_player.play()
			wind_audio_player.volume_db = lerpf(
				WIND_IDLE_VOLUME_DB,
				WIND_ACTIVE_VOLUME_DB,
				_wind_intensity
			)
		elif wind_audio_player.playing:
			wind_audio_player.stop()

	if _wind_intensity <= WIND_ANIMATION_MIN_INTENSITY:
		if _wind_time > 0.0:
			_wind_time = 0.0
			_apply_air_prop_transforms(0.0)
		return

	_wind_time += delta * (1.4 + 2.4 * _wind_intensity)
	_apply_air_prop_transforms(_wind_intensity)


func _apply_air_prop_transforms(intensity: float) -> void:
	for index: int in range(_curtain_nodes.size()):
		var rest: Transform3D = _curtain_rest_transforms[index]
		var phase: float = float(index) * 1.35
		var sway_angle: float = sin(_wind_time * 2.2 + phase) * deg_to_rad(16.0) * intensity
		var flutter_angle: float = sin(_wind_time * 4.7 + phase * 1.7) * deg_to_rad(5.0) * intensity
		var curtain_basis: Basis = rest.basis
		curtain_basis = curtain_basis.rotated(Vector3(0.0, 0.0, 1.0), sway_angle)
		curtain_basis = curtain_basis.rotated(Vector3(0.0, 1.0, 0.0), flutter_angle)
		_curtain_nodes[index].transform = Transform3D(curtain_basis, rest.origin)

	for index: int in range(_paper_nodes.size()):
		var rest: Transform3D = _paper_rest_transforms[index]
		var phase: float = float(index) * 2.1
		var slide: Vector3 = Vector3(
			(sin(_wind_time * 1.7 + phase) * 0.09 + 0.03) * intensity,
			absf(sin(_wind_time * 3.1 + phase)) * 0.045 * intensity,
			cos(_wind_time * 1.3 + phase * 1.4) * 0.07 * intensity
		)
		var paper_basis: Basis = rest.basis
		paper_basis = paper_basis.rotated(
			Vector3(1.0, 0.0, 0.0),
			sin(_wind_time * 3.8 + phase) * deg_to_rad(14.0) * intensity
		)
		paper_basis = paper_basis.rotated(
			Vector3(0.0, 0.0, 1.0),
			cos(_wind_time * 2.6 + phase) * deg_to_rad(9.0) * intensity
		)
		_paper_nodes[index].transform = Transform3D(
			paper_basis,
			rest.origin + slide
		)


func _reset_wind_effects() -> void:
	_wind_intensity = 0.0
	_wind_time = 0.0
	_apply_air_prop_transforms(0.0)


func _reset_air_motion_audio() -> void:
	if is_instance_valid(wind_audio_player):
		wind_audio_player.stop()
