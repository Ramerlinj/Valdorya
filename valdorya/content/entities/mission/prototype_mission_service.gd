extends Node3D

class_name PrototypeMissionService

## Tracks the first mission states (available, active, completed, claimed) and the shared fund.

signal mission_state_changed(state: MissionState)
signal money_changed(amount: int)
signal reward_claimed(amount: int)

enum MissionState {
	AVAILABLE,
	ACTIVE,
	COMPLETED,
	CLAIMED,
}

const MISSION_TITLE: String = "La carta que esperaba la vía"
const REWARD_MONEY: int = 120

@export var player: PrototypePlayer
@export var delivery: PrototypeFirstDeliveryService
@export var train_motion: PrototypeTrainMotion
@export var starting_money: int = 0

var _state: MissionState = MissionState.AVAILABLE
var _shared_money: int = 0


func _ready() -> void:
	if (
		not is_instance_valid(player)
		or not is_instance_valid(delivery)
		or not is_instance_valid(train_motion)
	):
		push_error("PrototypeMissionService requires player, delivery, and train references.")
		set_physics_process(false)
		return

	if not delivery.delivery_completed.is_connected(_on_delivery_completed):
		delivery.delivery_completed.connect(_on_delivery_completed)
	if not player.dialogue_panel.option_selected.is_connected(_on_option_selected):
		player.dialogue_panel.option_selected.connect(_on_option_selected)
	if not train_motion.checkpoint_restored.is_connected(_on_checkpoint_restored):
		train_motion.checkpoint_restored.connect(_on_checkpoint_restored)
	reset_mission(true)


## Returns the current mission state.
func get_mission_state() -> MissionState:
	return _state


## Returns the shared crew fund in coins.
func get_shared_money() -> int:
	return _shared_money


## Returns the reward granted by the first mission.
func get_reward_amount() -> int:
	return REWARD_MONEY


## Returns the current objective text shown in the HUD.
func get_objective_text() -> String:
	match _state:
		MissionState.AVAILABLE:
			return (
				"Misión: %s · Habla con Lía a bordo para aceptar la entrega."
				% MISSION_TITLE
			)
		MissionState.ACTIVE:
			return (
				"Misión: %s · Lleva la carta de Mara a Inés en Pinoazul."
				% MISSION_TITLE
			)
		MissionState.COMPLETED:
			return (
				"Misión: %s · Completada. Cobra %d monedas con Inés."
				% [MISSION_TITLE, REWARD_MONEY]
			)
		MissionState.CLAIMED:
			return (
				"Misión cobrada: %s (+%d monedas)."
				% [MISSION_TITLE, REWARD_MONEY]
			)
	return ""


## Returns the shared-fund line shown in the HUD.
func get_fund_text() -> String:
	return "Fondo: %d monedas" % _shared_money


## Accepts the first mission when it is still available.
func accept_mission() -> bool:
	if _state != MissionState.AVAILABLE:
		return false
	_state = MissionState.ACTIVE
	_refresh_ui()
	mission_state_changed.emit(_state)
	return true


## Completes the first mission after delivery; accepts it implicitly if needed.
func complete_mission() -> bool:
	if _state == MissionState.AVAILABLE:
		accept_mission()
	if _state != MissionState.ACTIVE:
		return false
	_state = MissionState.COMPLETED
	_refresh_ui()
	mission_state_changed.emit(_state)
	return true


## Claims the reward once completed, adding it to the shared fund.
func claim_mission() -> int:
	if _state != MissionState.COMPLETED:
		return 0
	_state = MissionState.CLAIMED
	_shared_money += REWARD_MONEY
	if is_instance_valid(delivery):
		delivery.set_mission_claimed(true)
	_refresh_ui()
	money_changed.emit(_shared_money)
	reward_claimed.emit(REWARD_MONEY)
	mission_state_changed.emit(_state)
	return REWARD_MONEY


## Restores the mission state on a fresh run or checkpoint while preserving the fund.
func reset_mission(reset_money: bool = false) -> void:
	_state = MissionState.AVAILABLE
	if reset_money:
		_shared_money = starting_money
	if is_instance_valid(delivery):
		delivery.set_mission_claimed(false)
	_refresh_ui()
	mission_state_changed.emit(_state)
	if reset_money:
		money_changed.emit(_shared_money)


func _refresh_ui() -> void:
	if not is_instance_valid(player):
		return
	player.set_mission_status_text(get_objective_text())
	player.set_fund_text(get_fund_text())


func _on_delivery_completed(_delivery_count: int) -> void:
	complete_mission()


func _on_option_selected(
	_dialogue_id: StringName,
	_line_id: StringName,
	_option_index: int,
	action_id: StringName
) -> void:
	if action_id == PrototypeDialogueCatalog.ACTION_ACCEPT_LETTER_MISSION:
		accept_mission()
	elif action_id == PrototypeDialogueCatalog.ACTION_CLAIM_LETTER_MISSION:
		claim_mission()


func _on_checkpoint_restored(_station_name: String) -> void:
	reset_mission(false)
