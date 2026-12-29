extends CharacterBody3D

class_name PrototypePlayer

## First-person controller for the greybox wagon prototype.

const GRAVITY: float = 18.0
const TRAIN_SWAY_FULL_SPEED: float = 0.8
const TRAIN_SWAY_HIGH_SPEED_CUTOFF: float = 3.0
const TRAIN_SWAY_FREQUENCY_HZ: float = 1.1
const TRAIN_SWAY_BLEND_RATE: float = 4.0
const TRAIN_SWAY_VERTICAL_METERS: float = 0.018
const TRAIN_SWAY_LATERAL_METERS: float = 0.01
const TRAIN_SWAY_ROLL_RADIANS: float = 0.012
const SPEED_WARNING_SWAY_LATERAL_METERS: float = 0.018
const SPEED_WARNING_SWAY_VERTICAL_METERS: float = 0.012
const SPEED_WARNING_SWAY_ROLL_RADIANS: float = 0.018
const INTERACTION_REACH_OFFSET: Vector3 = Vector3(0.0, -0.02, -0.16)
const INTERACTION_REACH_DURATION: float = 0.1
const INTERACTION_RETURN_DURATION: float = 0.14
const TRAIN_CONTROL_LOCAL_MIN_Z: float = -15.5
const TRAIN_CONTROL_LOCAL_MAX_Z: float = -12.5
const TRAIN_CONTROL_MAX_LOCAL_X: float = 1.3
const CHECKPOINT_PLAYER_LOCAL_OFFSET: Vector3 = Vector3(0.0, 0.0, 2.2)
const FALL_RECOVERY_Y: float = -3.0

@export_range(0.5, 8.0, 0.1) var movement_speed: float = 4.5
@export_range(2.0, 10.0, 0.1) var jump_velocity: float = 5.5
@export_range(0.0005, 0.01, 0.0001) var mouse_sensitivity: float = 0.0025
@export_range(0.5, 5.0, 0.1) var interaction_distance: float = 3.5
@export var train_sway_enabled: bool = true
@export var head: Node3D
@export var interaction_ray: RayCast3D
@export var interaction_tool: Node3D
@export var interaction_prompt: Label
@export var train_speed_label: Label
@export var route_status_label: Label
@export var mission_label: Label
@export var fund_label: Label
@export var stop_guidance_label: Label
@export var damage_status_label: Label
@export var speed_advisory_label: Label
@export var pause_menu: PrototypePauseMenu
@export var dialogue_panel: PrototypeDialoguePanel
@export var train_motion: PrototypeTrainMotion

var _camera_pitch: float = 0.0
var _dialogue_open: bool = false
var _dragged_cab_lever: PrototypeCabLever = null
var _current_interactable: Interactable = null
var _head_rest_position: Vector3 = Vector3.ZERO
var _head_rest_roll: float = 0.0
var _train_sway_phase: float = 0.0
var _train_sway_factor: float = 0.0
var _interaction_tool_rest_position: Vector3 = Vector3.ZERO
var _interaction_tool_tween: Tween = null
var _checkpoint_platform_carry_suppressed: bool = false
var _saved_platform_floor_layers: int = 0
var _airborne_carry_velocity: Vector3 = Vector3.ZERO


