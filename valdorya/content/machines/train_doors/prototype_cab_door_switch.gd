extends Interactable

class_name PrototypeCabDoorSwitch

## Cab switch that opens, closes, or confirms the doors of one side.

const LED_CLOSED_COLOR: Color = Color(0.86, 0.32, 0.24, 1.0)
const LED_OPEN_COLOR: Color = Color(0.3, 0.84, 0.5, 1.0)
const LED_TRANSITION_COLOR: Color = Color(0.95, 0.68, 0.24, 1.0)
const LED_CONFIRMED_COLOR: Color = Color(0.32, 0.78, 0.88, 1.0)
const HANDLE_OPEN_ANGLE: float = -28.0
const HANDLE_CLOSED_ANGLE: float = 28.0

@export var doors: PrototypeTrainDoors
@export_enum("Izquierda", "Derecha") var side: int = PrototypeTrainDoors.SIDE_LEFT
@export var handle_pivot: Node3D
@export var indicator: MeshInstance3D
@export var status_label: Label3D

var _indicator_material: StandardMaterial3D = StandardMaterial3D.new()


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	if (
		not is_instance_valid(doors)
		or not is_instance_valid(handle_pivot)
		or not is_instance_valid(indicator)
		or not is_instance_valid(status_label)
	):
		push_error("PrototypeCabDoorSwitch requires doors, handle, indicator, and label references.")
		return

	_indicator_material.emission_enabled = true
	_indicator_material.emission_energy_multiplier = 2.0
	_indicator_material.roughness = 0.3
	indicator.material_override = _indicator_material
	if not doors.interlock_status_changed.is_connected(refresh):
		doors.interlock_status_changed.connect(refresh)
	refresh()


## Refreshes the prompt, handle pose, indicator, and label from the door state.
func refresh() -> void:
	if not is_instance_valid(doors):
		return
	prompt_text = doors.get_side_door_prompt(side)
	var is_open: bool = doors.are_doors_open(side)
	handle_pivot.rotation.x = deg_to_rad(
		HANDLE_OPEN_ANGLE if is_open else HANDLE_CLOSED_ANGLE
	)
	status_label.text = (
		"IZQ" if side == PrototypeTrainDoors.SIDE_LEFT else "DER"
	)
	var indicator_color: Color = _get_indicator_color()
	_indicator_material.albedo_color = indicator_color
	_indicator_material.emission = indicator_color


## Operates the doors of this switch's side.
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
