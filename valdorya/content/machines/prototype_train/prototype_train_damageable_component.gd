extends Node

class_name PrototypeTrainDamageableComponent

## Tracks a train part's integrity and exposes a repair operation for later repair gameplay.

signal integrity_changed(current_integrity: float, maximum_integrity: float)

@export var component_display_name: String = "Component"
@export_range(1.0, 100.0, 1.0) var maximum_integrity: float = 100.0
@export_range(0.0, 100.0, 1.0) var current_integrity: float = 100.0


func _ready() -> void:
	current_integrity = clampf(current_integrity, 0.0, maximum_integrity)


## Applies damage and reports whether the component's integrity changed.
func apply_damage(damage_amount: float) -> bool:
	if damage_amount <= 0.0:
		return false

	var next_integrity: float = maxf(current_integrity - damage_amount, 0.0)
	if is_equal_approx(next_integrity, current_integrity):
		return false

	current_integrity = next_integrity
	integrity_changed.emit(current_integrity, maximum_integrity)
	return true


## Restores full integrity; a future repair interaction can call this method.
func repair() -> bool:
	if is_equal_approx(current_integrity, maximum_integrity):
		return false

	current_integrity = maximum_integrity
	integrity_changed.emit(current_integrity, maximum_integrity)
	return true


## Reports whether this component has lost integrity.
func is_damaged() -> bool:
	return current_integrity < maximum_integrity


## Returns a concise cockpit message when the component is damaged.
func get_status_text() -> String:
	if not is_damaged():
		return ""

	var integrity_percent: int = roundi(current_integrity / maximum_integrity * 100.0)
	return "AVERÍA: %s (%d%%)" % [component_display_name.to_upper(), integrity_percent]