func _ready() -> void:
	if (
		not is_instance_valid(head)
		or not is_instance_valid(interaction_ray)
		or not is_instance_valid(interaction_tool)
		or not is_instance_valid(interaction_prompt)
		or not is_instance_valid(train_speed_label)
		or not is_instance_valid(route_status_label)
		or not is_instance_valid(mission_label)
		or not is_instance_valid(fund_label)
		or not is_instance_valid(stop_guidance_label)
		or not is_instance_valid(damage_status_label)
		or not is_instance_valid(speed_advisory_label)
		or not is_instance_valid(pause_menu)
		or not is_instance_valid(dialogue_panel)
	):
		push_error(
			"PrototypePlayer requires Head, interaction references, HUD labels, PauseMenu, and DialoguePanel."
		)
		set_process(false)
		set_physics_process(false)
		set_process_unhandled_input(false)
		return

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	interaction_ray.add_exception(self)
	interaction_ray.target_position = Vector3(0.0, 0.0, -interaction_distance)
	interaction_tool.visible = false
	_interaction_tool_rest_position = interaction_tool.position
	interaction_prompt.text = ""
	pause_menu.sway_enabled_changed.connect(_on_sway_enabled_changed)
	pause_menu.visibility_changed.connect(_on_pause_menu_visibility_changed)
	dialogue_panel.dialogue_closed.connect(_on_dialogue_closed)
	train_sway_enabled = pause_menu.is_sway_enabled()
	_head_rest_position = head.position
	_head_rest_roll = head.rotation.z
	if is_instance_valid(train_motion):
		train_motion.travel_speed_changed.connect(_on_train_speed_changed)
		train_motion.route_status_changed.connect(_on_route_status_changed)
		train_motion.checkpoint_restored.connect(move_to_checkpoint_spawn)
		train_motion.speed_advisory_changed.connect(_on_speed_advisory_changed)
		train_motion.stop_guidance_changed.connect(_on_stop_guidance_changed)
		if is_instance_valid(train_motion.damageable_component):
			train_motion.damageable_component.integrity_changed.connect(
				_on_train_component_integrity_changed
			)
		_on_train_speed_changed(train_motion.travel_speed)
		_on_route_status_changed(train_motion.get_route_status())
		_on_stop_guidance_changed(
			train_motion.get_stop_guidance_text(),
			train_motion.get_stop_guidance_severity()
		)
		_on_speed_advisory_changed(
			train_motion.get_speed_advisory_text(),
			train_motion.get_speed_advisory_severity()
		)
	_update_train_damage_status()


func _process(delta: float) -> void:
	_update_train_sway(delta)
	_update_interaction_target()


func _update_interaction_target() -> void:
	interaction_ray.force_raycast_update()
	if _dialogue_open:
		_current_interactable = null
		interaction_prompt.text = ""
		return
	_current_interactable = null
	var collider: Object = interaction_ray.get_collider()
	if collider is PrototypeCabLever and (collider as PrototypeCabLever).is_dragging():
		_current_interactable = collider as Interactable
		interaction_prompt.text = "Arrastra arriba/abajo para regular la marcha"
		return
	if collider is Interactable:
		_current_interactable = collider as Interactable
		interaction_prompt.text = "[E] " + _current_interactable.prompt_text
		return
	if (
		is_instance_valid(train_motion)
		and _is_near_driver_controls()
		and train_motion.is_derailed()
	):
		interaction_prompt.text = "Descarrilado · recuperando el tren"
		return
	if (
		is_instance_valid(train_motion)
		and _is_near_driver_controls()
		and train_motion.is_waiting_for_freight_clear()
	):
		interaction_prompt.text = "Espera a que el tren de carga despeje la vía"
		return
	if _is_near_driver_controls():
		if not train_motion.has_route():
			interaction_prompt.text = "Ruta no disponible"
		elif train_motion.is_waiting_for_freight_clear():
			interaction_prompt.text = "Espera a que el tren de carga despeje la vía"
		elif train_motion.is_station_departure_blocked():
			interaction_prompt.text = "Completa la secuencia de puertas en el control"
		elif train_motion.is_route_complete():
			interaction_prompt.text = (
				"Recorrido terminado · " + train_motion.get_route_status()
			)
		else:
			interaction_prompt.text = "Palancas de cabina con [E] · R/F"
	else:
		interaction_prompt.text = ""


func _on_train_speed_changed(speed: float) -> void:
	train_speed_label.text = "Velocidad: %d km/h" % roundi(speed * 3.6)


func _on_stop_guidance_changed(guidance: String, severity: int) -> void:
	stop_guidance_label.text = guidance
	stop_guidance_label.visible = not guidance.is_empty()
	match severity:
		1:
			stop_guidance_label.add_theme_color_override(
				"font_color",
				Color(1.0, 0.82, 0.35, 1.0)
			)
		2:
			stop_guidance_label.add_theme_color_override(
				"font_color",
				Color(1.0, 0.32, 0.22, 1.0)
			)
		3:
			stop_guidance_label.add_theme_color_override(
				"font_color",
				Color(1.0, 0.24, 0.2, 1.0)
			)
		_:
			stop_guidance_label.add_theme_color_override(
				"font_color",
				Color(0.76, 0.9, 1.0, 1.0)
			)


