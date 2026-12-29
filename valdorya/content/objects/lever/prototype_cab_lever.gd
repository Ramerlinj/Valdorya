extends Interactable

class_name PrototypeCabLever

## Physical cab lever for throttle notches/dragging or the latched emergency brake.

const MODE_THROTTLE: int = 0
const MODE_BRAKE: int = 1
const THROTTLE_REST_ANGLE: float = 35.0
const THROTTLE_FULL_ANGLE: float = -35.0
const BRAKE_REST_ANGLE: float = -20.0
const BRAKE_APPLIED_ANGLE: float = 35.0
const ACTIVE_GREEN: Color = Color(0.3, 0.84, 0.5, 1.0)
const ACTIVE_RED: Color = Color(0.92, 0.32, 0.24, 1.0)
const IDLE_COLOR: Color = Color(0.3, 0.33, 0.35, 1.0)
const HANDLE_FOLLOW_RATE: float = 12.0
const DRAG_SPEED_PER_PIXEL: float = 0.03

@export_enum("Marcha", "Freno") var mode: int = MODE_THROTTLE
@export var train_motion: PrototypeTrainMotion
@export var handle_pivot: Node3D
@export var indicator: MeshInstance3D
@export var status_label: Label3D

var _indicator_material: StandardMaterial3D = StandardMaterial3D.new()
var _target_angle: float = 0.0
var _is_dragging: bool = false


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	if (
		not is_instance_valid(train_motion)
		or not is_instance_valid(handle_pivot)
		or not is_instance_valid(indicator)
		or not is_instance_valid(status_label)
	):
		push_error("PrototypeCabLever requires train, handle, indicator, and label references.")
		set_process(false)
		return

	_indicator_material.emission_enabled = true
	_indicator_material.emission_energy_multiplier = 2.0
	_indicator_material.roughness = 0.3
	indicator.material_override = _indicator_material
	if not train_motion.target_speed_changed.is_connected(_on_train_state_changed):
		train_motion.target_speed_changed.connect(_on_train_state_changed)
	if not train_motion.travel_speed_changed.is_connected(_on_train_state_changed):
		train_motion.travel_speed_changed.connect(_on_train_state_changed)
	if not train_motion.emergency_brake_changed.is_connected(_on_emergency_brake_changed):
		train_motion.emergency_brake_changed.connect(_on_emergency_brake_changed)
	if not train_motion.route_status_changed.is_connected(_on_route_status_changed):
		train_motion.route_status_changed.connect(_on_route_status_changed)
	if not train_motion.derailment_occurred.is_connected(_on_train_event):
		train_motion.derailment_occurred.connect(_on_train_event)
	if not train_motion.checkpoint_restored.is_connected(_on_checkpoint_restored):
		train_motion.checkpoint_restored.connect(_on_checkpoint_restored)
	if (
		is_instance_valid(train_motion.departure_interlock)
		and not train_motion.departure_interlock.interlock_status_changed.is_connected(
			refresh
		)
	):
		train_motion.departure_interlock.interlock_status_changed.connect(refresh)
	refresh()
	handle_pivot.rotation.x = _target_angle


func _process(delta: float) -> void:
	if not is_instance_valid(handle_pivot):
		return
	handle_pivot.rotation.x = lerp_angle(
		handle_pivot.rotation.x,
		_target_angle,
		clampf(delta * HANDLE_FOLLOW_RATE, 0.0, 1.0)
	)


## Updates prompt, label, indicator, and target handle angle from the train state.
func refresh() -> void:
	if not is_instance_valid(train_motion):
		return
	var indicator_color: Color = IDLE_COLOR
	if mode == MODE_THROTTLE:
		var target_speed: float = train_motion.get_target_speed()
		var throttle_ratio: float = clampf(
			target_speed / PrototypeTrainMotion.MAX_TRAVEL_SPEED,
			0.0,
			1.0
		)
		_target_angle = deg_to_rad(
			lerpf(THROTTLE_REST_ANGLE, THROTTLE_FULL_ANGLE, throttle_ratio)
		)
		prompt_text = (
			"Suelta para fijar la marcha" if _is_dragging else _get_throttle_prompt()
		)
		status_label.text = "MARCHA\n%d km/h" % roundi(target_speed * 3.6)
		if target_speed > 0.001:
			indicator_color = ACTIVE_GREEN
	else:
		var brake_engaged: bool = train_motion.is_emergency_brake_engaged()
		_target_angle = deg_to_rad(
			BRAKE_APPLIED_ANGLE if brake_engaged else BRAKE_REST_ANGLE
		)
		var brake_prompt: String = "Aplicar freno de emergencia"
		if brake_engaged:
			brake_prompt = "Quitar freno de emergencia"
		elif train_motion.is_derailed():
			brake_prompt = "Descarrilado"
		prompt_text = brake_prompt
		status_label.text = (
			"FRENO\nAPLICADO" if brake_engaged else "FRENO\nLIBRE"
		)
		if brake_engaged:
			indicator_color = ACTIVE_RED
	_indicator_material.albedo_color = indicator_color
	_indicator_material.emission = indicator_color


## Operates the lever with E: throttle notch or emergency brake toggle.
func interact(_interactor: Node3D) -> void:
	if not is_instance_valid(train_motion):
		return
	if mode == MODE_THROTTLE:
		train_motion.increase_target_speed()
	else:
		train_motion.toggle_emergency_brake()
	refresh()


## Starts click-dragging the throttle lever with vertical mouse motion.
func begin_drag() -> bool:
	if not is_instance_valid(train_motion):
		return false
	if mode != MODE_THROTTLE or not train_motion.can_adjust_lever_speed():
		return false
	_is_dragging = true
	refresh()
	return true


## Stops the current click-drag and restores the normal prompt.
func end_drag() -> void:
	if not _is_dragging:
		return
	_is_dragging = false
	refresh()


## Reports whether the throttle lever is currently being dragged.
func is_dragging() -> bool:
	return _is_dragging


## Adjusts the requested speed from captured mouse Y motion (up increases speed).
func drag_by_mouse(relative_y: float) -> void:
	if not _is_dragging or not is_instance_valid(train_motion):
		return
	var requested_speed: float = clampf(
		train_motion.get_target_speed() - relative_y * DRAG_SPEED_PER_PIXEL,
		0.0,
		PrototypeTrainMotion.MAX_TRAVEL_SPEED
	)
	if train_motion.set_target_speed_from_lever(requested_speed):
		refresh()


func _get_throttle_prompt() -> String:
	if train_motion.is_emergency_brake_engaged():
		return "Freno de emergencia aplicado"
	if train_motion.is_derailed():
		return "Descarrilado"
	if train_motion.is_waiting_for_freight_clear():
		return "Espera a que despeje el tren de carga"
	if train_motion.is_station_departure_blocked():
		return "Salida bloqueada · usa el control de puertas"
	if train_motion.is_route_complete():
		return "Recorrido terminado"
	return "Aumentar velocidad · clic y arrastra"


func _on_train_state_changed(_speed: float) -> void:
	refresh()


func _on_emergency_brake_changed(_is_engaged: bool) -> void:
	refresh()


func _on_route_status_changed(_status: String) -> void:
	refresh()


func _on_train_event() -> void:
	refresh()


func _on_checkpoint_restored(_station_name: String) -> void:
	refresh()
