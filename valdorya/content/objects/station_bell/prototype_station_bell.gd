extends Interactable

class_name PrototypeStationBell

## Station bell that stays silent until the first delivery activates it.

signal rung

const BELL_STREAM: AudioStream = preload(
	"res://content/objects/station_bell/sounds/bell_chime.wav"
)
const STATUS_SILENT: String = "CAMPANA MUDA"
const STATUS_ACTIVE: String = "CAMPANA ACTIVA"
const PROMPT_SILENT: String = "La campana está muda"
const PROMPT_RING: String = "Tocar campana"
const SWING_FREQUENCY_HZ: float = 2.1
const SWING_DAMPING: float = 1.6
const SWING_MAX_DEGREES: float = 20.0

@export var bell_pivot: Node3D
@export var status_label: Label3D
@export var audio_player: AudioStreamPlayer3D

var _is_active: bool = false
var _swing_time: float = 0.0
var _swing_energy: float = 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	if (
		not is_instance_valid(bell_pivot)
		or not is_instance_valid(status_label)
		or not is_instance_valid(audio_player)
	):
		push_error("PrototypeStationBell requires bell pivot, status label, and audio player.")
		set_process(false)
		return
	audio_player.stream = BELL_STREAM
	set_activated(false)
	set_process(false)


## Reports whether the bell has been reactivated.
func is_active() -> bool:
	return _is_active


## Changes the bell between silent and active states without ringing it.
func set_activated(active: bool) -> void:
	_is_active = active
	prompt_text = PROMPT_RING if active else PROMPT_SILENT
	if is_instance_valid(status_label):
		status_label.text = STATUS_ACTIVE if active else STATUS_SILENT
		status_label.modulate = (
			Color(0.95, 0.82, 0.46, 1.0) if active else Color(0.64, 0.62, 0.58, 1.0)
		)


## Activates the bell and rings it as the first-delivery response.
func activate_and_ring() -> void:
	set_activated(true)
	ring()


## Swings and plays the bell chime when the bell has been activated.
func ring() -> void:
	if not _is_active:
		return
	if is_instance_valid(audio_player):
		audio_player.stop()
		audio_player.play()
	_swing_time = 0.0
	_swing_energy = 1.0
	set_process(true)
	rung.emit()


## Restores the silent state after a checkpoint return.
func reset() -> void:
	set_activated(false)
	_swing_energy = 0.0
	if is_instance_valid(bell_pivot):
		bell_pivot.rotation = Vector3.ZERO
	if is_instance_valid(audio_player):
		audio_player.stop()
	set_process(false)


func interact(_interactor: Node3D) -> void:
	ring()


func _process(delta: float) -> void:
	if _swing_energy <= 0.001:
		_swing_energy = 0.0
		if is_instance_valid(bell_pivot):
			bell_pivot.rotation.x = 0.0
		set_process(false)
		return
	_swing_time += delta
	_swing_energy = exp(-delta * SWING_DAMPING) * _swing_energy
	bell_pivot.rotation.x = (
		sin(_swing_time * TAU * SWING_FREQUENCY_HZ)
		* deg_to_rad(SWING_MAX_DEGREES)
		* _swing_energy
	)