func _on_route_status_changed(status: String) -> void:
	route_status_label.text = status
	# Stop guidance already shows the next station and distance while en route.
	route_status_label.visible = not status.begins_with("Próxima estación:")


## Moves the player to the safe cab spawn after the train restores its checkpoint.
func move_to_checkpoint_spawn(_station_name: String) -> void:
	if not is_instance_valid(train_motion):
		return

	close_dialogue()
	_end_lever_drag()
	global_position = train_motion.to_global(CHECKPOINT_PLAYER_LOCAL_OFFSET)
	velocity = Vector3.ZERO
	if not _checkpoint_platform_carry_suppressed:
		_saved_platform_floor_layers = platform_floor_layers
	_checkpoint_platform_carry_suppressed = true
	platform_floor_layers = 0
	_current_interactable = null
	if is_instance_valid(_interaction_tool_tween):
		_interaction_tool_tween.kill()
		_interaction_tool_tween = null
	_hide_interaction_tool()
	_update_train_damage_status()
	_update_interaction_target()


func _on_speed_advisory_changed(advisory: String, severity: int) -> void:
	speed_advisory_label.text = advisory
	speed_advisory_label.visible = not advisory.is_empty()
	match severity:
		1:
			speed_advisory_label.add_theme_color_override(
				"font_color",
				Color(1.0, 0.8, 0.25, 1.0)
			)
		2:
			speed_advisory_label.add_theme_color_override(
				"font_color",
				Color(1.0, 0.52, 0.18, 1.0)
			)
		3:
			speed_advisory_label.add_theme_color_override(
				"font_color",
				Color(1.0, 0.24, 0.2, 1.0)
			)
		_:
			speed_advisory_label.add_theme_color_override(
				"font_color",
				Color(0.76, 0.9, 1.0, 1.0)
			)


func _on_train_component_integrity_changed(
	_current_integrity: float,
	_maximum_integrity: float
) -> void:
	_update_train_damage_status()


func _update_train_damage_status() -> void:
	if (
		not is_instance_valid(damage_status_label)
		or not is_instance_valid(train_motion)
		or not is_instance_valid(train_motion.damageable_component)
	):
		return

	damage_status_label.text = train_motion.damageable_component.get_status_text()
	damage_status_label.visible = not damage_status_label.text.is_empty()


func _is_near_driver_controls() -> bool:
	if not is_instance_valid(train_motion):
		return false

	var train_local_position: Vector3 = train_motion.to_local(global_position)
	return (
		absf(train_local_position.x) <= TRAIN_CONTROL_MAX_LOCAL_X
		and train_local_position.z >= TRAIN_CONTROL_LOCAL_MIN_Z
		and train_local_position.z <= TRAIN_CONTROL_LOCAL_MAX_Z
	)


func _update_train_sway(delta: float) -> void:
	var platform_speed: float = get_platform_velocity().length() if is_on_floor() else 0.0
	var target_sway_factor: float = _get_speed_sway_factor(platform_speed)
	var warning_sway_factor: float = _get_speed_warning_sway_factor()
	if not train_sway_enabled or platform_speed >= TRAIN_SWAY_HIGH_SPEED_CUTOFF:
		_train_sway_factor = 0.0
	else:
		var blend_weight: float = 1.0 - exp(-delta * TRAIN_SWAY_BLEND_RATE)
		_train_sway_factor = lerpf(_train_sway_factor, target_sway_factor, blend_weight)
	if not train_sway_enabled:
		warning_sway_factor = 0.0

	_train_sway_phase = fposmod(
		_train_sway_phase + delta * TAU * TRAIN_SWAY_FREQUENCY_HZ,
		TAU
	)

	var lateral_motion: float = (
		sin(_train_sway_phase)
		* (
			TRAIN_SWAY_LATERAL_METERS * _train_sway_factor
			+ SPEED_WARNING_SWAY_LATERAL_METERS * warning_sway_factor
		)
	)
	var vertical_motion: float = (
		sin(_train_sway_phase)
		* (
			TRAIN_SWAY_VERTICAL_METERS * _train_sway_factor
			+ SPEED_WARNING_SWAY_VERTICAL_METERS * warning_sway_factor
		)
	)
	var roll_motion: float = (
		cos(_train_sway_phase)
		* (
			TRAIN_SWAY_ROLL_RADIANS * _train_sway_factor
			+ SPEED_WARNING_SWAY_ROLL_RADIANS * warning_sway_factor
		)
	)

	head.position = (
		_head_rest_position + Vector3(lateral_motion, vertical_motion, 0.0)
	)
	head.rotation.z = _head_rest_roll + roll_motion


