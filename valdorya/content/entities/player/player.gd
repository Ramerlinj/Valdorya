extends CharacterBody3D

class_name PrototypePlayer

## First-person controller for the greybox wagon prototype.

const GRAVITY: float = 18.0

@export_range(0.5, 8.0, 0.1) var movement_speed: float = 4.5
@export_range(0.0005, 0.01, 0.0001) var mouse_sensitivity: float = 0.0025
@export_range(0.5, 5.0, 0.1) var interaction_distance: float = 3.5
@export var head: Node3D
@export var interaction_ray: RayCast3D
@export var interaction_prompt: Label

var _camera_pitch: float = 0.0
var _current_interactable: Interactable = null


func _ready() -> void:
	if not is_instance_valid(head) or not is_instance_valid(interaction_ray) or not is_instance_valid(interaction_prompt):
		push_error("PrototypePlayer requires Head, InteractionRay, and InteractionPrompt references.")
		set_process(false)
		set_physics_process(false)
		set_process_unhandled_input(false)
		return

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	interaction_ray.add_exception(self)
	interaction_ray.target_position = Vector3(0.0, 0.0, -interaction_distance)
	interaction_prompt.text = ""


func _process(_delta: float) -> void:
	_update_interaction_target()


func _update_interaction_target() -> void:
	interaction_ray.force_raycast_update()
	_current_interactable = null

	var collider: Object = interaction_ray.get_collider()
	if collider is Interactable:
		_current_interactable = collider as Interactable
		interaction_prompt.text = "[E] " + _current_interactable.prompt_text
	else:
		interaction_prompt.text = ""


func _physics_process(delta: float) -> void:
	var input_vector: Vector2 = Input.get_vector(
		&"move_left",
		&"move_right",
		&"move_forward",
		&"move_backward"
	)
	var move_direction: Vector3 = global_basis * Vector3(input_vector.x, 0.0, input_vector.y)
	move_direction.y = 0.0
	move_direction = move_direction.normalized()

	velocity.x = move_direction.x * movement_speed
	velocity.z = move_direction.z * movement_speed

	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta

	move_and_slide()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT and mouse_button.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(&"release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed(&"interact"):
		_interact_with_target()
	elif event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var mouse_motion: InputEventMouseMotion = event as InputEventMouseMotion
			rotate_y(-mouse_motion.relative.x * mouse_sensitivity)
			_camera_pitch = clampf(
				_camera_pitch - mouse_motion.relative.y * mouse_sensitivity,
				deg_to_rad(-80.0),
				deg_to_rad(80.0)
			)
			head.rotation.x = _camera_pitch


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _interact_with_target() -> void:
	_update_interaction_target()
	if not is_instance_valid(_current_interactable):
		return

	_current_interactable.interact(self)
