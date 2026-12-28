extends Interactable

class_name PrototypeLever

## Toggleable lever used to verify first-person interaction.

signal state_changed(is_active: bool)

const ACTIVE_COLOR: Color = Color(0.28, 0.82, 0.48, 1.0)
const INACTIVE_COLOR: Color = Color(0.82, 0.32, 0.24, 1.0)

@export var handle_pivot: Node3D
@export var indicator: MeshInstance3D
@export var status_label: Label3D

var _is_active: bool = false
var _indicator_material: StandardMaterial3D = StandardMaterial3D.new()


func _ready() -> void:
	if not is_instance_valid(handle_pivot) or not is_instance_valid(indicator) or not is_instance_valid(status_label):
		push_error("PrototypeLever requires HandlePivot, Indicator, and StatusLabel references.")
		return

	_indicator_material.emission_enabled = true
	_indicator_material.emission_energy_multiplier = 1.5
	indicator.material_override = _indicator_material
	_update_visual_state()


func interact(_interactor: Node3D) -> void:
	_is_active = not _is_active
	_update_visual_state()
	state_changed.emit(_is_active)


func _update_visual_state() -> void:
	var handle_angle_degrees: float = -25.0 if _is_active else 25.0
	var state_color: Color = ACTIVE_COLOR if _is_active else INACTIVE_COLOR

	handle_pivot.rotation.z = deg_to_rad(handle_angle_degrees)
	_indicator_material.albedo_color = state_color
	_indicator_material.emission = state_color
	status_label.text = "ACTIVA" if _is_active else "EN ESPERA"
