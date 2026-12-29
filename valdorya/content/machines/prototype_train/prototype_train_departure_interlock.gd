extends Node3D

class_name PrototypeTrainDepartureInterlock

## Base interface for systems that can hold a train at a station until departure is safe.

signal interlock_status_changed


## Reports whether station departure is currently prevented by this interlock.
func is_departure_blocked() -> bool:
	return false


## Restores interlock state after a checkpoint return; at_station is true at a station checkpoint.
func restore_for_checkpoint(_at_station: bool) -> void:
	pass


## Returns a short status line for the cab control panel, or an empty string to hide it.
func get_control_panel_status_text() -> String:
	return ""
