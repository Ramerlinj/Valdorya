extends Node3D

class_name PrototypeTrackBlock

## Represents a route-distance section and its occupancy signal.

signal occupancy_changed(block_name: StringName, is_occupied: bool)
signal aspect_changed(block_name: StringName, aspect: SignalAspect)

enum SignalAspect {
	RED,
	YELLOW,
	GREEN,
}

const STOP_ALERT_STREAM: AudioStream = preload(
	"res://content/machines/prototype_track_block/sounds/signal_stop.wav"
)
const CAUTION_ALERT_STREAM: AudioStream = preload(
	"res://content/machines/prototype_track_block/sounds/signal_caution.wav"
)

@export_range(0.0, 1000.0, 0.1) var start_route_distance: float = 0.0
@export_range(0.0, 1000.0, 0.1) var end_route_distance: float = 10.0
@export var red_lamp: MeshInstance3D
@export var yellow_lamp: MeshInstance3D
@export var green_lamp: MeshInstance3D
@export var red_light: OmniLight3D
@export var yellow_light: OmniLight3D
@export var green_light: OmniLight3D
@export var aspect_audio_player: AudioStreamPlayer3D

var is_occupied: bool = false
var signal_aspect: SignalAspect = SignalAspect.RED
var _invalid_interval_reported: bool = false
var _occupants: Dictionary[StringName, bool] = {}


func _ready() -> void:
	if not _has_valid_interval():
		_mark_invalid_interval(false)
		return

	_update_signal_visuals()


## Reports whether a specific occupant currently occupies this block.
func has_occupant(occupant_id: StringName) -> bool:
	return bool(_occupants.get(occupant_id, false))


## Reports whether any occupant other than the given one occupies this block.
func is_occupied_excluding(occupant_id: StringName) -> bool:
	for occupant: StringName in _occupants:
		if occupant != occupant_id and bool(_occupants[occupant]):
			return true
	return false


## Chooses red for an occupied block, yellow before an occupied block, or green otherwise.
func update_signal_aspect(next_block_occupied: bool, play_alert: bool = true) -> void:
	var next_aspect: SignalAspect = SignalAspect.GREEN
	if is_occupied:
		next_aspect = SignalAspect.RED
	elif next_block_occupied:
		next_aspect = SignalAspect.YELLOW
	set_signal_aspect(next_aspect, play_alert)


## Chooses the aspect seen by one train: its own occupancy only blocks behind its cab.
func update_signal_aspect_for_observer(
	observer_id: StringName,
	own_occupancy_after_signal: bool,
	next_block_occupied: bool,
	play_alert: bool = true
) -> void:
	var block_blocks_signal: bool = (
		is_occupied_excluding(observer_id)
		or (own_occupancy_after_signal and has_occupant(observer_id))
	)
	var next_aspect: SignalAspect = SignalAspect.GREEN
	if block_blocks_signal:
		next_aspect = SignalAspect.RED
	elif next_block_occupied:
		next_aspect = SignalAspect.YELLOW
	set_signal_aspect(next_aspect, play_alert)


## Changes the visible aspect and plays its alert when entering a warning aspect.
func set_signal_aspect(aspect: SignalAspect, play_alert: bool = true) -> void:
	if aspect == signal_aspect:
		return

	signal_aspect = aspect
	_update_signal_visuals()
	aspect_changed.emit(StringName(name), signal_aspect)
	if play_alert:
		_play_aspect_alert()


## Updates occupancy when the train footprint intersects this block.
func update_occupancy(
	train_front_distance: float,
	train_rear_distance: float,
	occupant_id: StringName = &"player_train"
) -> void:
	if not _has_valid_interval():
		_mark_invalid_interval(true)
		return

	var should_be_occupied: bool = (
		train_front_distance >= start_route_distance
		and train_rear_distance <= end_route_distance
	)
	set_occupant_present(occupant_id, should_be_occupied)


## Adds or releases one train without overwriting other occupants in the block.
func set_occupant_present(occupant_id: StringName, is_present: bool) -> void:
	if not _has_valid_interval():
		_mark_invalid_interval(true)
		return

	var was_occupied: bool = is_occupied
	if is_present:
		_occupants[occupant_id] = true
	else:
		_occupants.erase(occupant_id)
	is_occupied = not _occupants.is_empty()
	if was_occupied == is_occupied:
		return
	_update_signal_visuals()
	occupancy_changed.emit(StringName(name), is_occupied)


func _has_valid_interval() -> bool:
	return end_route_distance > start_route_distance


func _mark_invalid_interval(emit_change: bool) -> void:
	if not _invalid_interval_reported:
		push_error("PrototypeTrackBlock end distance must be after its start distance.")
		_invalid_interval_reported = true
	if is_occupied:
		return

	is_occupied = true
	set_signal_aspect(SignalAspect.RED, emit_change)
	_update_signal_visuals()
	if emit_change:
		occupancy_changed.emit(StringName(name), is_occupied)


func _update_signal_visuals() -> void:
	if is_instance_valid(red_lamp):
		red_lamp.visible = signal_aspect == SignalAspect.RED
	if is_instance_valid(yellow_lamp):
		yellow_lamp.visible = signal_aspect == SignalAspect.YELLOW
	if is_instance_valid(green_lamp):
		green_lamp.visible = signal_aspect == SignalAspect.GREEN
	if is_instance_valid(red_light):
		red_light.visible = signal_aspect == SignalAspect.RED
	if is_instance_valid(yellow_light):
		yellow_light.visible = signal_aspect == SignalAspect.YELLOW
	if is_instance_valid(green_light):
		green_light.visible = signal_aspect == SignalAspect.GREEN


func _play_aspect_alert() -> void:
	if not is_instance_valid(aspect_audio_player) or aspect_audio_player.playing:
		return

	if signal_aspect == SignalAspect.RED:
		aspect_audio_player.stream = STOP_ALERT_STREAM
	elif signal_aspect == SignalAspect.YELLOW:
		aspect_audio_player.stream = CAUTION_ALERT_STREAM
	else:
		return

	aspect_audio_player.play()
