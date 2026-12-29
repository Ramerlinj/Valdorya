extends SceneTree

const SCENE_PATH: String = "res://scenes/prototype_wagon/prototype_wagon.tscn"


func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)


func _place_looking_at(
	player: PrototypePlayer,
	train: PrototypeTrainMotion,
	local_position: Vector3,
	local_target: Vector3
) -> void:
	player.global_position = train.to_global(local_position)
	player.velocity = Vector3.ZERO
	var eye_world: Vector3 = player.global_position + Vector3(0.0, 1.58, 0.0)
	var target_world: Vector3 = train.to_global(local_target)
	var direction: Vector3 = target_world - eye_world
	var horizontal: Vector2 = Vector2(direction.x, direction.z)
	player.rotation.y = atan2(-direction.x, -direction.z)
	var pitch: float = atan2(direction.y, horizontal.length())
	player._camera_pitch = pitch
	player.head.rotation.x = pitch


func _wait_until(check: Callable, max_frames: int = 120) -> bool:
	for frame: int in range(max_frames):
		await physics_frame
		if check.call():
			return true
	return false


func _run() -> void:
	var scene: PackedScene = load(SCENE_PATH) as PackedScene
	if scene == null:
		_fail("Could not load the prototype scene.")
		return

	var wagon: Node3D = scene.instantiate() as Node3D
	var train: PrototypeTrainMotion = wagon.get_node("WagonBody") as PrototypeTrainMotion
	var freight: PrototypeFreightTrain = (
		wagon.get_node("PrototypeFreightTrain") as PrototypeFreightTrain
	)
	var blocks: Node3D = wagon.get_node("TrackBlocks") as Node3D
	var doors: PrototypeTrainDoors = wagon.get_node("WagonBody/TrainDoors") as PrototypeTrainDoors
	var player: PrototypePlayer = wagon.get_node("Player") as PrototypePlayer

	root.add_child(wagon)
	train.set_physics_process(false)
	freight.set_physics_process(false)
	for block_node: Node in blocks.get_children():
		var block: PrototypeTrackBlock = block_node as PrototypeTrackBlock
		block.set_occupant_present(&"freight_train", false)
	await physics_frame
	await physics_frame

	if wagon.get_node_or_null("WagonBody/PrototypeLever") != null:
		_fail("The old central lever should not be placed in the wagon anymore.")
		return

	var door_control: PrototypeDoorControl = (
		doors.get_node_or_null("DoorControl") as PrototypeDoorControl
	)
	if door_control == null:
		_fail("TrainDoors is missing its DoorControl interactable.")
		return
	if (
		door_control.collision_layer != 2
		or door_control.collision_mask != 0
		or door_control.prompt_text != "Abrir puertas"
		or not is_instance_valid(door_control.interior_indicator)
		or not is_instance_valid(door_control.exterior_indicator)
		or door_control.get_node_or_null("CollisionShape3D") == null
	):
		_fail("DoorControl metadata, prompt, indicators, or collision are incorrect.")
		return
	if (
		not door_control._indicator_material.albedo_color.is_equal_approx(
			PrototypeDoorControl.LED_CLOSED_COLOR
		)
	):
		_fail("DoorControl indicator should start in the closed color.")
		return

	player.set_physics_process(false)
	player.set_process(false)
	player.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Approaching the closed door from inside also offers the E interaction.
	if (
		door_control.doorway_shape == null
		or door_control.doorway_shape.disabled
	):
		_fail("Doorway interaction shape should start enabled while doors are closed.")
		return
	_place_looking_at(
		player,
		train,
		Vector3(-0.15, 0.02, 1.4),
		Vector3(-1.7, 1.4, 1.4)
	)
	await physics_frame
	await physics_frame
	await process_frame
	player._update_interaction_target()
	if (
		not (player._current_interactable is PrototypeDoorControl)
		or player.interaction_prompt.text != "[E] Abrir puertas"
	):
		_fail(
			"Doorway ray did not offer the door interaction; prompt='%s' collider=%s."
			% [player.interaction_prompt.text, str(player.interaction_ray.get_collider())]
		)
		return
	player._interact_with_target()
	if not doors.are_doors_open() or not door_control.doorway_shape.disabled:
		_fail("Opening from the doorway did not disable the doorway interaction shape.")
		return
	if not await _wait_until(func() -> bool: return doors.get_open_progress() >= 0.99):
		_fail("Doors did not finish opening from the doorway interaction.")
		return
	player._update_interaction_target()
	if player._current_interactable is PrototypeDoorControl:
		_fail("Open doorway interaction shape still intercepts the interaction ray.")
		return
	_place_looking_at(
		player,
		train,
		Vector3(-0.55, 0.02, 2.05),
		Vector3(-1.6, 0.86, 2.8)
	)
	await physics_frame
	await physics_frame
	await process_frame
	player._update_interaction_target()
	if (
		not (player._current_interactable is PrototypeDoorControl)
		or player.interaction_prompt.text != "[E] Cerrar puertas"
	):
		_fail("Wall panel could not close the doors opened from the doorway.")
		return
	player._interact_with_target()
	if door_control.doorway_shape.disabled:
		_fail("Doorway interaction shape did not re-enable when doors began closing.")
		return
	if not await _wait_until(func() -> bool: return is_zero_approx(doors.get_open_progress())):
		_fail("Doors did not finish closing from the wall panel.")
		return

	# Interior interaction: look at the wall panel next to the door and press E.
	_place_looking_at(
		player,
		train,
		Vector3(-0.55, 0.02, 2.05),
		Vector3(-1.6, 0.86, 2.8)
	)
	await physics_frame
	await physics_frame
	await process_frame
	player._update_interaction_target()
	if not (player._current_interactable is PrototypeDoorControl):
		_fail(
			"Interior ray did not hit DoorControl; prompt='%s' collider=%s."
			% [player.interaction_prompt.text, str(player.interaction_ray.get_collider())]
		)
		return
	if player.interaction_prompt.text != "[E] Abrir puertas":
		_fail("Unexpected door prompt: '%s'." % player.interaction_prompt.text)
		return

	player._interact_with_target()
	if not doors.are_doors_open() or door_control.prompt_text != "Cerrar puertas":
		_fail("Pressing E at the door control did not command the doors open.")
		return
	if not await _wait_until(func() -> bool: return doors.get_open_progress() >= 0.99):
		_fail("Doors did not finish opening from the door control.")
		return
	await physics_frame
	if (
		not door_control._indicator_material.albedo_color.is_equal_approx(
			PrototypeDoorControl.LED_OPEN_COLOR
		)
	):
		_fail("DoorControl indicator did not switch to the open color.")
		return

	player._update_interaction_target()
	if not (player._current_interactable is PrototypeDoorControl):
		_fail(
			"DoorControl was not detected while the doors were open: prompt='%s' collider=%s pos=%s rot=%s."
			% [
				player.interaction_prompt.text,
				str(player.interaction_ray.get_collider()),
				str(player.global_position),
				str(player.rotation),
			]
		)
		return
	if player.interaction_prompt.text != "[E] Cerrar puertas":
		_fail("Door prompt did not change to close while open: '%s'." % player.interaction_prompt.text)
		return
	player._interact_with_target()
	if doors.are_doors_open():
		_fail("Pressing E again at the door control did not command the doors closed.")
		return
	if not await _wait_until(func() -> bool: return is_zero_approx(doors.get_open_progress())):
		_fail("Doors did not finish closing from the door control.")
		return
	await physics_frame
	if (
		door_control.prompt_text != "Abrir puertas"
		or not door_control._indicator_material.albedo_color.is_equal_approx(
			PrototypeDoorControl.LED_CLOSED_COLOR
		)
	):
		_fail("DoorControl did not return to its closed prompt and indicator.")
		return

	# Exterior interaction: the same panel is reachable from the platform side.
	_place_looking_at(
		player,
		train,
		Vector3(-2.75, 0.02, 2.78),
		Vector3(-1.8, 0.86, 2.78)
	)
	await physics_frame
	await physics_frame
	await process_frame
	player._update_interaction_target()
	if (
		not (player._current_interactable is PrototypeDoorControl)
		or player.interaction_prompt.text != "[E] Abrir puertas"
	):
		_fail(
			"Exterior ray did not reach DoorControl; prompt='%s' collider=%s."
			% [player.interaction_prompt.text, str(player.interaction_ray.get_collider())]
		)
		return
	player._interact_with_target()
	if not doors.are_doors_open():
		_fail("Exterior interaction did not open the doors.")
		return
	if not await _wait_until(func() -> bool: return doors.get_open_progress() >= 0.99):
		_fail("Doors did not finish opening from outside.")
		return
	player._update_interaction_target()
	player._interact_with_target()
	if not await _wait_until(func() -> bool: return is_zero_approx(doors.get_open_progress())):
		_fail("Doors did not finish closing after exterior interaction.")
		return

	# Station sequence: open -> close -> confirm departure, then reopen re-arms.
	_place_looking_at(
		player,
		train,
		Vector3(-0.55, 0.02, 2.05),
		Vector3(-1.6, 0.86, 2.8)
	)
	doors.restore_for_checkpoint(true)
	await physics_frame
	await process_frame
	player._update_interaction_target()
	if (
		not doors.is_station_service_active()
		or not doors.is_departure_blocked()
		or doors.is_departure_confirmed()
		or door_control.prompt_text != "Abrir puertas"
		or player.interaction_prompt.text != "[E] Abrir puertas"
	):
		_fail("Station service state did not reset correctly on the door control.")
		return

	player._interact_with_target()
	if (
		not doors.are_doors_open()
		or not doors.is_departure_blocked()
		or door_control.prompt_text != "Cerrar puertas"
	):
		_fail("Station sequence did not open the doors from the door control.")
		return
	if not await _wait_until(func() -> bool: return doors.get_open_progress() >= 0.99):
		_fail("Station doors did not finish opening from the door control.")
		return

	player._update_interaction_target()
	player._interact_with_target()
	if doors.are_doors_open() or doors.is_departure_confirmed():
		_fail("Station sequence closed the doors but confirmed too early.")
		return
	await physics_frame
	if (
		door_control.prompt_text != "Puertas cerrando"
		or doors.get_status_text() != "CERRANDO PUERTAS"
	):
		_fail("Door control did not report the closing transition.")
		return
	if not await _wait_until(func() -> bool: return is_zero_approx(doors.get_open_progress())):
		_fail("Station doors did not finish closing from the door control.")
		return
	await physics_frame
	if (
		door_control.prompt_text != "Confirmar salida"
		or doors.get_status_text() != "CIERRE · CONFIRMAR SALIDA"
		or not doors.is_departure_blocked()
	):
		_fail("Door control did not offer departure confirmation after closing.")
		return

	player._update_interaction_target()
	player._interact_with_target()
	if (
		not doors.is_departure_confirmed()
		or doors.is_departure_blocked()
		or doors.get_status_text() != "SALIDA CONFIRMADA"
		or doors.are_doors_open()
	):
		_fail("Door control did not confirm station departure.")
		return

	player._update_interaction_target()
	player._interact_with_target()
	if (
		doors.is_departure_confirmed()
		or not doors.are_doors_open()
		or not doors.is_departure_blocked()
	):
		_fail("Reopening doors after confirmation did not re-arm the interlock.")
		return

	# Compatibility API used by older scripts still advances the same sequence.
	doors.restore_for_checkpoint(false)
	doors.operate_central_lever()
	if not doors.are_doors_open():
		_fail("operate_central_lever compatibility wrapper no longer opens the doors.")
		return

	print(
		"PASS: E opens/closes doors from both sides of the wall panel, indicator updates, station sequence is confirmed at the panel, and the old lever is gone."
	)
	quit(0)
