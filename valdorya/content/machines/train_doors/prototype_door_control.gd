extends Interactable

class_name PrototypeDoorControl

## Wall-mounted door control for one side, usable from inside the wagon or the platform.

const LED_CLOSED_COLOR: Color = Color(0.86, 0.32, 0.24, 1.0)
const LED_OPEN_COLOR: Color = Color(0.3, 0.84, 0.5, 1.0)
const LED_TRANSITION_COLOR: Color = Color(0.95, 0.68, 0.24, 1.0)
const LED_CONFIRMED_COLOR: Color = Color(0.32, 0.78, 0.88, 1.0)

@export var doors: PrototypeTrainDoors
@export_enum("Izquierda", "Derecha") var side: int = PrototypeTrainDoors.SIDE_LEFT
@export var doorway_shape: CollisionShape3D
@export var interior_indicator: MeshInstance3D
@export var exterior_indicator: MeshInstance3D

var _indicator_material: StandardMaterial3D = StandardMaterial3D.new()


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	if not is_instance_valid(doors):
		doors = get_parent() as PrototypeTrainDoors
	if not is_instance_valid(doors) or not is_instance_valid(doorway_shape):
		push_error(
			"PrototypeDoorControl requires a PrototypeTrainDoors reference and doorway shape."
		)
		return

	_indicator_material.emission_enabled = true
	_indicator_material.emission_energy_multiplier = 2.0
	_indicator_material.roughness = 0.3
	if is_instance_valid(interior_indicator):
		interior_indicator.material_override = _indicator_material
	if is_instance_valid(exterior_indicator):
		exterior_indicator.material_override = _indicator_material
	refresh()


## Updates the prompt and indicator from the parent door state for this side.
func refresh() -> void:
	if not is_instance_valid(doors):
		return
	prompt_text = doors.get_door_prompt(side)
	doorway_shape.disabled = doors.are_doors_open(side)
	var indicator_color: Color = _get_indicator_color()
	_indicator_material.albedo_color = indicator_color
	_indicator_material.emission = indicator_color


## Operates this side's doors through the shared station departure sequence.
func interact(_interactor: Node3D) -> void:
	if not is_instance_valid(doors):
		return
	doors.activate_door_control(side)


func _get_indicator_color() -> Color:
	if doors.are_doors_open(side):
		return LED_OPEN_COLOR
	if side == PrototypeTrainDoors.SIDE_LEFT and doors.is_station_service_active():
		if doors.is_departure_confirmed():
			return LED_CONFIRMED_COLOR
		if doors.get_status_text(side) == PrototypeTrainDoors.STATUS_CLOSING:
			return LED_TRANSITION_COLOR
		if doors.get_status_text(side) == PrototypeTrainDoors.STATUS_AWAITING_CONFIRMATION:
			return LED_TRANSITION_COLOR
	return LED_CLOSED_COLOR
