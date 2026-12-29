extends Node3D

class_name PrototypeFirstLantern

## First local lantern of Pinoazul; stays dark until the first delivery activates it.

signal lantern_activated

const STATUS_DARK: String = "FAROL APAGADO"
const STATUS_LIT: String = "FAROL ENCENDIDO"
const GLASS_DARK: Color = Color(0.22, 0.2, 0.16, 1.0)
const GLASS_LIT: Color = Color(1.0, 0.72, 0.28, 1.0)
const GLASS_EMISSION: Color = Color(1.0, 0.62, 0.18, 1.0)
const LIGHT_COLOR: Color = Color(1.0, 0.74, 0.36, 1.0)
const LIT_LIGHT_ENERGY: float = 2.4
const LIT_EMISSION_ENERGY: float = 2.2

@export var glass_mesh: MeshInstance3D
@export var lantern_light: OmniLight3D
@export var status_label: Label3D

var _is_active: bool = false
var _glass_material: StandardMaterial3D = StandardMaterial3D.new()


func _ready() -> void:
	if (
		not is_instance_valid(glass_mesh)
		or not is_instance_valid(lantern_light)
		or not is_instance_valid(status_label)
	):
		push_error("PrototypeFirstLantern requires glass, light, and status label references.")
		return
	_glass_material.emission_enabled = true
	_glass_material.roughness = 0.25
	glass_mesh.material_override = _glass_material
	lantern_light.light_color = LIGHT_COLOR
	reset()


## Reports whether the lantern is currently lit.
func is_active() -> bool:
	return _is_active


## Lights the lantern and its warm local light.
func activate() -> void:
	if _is_active:
		return
	_is_active = true
	_apply_state()
	lantern_activated.emit()


## Restores the unlit state after a checkpoint return.
func reset() -> void:
	_is_active = false
	_apply_state()


func _apply_state() -> void:
	_glass_material.albedo_color = GLASS_LIT if _is_active else GLASS_DARK
	_glass_material.emission = GLASS_EMISSION if _is_active else Color(0, 0, 0, 1)
	_glass_material.emission_energy_multiplier = (
		LIT_EMISSION_ENERGY if _is_active else 0.0
	)
	lantern_light.visible = _is_active
	lantern_light.light_energy = LIT_LIGHT_ENERGY if _is_active else 0.0
	status_label.text = STATUS_LIT if _is_active else STATUS_DARK
	status_label.modulate = (
		Color(1.0, 0.85, 0.5, 1.0) if _is_active else Color(0.66, 0.64, 0.6, 1.0)
	)
