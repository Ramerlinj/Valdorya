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


func _look_and_interact(
	player: PrototypePlayer,
	train: PrototypeTrainMotion,
	local_position: Vector3,
	local_target: Vector3
) -> Interactable:
	_place_looking_at(player, train, local_position, local_target)
	await physics_frame
	await physics_frame
	await process_frame
	player._update_interaction_target()
	var target: Interactable = player._current_interactable
	if is_instance_valid(target):
		player._interact_with_target()
	return target


func _wait_progress(doors: PrototypeTrainDoors, side: int, open: bool, max_frames: int = 120) -> bool:
	for frame: int in range(max_frames):
		await physics_frame
		if open and doors.get_open_progress(side) >= 0.99:
			return true
		if not open and is_zero_approx(doors.get_open_progress(side)):
			return true
	return false


func _collision_top_y(body: StaticBody3D) -> float:
	var shape_node: CollisionShape3D = body.get_node("CollisionShape3D") as CollisionShape3D
	var box: BoxShape3D = shape_node.shape as BoxShape3D
	return body.position.y + shape_node.position.y + box.size.y * 0.5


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
	var throttle: PrototypeCabLever = (
		wagon.get_node("WagonBody/CabThrottleLever") as PrototypeCabLever
	)
	var brake: PrototypeCabLever = (
		wagon.get_node("WagonBody/CabBrakeLever") as PrototypeCabLever
	)
	var switch_left: PrototypeCabDoorSwitch = (
		wagon.get_node("WagonBody/CabDoorSwitchLeft") as PrototypeCabDoorSwitch
	)
	var switch_right: PrototypeCabDoorSwitch = (
		wagon.get_node("WagonBody/CabDoorSwitchRight") as PrototypeCabDoorSwitch
	)
	var control_left: PrototypeDoorControl = (
		doors.get_node("DoorControl") as PrototypeDoorControl
	)
	var control_right: PrototypeDoorControl = (
		doors.get_node("DoorControlRight") as PrototypeDoorControl
	)

	root.add_child(wagon)
	train.set_physics_process(false)
	freight.set_physics_process(false)
	for block_node: Node in blocks.get_children():
		var block: PrototypeTrackBlock = block_node as PrototypeTrackBlock
		block.set_occupant_present(&"freight_train", false)
	await physics_frame
	await physics_frame

	if (
		throttle == null
		or brake == null
		or switch_left == null
		or switch_right == null
		or control_left == null
		or control_right == null
	):
		_fail("Cab levers, cab door switches, or side door controls are missing.")
		return
	if (
		throttle.mode != PrototypeCabLever.MODE_THROTTLE
		or brake.mode != PrototypeCabLever.MODE_BRAKE
		or switch_left.side != PrototypeTrainDoors.SIDE_LEFT
		or switch_right.side != PrototypeTrainDoors.SIDE_RIGHT
		or control_left.side != PrototypeTrainDoors.SIDE_LEFT
		or control_right.side != PrototypeTrainDoors.SIDE_RIGHT
		or throttle.collision_layer != 2
		or brake.collision_layer != 2
		or switch_left.collision_layer != 2
		or switch_right.collision_layer != 2
	):
		_fail("Cab controls or door controls have wrong modes, sides, or collision layers.")
		return
	if (
		throttle.prompt_text != "Aumentar velocidad · clic y arrastra"
		or brake.prompt_text != "Aplicar freno de emergencia"
		or switch_left.prompt_text != "Abrir puertas izquierda"
		or switch_right.prompt_text != "Abrir puertas derecha"
		or control_left.prompt_text != "Abrir puertas"
		or control_right.prompt_text != "Abrir puertas"
	):
		_fail(
			"Initial control prompts are wrong: throttle='%s' brake='%s' swL='%s' swR='%s'."
			% [
				throttle.prompt_text,
				brake.prompt_text,
				switch_left.prompt_text,
				switch_right.prompt_text,
			]
		)
		return
	var initial_target_speed: float = train.get_target_speed()
	if not is_equal_approx(initial_target_speed, train.travel_speed):
		_fail(
			"Initial target speed should match the 15 km/h cruise, got %.2f m/s."
			% initial_target_speed
		)
		return
	var initial_ratio: float = train.travel_speed / PrototypeTrainMotion.MAX_TRAVEL_SPEED
	var expected_initial_angle: float = deg_to_rad(
		lerpf(
			PrototypeCabLever.THROTTLE_REST_ANGLE,
			PrototypeCabLever.THROTTLE_FULL_ANGLE,
			initial_ratio
		)
	)
	if (
		not is_equal_approx(throttle.handle_pivot.rotation.x, expected_initial_angle)
		or not is_equal_approx(brake.handle_pivot.rotation.x, deg_to_rad(-20.0))
	):
		_fail("Levers did not initialize at their rest/notch poses.")
		return

	player.set_physics_process(false)
	player.set_process(false)
	player.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Throttle lever: raycast + E raises the requested speed by one notch.
	var throttle_target: Interactable = await _look_and_interact(
		player,
		train,
		Vector3(-0.62, 0.02, -13.25),
		Vector3(-0.62, 1.42, -14.12)
	)
	if not (throttle_target is PrototypeCabLever):
		_fail(
			"Cab throttle was not hit by the interaction ray; prompt='%s' collider=%s."
			% [player.interaction_prompt.text, str(player.interaction_ray.get_collider())]
		)
		return
	if player.interaction_prompt.text != "[E] Aumentar velocidad · clic y arrastra":
		_fail("Unexpected throttle prompt before use: '%s'." % player.interaction_prompt.text)
		return
	var target_after_notch: float = initial_target_speed + PrototypeTrainMotion.THROTTLE_STEP
	if not is_equal_approx(train.get_target_speed(), target_after_notch):
		_fail(
			"E on the throttle lever did not raise target speed by 5 km/h: %.2f vs %.2f."
			% [train.get_target_speed(), target_after_notch]
		)
		return
	var notch_kmh_text: String = str(roundi(target_after_notch * 3.6))
	if (
		not throttle.status_label.text.contains(notch_kmh_text)
		or not throttle._indicator_material.albedo_color.is_equal_approx(
			PrototypeCabLever.ACTIVE_GREEN
		)
	):
		_fail("Throttle lever label or indicator did not update after increasing speed.")
		return
	for frame: int in range(90):
		await process_frame
	if throttle.handle_pivot.rotation.x >= deg_to_rad(5.0):
		_fail("Throttle lever handle did not move forward when the notch increased.")
		return

	# Clicking and dragging the throttle lever changes target speed continuously.
	player._update_interaction_target()
	if not player._try_start_cab_control_click() or not throttle.is_dragging():
		_fail("Clicking the throttle lever did not start drag control.")
		return
	player._update_interaction_target()
	if player.interaction_prompt.text != "Arrastra arriba/abajo para regular la marcha":
		_fail("Drag prompt was not shown while holding the throttle lever: '%s'." % player.interaction_prompt.text)
		return
	var yaw_before_drag: float = player.rotation.y
	var drag_step_up: float = 50.0 * PrototypeCabLever.DRAG_SPEED_PER_PIXEL
	var drag_motion: InputEventMouseMotion = InputEventMouseMotion.new()
	drag_motion.relative = Vector2(0.0, -50.0)
	player._unhandled_input(drag_motion)
	if (
		not is_equal_approx(train.get_target_speed(), target_after_notch + drag_step_up)
		or not is_equal_approx(player.rotation.y, yaw_before_drag)
	):
		_fail(
			"Dragging up did not raise target speed by 50 px without turning the camera: target=%.2f expected=%.2f yaw=%.3f/%.3f."
			% [
				train.get_target_speed(),
				target_after_notch + drag_step_up,
				player.rotation.y,
				yaw_before_drag,
			]
		)
		return
	drag_motion.relative = Vector2(0.0, 100.0)
	player._unhandled_input(drag_motion)
	var expected_after_down: float = target_after_notch + drag_step_up - 100.0 * PrototypeCabLever.DRAG_SPEED_PER_PIXEL
	if not is_equal_approx(train.get_target_speed(), expected_after_down):
		_fail(
			"Dragging down did not reduce target speed as expected: %.2f vs %.2f."
			% [train.get_target_speed(), expected_after_down]
		)
		return
	var release_event: InputEventMouseButton = InputEventMouseButton.new()
	release_event.button_index = MOUSE_BUTTON_LEFT
	release_event.pressed = false
	player._unhandled_input(release_event)
	if throttle.is_dragging() or throttle.prompt_text != "Aumentar velocidad · clic y arrastra":
		_fail("Releasing the mouse did not end throttle dragging and restore its prompt.")
		return

	# Brake lever: latched emergency brake toggles independently of movement/stopping.
	var brake_target: Interactable = await _look_and_interact(
		player,
		train,
		Vector3(0.62, 0.02, -13.25),
		Vector3(0.62, 1.42, -14.12)
	)
	if (
		not (brake_target is PrototypeCabLever)
		or player.interaction_prompt.text != "[E] Aplicar freno de emergencia"
	):
		_fail(
			"Cab brake was not hit or has wrong prompt; prompt='%s' collider=%s."
			% [player.interaction_prompt.text, str(player.interaction_ray.get_collider())]
		)
		return
	if (
		not is_zero_approx(train.get_target_speed())
		or not train.is_emergency_brake_engaged()
		or not train.is_braking()
		or not brake.status_label.text.contains("APLICADO")
		or not brake._indicator_material.albedo_color.is_equal_approx(PrototypeCabLever.ACTIVE_RED)
	):
		_fail("E on the brake lever did not engage the emergency brake.")
		return
	for frame: int in range(90):
		await process_frame
	if brake.handle_pivot.rotation.x < deg_to_rad(25.0):
		_fail(
			"Brake lever handle did not pull toward the operator when applied: angle=%.1f."
			% rad_to_deg(brake.handle_pivot.rotation.x)
		)
		return
	throttle.interact(player)
	if (
		not train.is_emergency_brake_engaged()
		or not is_zero_approx(train.get_target_speed())
		or throttle.prompt_text != "Freno de emergencia aplicado"
	):
		_fail("Throttle bypassed or released the latched emergency brake.")
		return
	brake.interact(player)
	if (
		train.is_emergency_brake_engaged()
		or not is_zero_approx(train.get_target_speed())
		or brake.status_label.text.contains("APLICADO")
		or not brake.prompt_text.begins_with("Aplicar freno")
	):
		_fail("Could not release the emergency brake while the train was still moving.")
		return
	for frame: int in range(90):
		await process_frame
	if brake.handle_pivot.rotation.x > deg_to_rad(-5.0):
		_fail(
			"Brake lever handle did not return to rest after release: angle=%.1f."
			% rad_to_deg(brake.handle_pivot.rotation.x)
		)
		return
	train.travel_speed = 0.0
	brake.interact(player)
	if not train.is_emergency_brake_engaged() or not is_zero_approx(train.get_target_speed()):
		_fail("Could not engage the emergency brake while the train was stopped.")
		return
	brake.interact(player)
	if train.is_emergency_brake_engaged():
		_fail("Could not release the emergency brake while the train was stopped.")
		return
	train.travel_speed = 4.2
	throttle.interact(player)
	var expected_after_release: float = train.travel_speed + PrototypeTrainMotion.THROTTLE_STEP
	if not is_equal_approx(train.get_target_speed(), expected_after_release):
		_fail(
			"Throttle lever did not work after releasing the emergency brake: %.2f vs %.2f."
			% [train.get_target_speed(), expected_after_release]
		)
		return
	train.set_target_speed_from_lever(4.2)
	await process_frame

	# Station interlock blocks the throttle lever and reports why.
	doors.restore_for_checkpoint(true)
	await process_frame
	if (
		throttle.prompt_text != "Salida bloqueada · usa el control de puertas"
		or not doors.is_departure_blocked()
	):
		_fail("Station interlock did not update the throttle lever prompt.")
		return
	var blocked_target_speed: float = train.get_target_speed()
	throttle.interact(player)
	if not is_equal_approx(train.get_target_speed(), blocked_target_speed):
		_fail("Throttle lever changed target speed while departure was blocked.")
		return
	doors.restore_for_checkpoint(false)
	await process_frame
	if throttle.prompt_text != "Aumentar velocidad · clic y arrastra":
		_fail("Throttle prompt did not recover after leaving station service.")
		return

	# Cab left switch opens only the left side.
	var left_target: Interactable = await _look_and_interact(
		player,
		train,
		Vector3(-0.16, 0.02, -13.25),
		Vector3(-0.16, 1.42, -14.12)
	)
	if not (left_target is PrototypeCabDoorSwitch):
		_fail(
			"Cab left door switch was not hit; prompt='%s' collider=%s."
			% [player.interaction_prompt.text, str(player.interaction_ray.get_collider())]
		)
		return
	if player.interaction_prompt.text != "[E] Abrir puertas izquierda":
		_fail("Unexpected left switch prompt: '%s'." % player.interaction_prompt.text)
		return
	if (
		not doors.are_doors_open(PrototypeTrainDoors.SIDE_LEFT)
		or doors.are_doors_open(PrototypeTrainDoors.SIDE_RIGHT)
		or not control_left.doorway_shape.disabled
		or control_right.doorway_shape.disabled
		or switch_left.prompt_text != "Cerrar puertas izquierda"
		or switch_left.status_label.text != "IZQ"
		or switch_right.status_label.text != "DER"
	):
		_fail("Cab left switch did not open only the left side.")
		return
	if not await _wait_progress(doors, PrototypeTrainDoors.SIDE_LEFT, true):
		_fail("Left doors did not finish opening from the cab switch.")
		return
	if doors.are_doors_open(PrototypeTrainDoors.SIDE_RIGHT):
		_fail("Right doors opened unexpectedly with left switch.")
		return

	# Cab right switch opens only the right side.
	var right_target: Interactable = await _look_and_interact(
		player,
		train,
		Vector3(0.16, 0.02, -13.25),
		Vector3(0.16, 1.42, -14.12)
	)
	if not (right_target is PrototypeCabDoorSwitch):
		_fail(
			"Cab right door switch was not hit; prompt='%s' collider=%s."
			% [player.interaction_prompt.text, str(player.interaction_ray.get_collider())]
		)
		return
	if player.interaction_prompt.text != "[E] Abrir puertas derecha":
		_fail("Unexpected right switch prompt: '%s'." % player.interaction_prompt.text)
		return
	if (
		not doors.are_doors_open(PrototypeTrainDoors.SIDE_RIGHT)
		or not doors.are_doors_open(PrototypeTrainDoors.SIDE_LEFT)
		or not control_right.doorway_shape.disabled
		or switch_right.prompt_text != "Cerrar puertas derecha"
	):
		_fail("Cab right switch did not open the right side independently.")
		return
	if not await _wait_progress(doors, PrototypeTrainDoors.SIDE_RIGHT, true):
		_fail("Right doors did not finish opening from the cab switch.")
		return
	if doors.right_door_blocker.disabled == false:
		_fail("Right door blocker did not disable once the right doors opened.")
		return

	# Right wall panel and right doorway interaction close/reopen the right side.
	var right_panel: Interactable = await _look_and_interact(
		player,
		train,
		Vector3(0.55, 0.02, 2.05),
		Vector3(1.6, 0.86, 2.8)
	)
	if (
		not (right_panel is PrototypeDoorControl)
		or player.interaction_prompt.text != "[E] Cerrar puertas"
		or not doors.are_doors_open(PrototypeTrainDoors.SIDE_LEFT)
	):
		_fail(
			"Right wall panel could not close the open right doors; prompt='%s' collider=%s."
			% [player.interaction_prompt.text, str(player.interaction_ray.get_collider())]
		)
		return
	if not await _wait_progress(doors, PrototypeTrainDoors.SIDE_RIGHT, false):
		_fail("Right doors did not finish closing from the right panel.")
		return
	if control_right.doorway_shape.disabled or not doors.are_doors_open(PrototypeTrainDoors.SIDE_LEFT):
		_fail("Right doorway interaction or left doors changed state incorrectly.")
		return

	var right_doorway: Interactable = await _look_and_interact(
		player,
		train,
		Vector3(0.15, 0.02, 1.4),
		Vector3(1.7, 1.4, 1.4)
	)
	if (
		not (right_doorway is PrototypeDoorControl)
		or player.interaction_prompt.text != "[E] Abrir puertas"
		or not doors.are_doors_open(PrototypeTrainDoors.SIDE_RIGHT)
	):
		_fail(
			"Right closed doorway did not offer E open; prompt='%s' collider=%s."
			% [player.interaction_prompt.text, str(player.interaction_ray.get_collider())]
		)
		return
	if not await _wait_progress(doors, PrototypeTrainDoors.SIDE_RIGHT, true):
		_fail("Right doors did not finish opening from the right doorway.")
		return

	# Station sequence only tracks the platform (left) side; right doors stay independent.
	doors.restore_for_checkpoint(true)
	await process_frame
	doors.activate_door_control(PrototypeTrainDoors.SIDE_RIGHT)
	if (
		not doors.are_doors_open(PrototypeTrainDoors.SIDE_RIGHT)
		or doors.are_doors_open(PrototypeTrainDoors.SIDE_LEFT)
		or doors.is_departure_confirmed()
		or not doors.is_departure_blocked()
		or switch_left.prompt_text != "Abrir puertas izquierda"
		or switch_right.prompt_text != "Cerrar puertas derecha"
	):
		_fail("Opening the right side at a station incorrectly cleared the departure interlock.")
		return
	doors.activate_door_control(PrototypeTrainDoors.SIDE_RIGHT)
	if not await _wait_progress(doors, PrototypeTrainDoors.SIDE_RIGHT, false):
		_fail("Right doors did not close at the station.")
		return
	doors.activate_door_control(PrototypeTrainDoors.SIDE_LEFT)
	if not await _wait_progress(doors, PrototypeTrainDoors.SIDE_LEFT, true):
		_fail("Left doors did not open at the station.")
		return
	doors.activate_door_control(PrototypeTrainDoors.SIDE_LEFT)
	if not await _wait_progress(doors, PrototypeTrainDoors.SIDE_LEFT, false):
		_fail("Left doors did not close at the station.")
		return
	await physics_frame
	if switch_left.prompt_text != "Confirmar salida" or not doors.is_departure_blocked():
		_fail("Left cab switch did not request departure confirmation.")
		return
	doors.activate_door_control(PrototypeTrainDoors.SIDE_LEFT)
	if doors.is_departure_blocked() or not doors.is_departure_confirmed():
		_fail("Left cab switch did not confirm departure.")
		return
	doors.restore_for_checkpoint(false)

	# Track corridor: rails, sleepers, and walkable side strips along the route.
	var corridor: PrototypeTrackCorridor = wagon.get_node_or_null("TrackCorridor") as PrototypeTrackCorridor
	if corridor == null:
		_fail("The scene is missing TrackCorridor.")
		return
	var left_rail: MeshInstance3D = corridor.get_node_or_null("LeftRail") as MeshInstance3D
	var right_rail: MeshInstance3D = corridor.get_node_or_null("RightRail") as MeshInstance3D
	var sleepers: MultiMeshInstance3D = corridor.get_node_or_null("Sleepers") as MultiMeshInstance3D
	var ballast: MeshInstance3D = corridor.get_node_or_null("BallastBed") as MeshInstance3D
	var right_walkway: MeshInstance3D = corridor.get_node_or_null("RightWalkway") as MeshInstance3D
	var left_front: MeshInstance3D = corridor.get_node_or_null("LeftWalkwayFront") as MeshInstance3D
	var left_rear: MeshInstance3D = corridor.get_node_or_null("LeftWalkwayRear") as MeshInstance3D
	var right_collision: StaticBody3D = (
		corridor.get_node_or_null("RightWalkwayCollision") as StaticBody3D
	)
	var left_front_collision: StaticBody3D = (
		corridor.get_node_or_null("LeftWalkwayFrontCollision") as StaticBody3D
	)
	var left_rear_collision: StaticBody3D = (
		corridor.get_node_or_null("LeftWalkwayRearCollision") as StaticBody3D
	)
	if (
		left_rail == null
		or right_rail == null
		or sleepers == null
		or ballast == null
		or right_walkway == null
		or left_front == null
		or left_rear == null
		or right_collision == null
		or left_front_collision == null
		or left_rear_collision == null
	):
		_fail("TrackCorridor is missing rails, sleepers, ballast, or walkable side strips.")
		return
	var left_rail_mesh: BoxMesh = left_rail.mesh as BoxMesh
	var right_rail_mesh: BoxMesh = right_rail.mesh as BoxMesh
	var ballast_mesh: BoxMesh = ballast.mesh as BoxMesh
	var right_walkway_mesh: BoxMesh = right_walkway.mesh as BoxMesh
	var left_front_mesh: BoxMesh = left_front.mesh as BoxMesh
	var left_rear_mesh: BoxMesh = left_rear.mesh as BoxMesh
	if (
		not is_equal_approx(left_rail.position.x, -0.7)
		or not is_equal_approx(right_rail.position.x, 0.7)
		or not is_equal_approx(left_rail_mesh.size.z, 2036.0)
		or not is_equal_approx(right_rail_mesh.size.z, 2036.0)
		or not is_equal_approx(ballast_mesh.size.x, 3.6)
		or not is_equal_approx(right_walkway_mesh.size.x, 1.9)
		or not is_equal_approx(right_walkway_mesh.size.z, 2036.0)
		or not is_equal_approx(right_walkway.position.x, 2.75)
		or not is_equal_approx(right_walkway.position.z, -1006.0)
		or not is_equal_approx(ballast.position.z, -1006.0)
		or sleepers.multimesh == null
		or sleepers.multimesh.instance_count != 1018
	):
		_fail("Rails, ballast, sleepers, or right walkway have wrong dimensions.")
		return
	if (
		not is_equal_approx(left_front_mesh.size.z, 1498.0)
		or not is_equal_approx(left_rear_mesh.size.z, 510.0)
		or not is_equal_approx(left_front.position.x, -2.75)
		or not is_equal_approx(left_rear.position.x, -2.75)
		or not is_equal_approx(left_front.position.z, -737.0)
		or not is_equal_approx(left_rear.position.z, -1769.0)
	):
		_fail("Left walkway segments do not match the route and station platform gap.")
		return
	if (
		not is_equal_approx(_collision_top_y(right_collision), -0.55)
		or not is_equal_approx(_collision_top_y(left_front_collision), -0.55)
		or not is_equal_approx(_collision_top_y(left_rear_collision), -0.55)
	):
		_fail("Walkable side strips are not at the lowered ground level.")
		return
	if (
		left_rail.position.y + left_rail_mesh.size.y * 0.5 > -0.45
		or right_rail.position.y + right_rail_mesh.size.y * 0.5 > -0.45
		or ballast.position.y + ballast_mesh.size.y * 0.5 > -0.45
	):
		_fail("Rails or ballast protrude into the elevated wagon floor.")
		return

	# Real physics: the player can land, walk, and jump on the lowered side strips.
	player.set_physics_process(true)
	player.set_process(false)
	player.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.global_position = Vector3(2.75, 0.35, 5.0)
	player.rotation = Vector3(0.0, 0.0, 0.0)
	player.velocity = Vector3.ZERO
	for frame: int in range(45):
		await physics_frame
	if not player.is_on_floor() or absf(player.global_position.y + 0.55) > 0.05:
		_fail("Player did not land on the lowered right side walkway: pos=%s." % str(player.global_position))
		return
	var walk_start_z: float = player.global_position.z
	Input.action_press(&"move_forward")
	for frame: int in range(30):
		await physics_frame
	Input.action_release(&"move_forward")
	if player.global_position.z > walk_start_z - 0.3 or not player.is_on_floor():
		_fail("Player could not walk along the right walkway: %s -> %s." % [walk_start_z, player.global_position.z])
		return
	player.global_position = Vector3(-2.75, 0.35, 5.0)
	player.velocity = Vector3.ZERO
	for frame: int in range(45):
		await physics_frame
	if not player.is_on_floor() or absf(player.global_position.y + 0.55) > 0.05:
		_fail("Player did not land on the lowered left side walkway: pos=%s." % str(player.global_position))
		return
	var ground_y: float = player.global_position.y
	player.velocity = Vector3.ZERO
	Input.action_press(&"jump")
	await physics_frame
	Input.action_release(&"jump")
	var max_jump_y: float = player.global_position.y
	for frame: int in range(50):
		await physics_frame
		max_jump_y = maxf(max_jump_y, player.global_position.y)
	if max_jump_y < ground_y + 0.5 or max_jump_y <= 0.0:
		_fail(
			"Jump did not gain enough height to climb back to the elevated train floor: start=%.2f max=%.2f."
			% [ground_y, max_jump_y]
		)
		return
	if not player.is_on_floor() or absf(player.global_position.y - ground_y) > 0.05:
		_fail("Player did not land back on the walkway after jumping: pos=%s." % str(player.global_position))
		return

	print(
		"PASS: draggable throttle lever, latched emergency brake, two-sided doors with cab side switches, station interlock, lowered rails/walkways, and jumping work."
	)
	quit(0)