func _get_speed_warning_sway_factor() -> float:
	if not is_instance_valid(train_motion):
		return 0.0
	return clampf(
		float(train_motion.get_speed_advisory_severity() - 1) * 0.5,
		0.0,
		1.0
	)


func _get_speed_sway_factor(platform_speed: float) -> float:
	if platform_speed <= 0.0 or platform_speed >= TRAIN_SWAY_HIGH_SPEED_CUTOFF:
		return 0.0

	var ramp_progress: float = clampf(platform_speed / TRAIN_SWAY_FULL_SPEED, 0.0, 1.0)
	var ramp_factor: float = ramp_progress * ramp_progress * (3.0 - 2.0 * ramp_progress)
	var fade_progress: float = clampf(
		(platform_speed - TRAIN_SWAY_FULL_SPEED)
			/ (TRAIN_SWAY_HIGH_SPEED_CUTOFF - TRAIN_SWAY_FULL_SPEED),
		0.0,
		1.0
	)
	var fade_curve: float = fade_progress * fade_progress * (3.0 - 2.0 * fade_progress)
	return ramp_factor * (1.0 - fade_curve)


func _on_sway_enabled_changed(enabled: bool) -> void:
	train_sway_enabled = enabled
	if not enabled:
		_train_sway_factor = 0.0
		head.position = _head_rest_position
		head.rotation.z = _head_rest_roll


