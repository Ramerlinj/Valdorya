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


func _run() -> void:
	var scene: PackedScene = load(SCENE_PATH) as PackedScene
	var wagon: Node3D = scene.instantiate() as Node3D
	var train: PrototypeTrainMotion = wagon.get_node("WagonBody") as PrototypeTrainMotion
	var freight: PrototypeFreightTrain = (
		wagon.get_node("PrototypeFreightTrain") as PrototypeFreightTrain
	)
	var blocks: Node3D = wagon.get_node("TrackBlocks") as Node3D
	var doors: PrototypeTrainDoors = wagon.get_node("WagonBody/TrainDoors") as PrototypeTrainDoors
	var player: PrototypePlayer = wagon.get_node("Player") as PrototypePlayer
	var brake: PrototypeCabLever = (
		wagon.get_node("WagonBody/CabBrakeLever") as PrototypeCabLever
	)
	var throttle: PrototypeCabLever = (
		wagon.get_node("WagonBody/CabThrottleLever") as PrototypeCabLever
	)
	var markers: Node3D = wagon.get_node("TracksideMarkers") as Node3D
	var speed_sign: Node3D = wagon.get_node("SpeedLimitSign") as Node3D
	var siding: Node3D = wagon.get_node("PassingSiding") as Node3D
	var block02: Node3D = wagon.get_node("TrackBlocks/Block02") as Node3D
	var passing_block01: Node3D = wagon.get_node("PassingSidingBlocks/PassingBlock01") as Node3D
	var left_marker: Node3D = markers.get_node("LeftMarker01") as Node3D
	var platform_collision: CollisionShape3D = (
		wagon.get_node("StationPlatform/PlatformCollision/CollisionShape3D") as CollisionShape3D
	)

	root.add_child(wagon)
	freight.set_physics_process(false)
	for block_node: Node in blocks.get_children():
		var block: PrototypeTrackBlock = block_node as PrototypeTrackBlock
		block.set_occupant_present(&"freight_train", false)
	await physics_frame
	await physics_frame

	# F5: lowered corridor visuals stay aligned.
	var platform_shape: BoxShape3D = platform_collision.shape as BoxShape3D
	var platform_top: float = (
		platform_collision.position.y + platform_shape.size.y * 0.5
	)
	if (
		not is_equal_approx(markers.position.y, -0.55)
		or not is_equal_approx(speed_sign.position.y, -0.55)
		or not is_equal_approx(speed_sign.position.x, -3.55)
		or not is_equal_approx(left_marker.position.x, -3.55)
		or not is_equal_approx(siding.position.y, -0.65)
		or not is_equal_approx(block02.position.y, -0.55)
		or not is_equal_approx(passing_block01.position.y, -0.65)
		or not (block02.has_node("MastCollision"))
		or not is_equal_approx(freight.track_vertical_offset, -0.44)
		or absf(freight.global_position.y - (-0.44)) > 0.08
		or not is_equal_approx(platform_top, 0.0)
		or not is_equal_approx(platform_shape.size.y, 0.55)
	):
		_fail(
			"Corridor props, signals, platform slab, or freight train are misaligned: markers=%.2f sign=%.2f/%.2f marker_x=%.2f siding=%.2f block02=%.2f passing_block=%.2f freight_y=%.2f platform_top=%.2f platform_h=%.2f."
			% [
				markers.position.y,
				speed_sign.position.y,
				speed_sign.position.x,
				left_marker.position.x,
				siding.position.y,
				block02.position.y,
				passing_block01.position.y,
				freight.global_position.y,
				platform_top,
				platform_shape.size.y,
			]
		)
		return

	# F2: jumping inside a moving train preserves platform velocity.
	for frame: int in range(40):
		await physics_frame
	if not player.is_on_floor():
		_fail("Player is not on the wagon floor before the moving jump test.")
		return
	var local_before: Vector3 = train.to_local(player.global_position)
	Input.action_press(&"jump")
	await physics_frame
	Input.action_release(&"jump")
	var max_y: float = player.global_position.y
	var was_airborne: bool = not player.is_on_floor()
	for frame: int in range(120):
		await physics_frame
		max_y = maxf(max_y, player.global_position.y)
		if not player.is_on_floor():
			was_airborne = true
		elif was_airborne:
			break
	var local_after: Vector3 = train.to_local(player.global_position)
	var local_drift: float = Vector2(
		local_after.x - local_before.x,
		local_after.z - local_before.z
	).length()
	if (
		not was_airborne
		or max_y < 0.5
		or not player.is_on_floor()
		or local_drift > 0.25
	):
		_fail(
			"Jumping on the moving train drifted or failed: airborne=%s max_y=%.2f drift=%.2f before=%s after=%s."
			% [str(was_airborne), max_y, local_drift, str(local_before), str(local_after)]
		)
		return

	# F1: falling off the corridor recovers inside the train instead of soft-locking.
	train.set_physics_process(false)
	player.global_position = Vector3(0.0, -0.5, 10.0)
	player.velocity = Vector3.ZERO
	for frame: int in range(90):
		await physics_frame
		if player.global_position.distance_to(
			train.to_global(player.CHECKPOINT_PLAYER_LOCAL_OFFSET)
		) < 0.5:
			break
	for frame: int in range(15):
		await physics_frame
	var respawn_target: Vector3 = train.to_global(player.CHECKPOINT_PLAYER_LOCAL_OFFSET)
	if (
		player.global_position.distance_to(respawn_target) > 0.7
		or player.global_position.y < -0.2
		or not player.is_on_floor()
	):
		_fail(
			"Falling below the corridor did not recover the player to the train: pos=%s target=%s floor=%s."
			% [str(player.global_position), str(respawn_target), str(player.is_on_floor())]
		)
		return

	# F3: emergency brake can be released but not engaged while derailed.
	train.set_emergency_brake(true)
	if not train.is_emergency_brake_engaged():
		_fail("Could not engage the emergency brake before the derailment probe.")
		return
	train._trigger_derailment()
	if not train.is_derailed():
		_fail("Derailment probe did not trigger derailment.")
		return
	train.toggle_emergency_brake()
	if train.is_emergency_brake_engaged():
		_fail("Emergency brake could not be released while derailed.")
		return
	train.toggle_emergency_brake()
	brake.interact(player)
	if train.is_emergency_brake_engaged():
		_fail("Emergency brake can be engaged while the train is derailed.")
		return
	if brake.prompt_text != "Descarrilado":
		_fail("Brake lever prompt while derailed should be 'Descarrilado', got '%s'." % brake.prompt_text)
		return
	var checkpoint: Dictionary[String, Variant] = train.get_last_station_checkpoint()
	if not train.restore_station_checkpoint(checkpoint):
		_fail("Could not restore checkpoint after the derailment probe.")
		return
	await physics_frame
	if train.is_derailed() or train.is_emergency_brake_engaged():
		_fail("Checkpoint restore did not clear derailment/emergency brake state.")
		return

	# F4: dragging the throttle lever is rejected while departure is blocked.
	doors.restore_for_checkpoint(true)
	player.set_physics_process(false)
	player.set_process(false)
	player.set_process_unhandled_input(false)
	_place_looking_at(
		player,
		train,
		Vector3(-0.62, 0.02, -13.25),
		Vector3(-0.62, 1.42, -14.12)
	)
	await physics_frame
	await physics_frame
	await process_frame
	player._update_interaction_target()
	if player.interaction_prompt.text != "[E] Salida bloqueada · usa el control de puertas":
		_fail("Blocked throttle prompt was wrong: '%s'." % player.interaction_prompt.text)
		return
	if player._try_start_cab_control_click() or throttle.is_dragging():
		_fail("Throttle drag started even though departure was blocked.")
		return

	print(
		"PASS: fall recovery, moving-train jump carry, derailment brake lock, blocked drag rejection, and lowered corridor alignment work."
	)
	quit(0)
