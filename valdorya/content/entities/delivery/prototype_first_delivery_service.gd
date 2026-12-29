extends Node3D

class_name PrototypeFirstDeliveryService

## Coordinates the first delivery: Lía's letter to Inés, the bell response, and the first lantern.

signal delivery_completed(delivery_count: int)
signal delivery_reset
signal bell_rung
signal lantern_activated

const LIA_DISPLAY_NAME: String = "Lía"

@export var player: PrototypePlayer
@export var train_motion: PrototypeTrainMotion
@export var passenger_service: PrototypePassengerService
@export var ines: PrototypePassenger
@export var bell: PrototypeStationBell
@export var lantern: PrototypeFirstLantern

var _lia: PrototypePassenger = null
var _letter_delivered: bool = false
var _delivery_pending: bool = false
var _delivery_count: int = 0
var _mission_claimed: bool = false
var _lia_dialogue_id: StringName = &""
var _ines_dialogue_id: StringName = &""


func _ready() -> void:
	if (
		not is_instance_valid(player)
		or not is_instance_valid(train_motion)
		or not is_instance_valid(passenger_service)
		or not is_instance_valid(ines)
		or not is_instance_valid(bell)
		or not is_instance_valid(lantern)
	):
		push_error("PrototypeFirstDeliveryService requires player, train, passengers, Inés, bell, and lantern.")
		set_physics_process(false)
		return

	_lia = passenger_service.get_passenger_by_name(LIA_DISPLAY_NAME)
	if _lia == null:
		push_error("PrototypeFirstDeliveryService could not find Lía in StationPassengers.")
		set_physics_process(false)
		return

	if not player.dialogue_panel.option_selected.is_connected(_on_option_selected):
		player.dialogue_panel.option_selected.connect(_on_option_selected)
	if not train_motion.checkpoint_restored.is_connected(_on_checkpoint_restored):
		train_motion.checkpoint_restored.connect(_on_checkpoint_restored)
	reset_delivery(true)


func _physics_process(_delta: float) -> void:
	_refresh_dialogues()
	if _delivery_pending and _can_deliver_now():
		_complete_delivery()


## Reports whether Mara's letter has already been delivered at Pinoazul.
func is_letter_delivered() -> bool:
	return _letter_delivered


## Reports whether a delivery was requested while Lía was still reaching the platform.
func is_delivery_pending() -> bool:
	return _delivery_pending


## Returns how many first-delivery completions happened in this session.
func get_delivery_count() -> int:
	return _delivery_count


## Returns Lía's passenger node, or null before setup.
func get_lia() -> PrototypePassenger:
	return _lia


## Requests delivery of Mara's letter; completes immediately or waits for Lía to alight.
func request_delivery() -> bool:
	if _letter_delivered:
		return false
	if _can_deliver_now():
		_complete_delivery()
		return true
	_delivery_pending = true
	return false


## Restores the pending delivery, silent bell, and dark lantern after a checkpoint return.
func reset_delivery(reset_counter: bool = false) -> void:
	_letter_delivered = false
	_delivery_pending = false
	_mission_claimed = false
	if reset_counter:
		_delivery_count = 0
	if is_instance_valid(bell):
		bell.reset()
	if is_instance_valid(lantern):
		lantern.reset()
	_lia_dialogue_id = &""
	_ines_dialogue_id = &""
	_refresh_dialogues()
	delivery_reset.emit()


## Marks the first mission reward as claimed so Inés switches to her paid dialogue.
func set_mission_claimed(claimed: bool) -> void:
	if _mission_claimed == claimed:
		return
	_mission_claimed = claimed
	_ines_dialogue_id = &""
	_refresh_dialogues()


func _can_deliver_now() -> bool:
	return (
		is_instance_valid(_lia)
		and _lia.state == PrototypePassenger.State.ON_PLATFORM
	)


func _on_option_selected(
	_dialogue_id: StringName,
	_line_id: StringName,
	_option_index: int,
	action_id: StringName
) -> void:
	if action_id == PrototypeDialogueCatalog.ACTION_DELIVER_LETTER:
		request_delivery()


func _complete_delivery() -> void:
	if _letter_delivered:
		return
	_letter_delivered = true
	_delivery_pending = false
	_delivery_count += 1
	bell.activate_and_ring()
	lantern.activate()
	_lia_dialogue_id = &""
	_ines_dialogue_id = &""
	_refresh_dialogues()
	delivery_completed.emit(_delivery_count)
	bell_rung.emit()
	lantern_activated.emit()


func _refresh_dialogues() -> void:
	if not is_instance_valid(_lia) or not is_instance_valid(ines):
		return
	var next_lia_dialogue: StringName = PrototypeDialogueCatalog.DIALOGUE_LIA_ONBOARD
	if _letter_delivered:
		next_lia_dialogue = PrototypeDialogueCatalog.DIALOGUE_LIA_DELIVERED
	elif _lia.state == PrototypePassenger.State.ON_PLATFORM:
		next_lia_dialogue = PrototypeDialogueCatalog.DIALOGUE_LIA_PLATFORM
	if next_lia_dialogue != _lia_dialogue_id:
		_lia_dialogue_id = next_lia_dialogue
		_lia.set_dialogue_id(next_lia_dialogue)

	var next_ines_dialogue: StringName = PrototypeDialogueCatalog.DIALOGUE_INES_WAITING
	if _letter_delivered:
		next_ines_dialogue = (
			PrototypeDialogueCatalog.DIALOGUE_INES_CLAIMED
			if _mission_claimed
			else PrototypeDialogueCatalog.DIALOGUE_INES_DELIVERED
		)
	if next_ines_dialogue != _ines_dialogue_id:
		_ines_dialogue_id = next_ines_dialogue
		ines.set_dialogue_id(next_ines_dialogue)


func _on_checkpoint_restored(_station_name: String) -> void:
	reset_delivery(false)