func _play_interaction_tool_feedback() -> void:
	if _interaction_tool_tween != null and _interaction_tool_tween.is_running():
		_interaction_tool_tween.kill()

	interaction_tool.visible = true
	interaction_tool.position = _interaction_tool_rest_position
	_interaction_tool_tween = create_tween()
	_interaction_tool_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_interaction_tool_tween.tween_property(
		interaction_tool,
		"position",
		_interaction_tool_rest_position + INTERACTION_REACH_OFFSET,
		INTERACTION_REACH_DURATION
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_interaction_tool_tween.tween_property(
		interaction_tool,
		"position",
		_interaction_tool_rest_position,
		INTERACTION_RETURN_DURATION
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_interaction_tool_tween.tween_callback(_hide_interaction_tool)


func _hide_interaction_tool() -> void:
	interaction_tool.visible = false
	interaction_tool.position = _interaction_tool_rest_position


func _physics_process(delta: float) -> void:
	var grounded_before: bool = is_on_floor()
	if grounded_before:
		var platform_velocity: Vector3 = get_platform_velocity()
		_airborne_carry_velocity = Vector3(platform_velocity.x, 0.0, platform_velocity.z)
	var input_vector: Vector2 = Vector2.ZERO
	if not _dialogue_open:
		input_vector = Input.get_vector(
			&"move_left",
			&"move_right",
			&"move_forward",
			&"move_backward"
		)
	var move_direction: Vector3 = global_basis * Vector3(input_vector.x, 0.0, input_vector.y)
	move_direction.y = 0.0
	move_direction = move_direction.normalized()

	var horizontal_velocity: Vector3 = move_direction * movement_speed
	if not grounded_before:
		horizontal_velocity += _airborne_carry_velocity
	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z

	if not _dialogue_open and Input.is_action_just_pressed(&"jump") and grounded_before:
		velocity.y = jump_velocity

	if grounded_before:
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta

	move_and_slide()
	if global_position.y < FALL_RECOVERY_Y:
		move_to_checkpoint_spawn("")
		return
	if _checkpoint_platform_carry_suppressed:
		_checkpoint_platform_carry_suppressed = false
		platform_floor_layers = _saved_platform_floor_layers


func _unhandled_input(event: InputEvent) -> void:
	if _dialogue_open:
		return
	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT:
			if mouse_button.pressed:
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				else:
					_update_interaction_target()
					_try_start_cab_control_click()
			elif is_instance_valid(_dragged_cab_lever):
				_end_lever_drag()
				get_viewport().set_input_as_handled()
	elif (
		event.is_action_pressed(&"train_throttle_up")
		and not event.is_echo()
		and _is_near_driver_controls()
		and train_motion.has_route()
		and not train_motion.is_route_complete()
		and not train_motion.is_waiting_for_freight_clear()
		and not train_motion.is_derailed()
		and not train_motion.is_station_departure_blocked()
		and not train_motion.is_emergency_brake_engaged()
	):
		train_motion.increase_target_speed()
		get_viewport().set_input_as_handled()
	elif (
		event.is_action_pressed(&"train_service_brake")
		and not event.is_echo()
		and _is_near_driver_controls()
		and is_instance_valid(train_motion)
	):
		train_motion.toggle_emergency_brake()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"interact"):
		_interact_with_target()
	elif event is InputEventMouseMotion:
		var mouse_motion: InputEventMouseMotion = event as InputEventMouseMotion
		if is_instance_valid(_dragged_cab_lever):
			_dragged_cab_lever.drag_by_mouse(mouse_motion.relative.y)
			get_viewport().set_input_as_handled()
			return
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			rotate_y(-mouse_motion.relative.x * mouse_sensitivity)
			_camera_pitch = clampf(
				_camera_pitch - mouse_motion.relative.y * mouse_sensitivity,
				deg_to_rad(-80.0),
				deg_to_rad(80.0)
			)
			head.rotation.x = _camera_pitch


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_end_lever_drag()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _interact_with_target() -> void:
	_update_interaction_target()
	if not is_instance_valid(_current_interactable):
		return

	_end_lever_drag()
	_play_interaction_tool_feedback()
	_current_interactable.interact(self)


## Opens a dialogue graph from any crew controller; no role restriction applies.
func open_dialogue(dialogue: PrototypeDialogue) -> bool:
	if _dialogue_open or not is_instance_valid(dialogue_panel):
		return false
	_end_lever_drag()
	_update_interaction_target()
	if not dialogue_panel.open_dialogue(dialogue):
		return false
	_dialogue_open = true
	velocity = Vector3.ZERO
	_current_interactable = null
	interaction_prompt.text = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return true


## Updates the HUD mission objective line from the mission service.
func set_mission_status_text(text: String) -> void:
	if is_instance_valid(mission_label):
		mission_label.text = text
		mission_label.visible = not text.is_empty()


## Updates the HUD shared-fund line from the mission service.
func set_fund_text(text: String) -> void:
	if is_instance_valid(fund_label):
		fund_label.text = text
		fund_label.visible = not text.is_empty()


## Closes the active dialogue, if any.
func close_dialogue() -> void:
	if is_instance_valid(dialogue_panel) and dialogue_panel.is_open():
		dialogue_panel.close_dialogue()


## Reports whether dialogue mode is currently blocking movement and look.
func is_dialogue_open() -> bool:
	return _dialogue_open


func _on_dialogue_closed(_dialogue_id: StringName) -> void:
	_dialogue_open = false
	if is_instance_valid(pause_menu) and pause_menu.visible:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _try_start_cab_control_click() -> bool:
	if not is_instance_valid(_current_interactable):
		return false
	if not (_current_interactable is PrototypeCabLever):
		return false
	var lever: PrototypeCabLever = _current_interactable as PrototypeCabLever
	if lever.mode == PrototypeCabLever.MODE_THROTTLE:
		if lever.begin_drag():
			_dragged_cab_lever = lever
			_update_interaction_target()
			return true
		return false
	lever.interact(self)
	return true


func _end_lever_drag() -> void:
	if is_instance_valid(_dragged_cab_lever):
		_dragged_cab_lever.end_drag()
	_dragged_cab_lever = null


func _on_pause_menu_visibility_changed() -> void:
	if is_instance_valid(pause_menu) and pause_menu.visible:
		_end_lever_drag()
