extends Node

class_name PrototypeCheckpointRecovery

## Coordinates manual checkpoint returns and post-derailment recovery.

signal recovery_completed(checkpoint: Dictionary[String, Variant])

const DERAILMENT_RECOVERY_DELAY_SECONDS: float = 1.0

@export var train_motion: PrototypeTrainMotion
@export var freight_train: PrototypeFreightTrain
@export var player: PrototypePlayer

var _derailment_recovery_pending: bool = false
var _recovery_completion_pending: bool = false
var _pending_recovery_checkpoint: Dictionary[String, Variant] = {}


func _ready() -> void:
	if (
		is_instance_valid(train_motion)
		and not train_motion.derailment_occurred.is_connected(_on_train_derailed)
	):
		train_motion.derailment_occurred.connect(_on_train_derailed)
	if (
		is_instance_valid(train_motion)
		and not train_motion.checkpoint_restored.is_connected(_on_checkpoint_restored)
	):
		train_motion.checkpoint_restored.connect(_on_checkpoint_restored)


func _on_checkpoint_restored(station_name: String) -> void:
	if not _recovery_completion_pending:
		return

	if str(_pending_recovery_checkpoint.get("station_name", "")) != station_name:
		_recovery_completion_pending = false
		_pending_recovery_checkpoint.clear()
		return

	var completed_checkpoint: Dictionary[String, Variant] = (
		_pending_recovery_checkpoint.duplicate(true)
	)
	_recovery_completion_pending = false
	_pending_recovery_checkpoint.clear()
	recovery_completed.emit(completed_checkpoint)


func _on_train_derailed() -> void:
	if _derailment_recovery_pending:
		return

	_derailment_recovery_pending = true
	_recover_after_derailment()


func _recover_after_derailment() -> void:
	await get_tree().create_timer(DERAILMENT_RECOVERY_DELAY_SECONDS, false).timeout
	_derailment_recovery_pending = false
	if not is_instance_valid(train_motion) or not train_motion.is_derailed():
		return
	if not restore_last_station_checkpoint():
		push_warning(
			"Checkpoint recovery failed after derailment; the train remains immobilized."
		)


## Restores the train, cargo approach, player, and block state from the last station checkpoint.
func restore_last_station_checkpoint() -> bool:
	if (
		not is_instance_valid(train_motion)
		or not is_instance_valid(freight_train)
		or not is_instance_valid(player)
		or _recovery_completion_pending
	):
		return false
	if (
		player.train_motion != train_motion
		or not train_motion.checkpoint_restored.is_connected(
			player.move_to_checkpoint_spawn
		)
	):
		return false

	var checkpoint: Dictionary[String, Variant] = (
		train_motion.get_last_station_checkpoint()
	)
	if not train_motion.can_restore_station_checkpoint(checkpoint):
		return false

	var checkpoint_route_distance: float = float(checkpoint.get("route_distance", -1.0))
	if (
		freight_train.route_motion != train_motion
		or not freight_train.can_restore_for_checkpoint(checkpoint_route_distance)
	):
		return false

	if not freight_train.restore_for_checkpoint(checkpoint_route_distance):
		return false
	if not train_motion.restore_station_checkpoint(checkpoint):
		return false

	_pending_recovery_checkpoint = checkpoint.duplicate(true)
	_recovery_completion_pending = true
	return true
