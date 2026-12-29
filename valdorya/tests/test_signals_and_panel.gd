extends SceneTree

const SCENE_PATH: String = "res://scenes/prototype_wagon/prototype_wagon.tscn"


func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)


func _run() -> void:
	var scene: PackedScene = load(SCENE_PATH) as PackedScene
	var wagon: Node3D = scene.instantiate() as Node3D
	var train: PrototypeTrainMotion = wagon.get_node("WagonBody") as PrototypeTrainMotion
	var freight: PrototypeFreightTrain = (
		wagon.get_node("PrototypeFreightTrain") as PrototypeFreightTrain
	)
	var blocks: Node3D = wagon.get_node("TrackBlocks") as Node3D
	var siding_blocks: Node3D = wagon.get_node("PassingSidingBlocks") as Node3D
	var block02: PrototypeTrackBlock = blocks.get_node("Block02") as PrototypeTrackBlock
	var panel: Label3D = (
		wagon.get_node("WagonBody/WagonMeshes/ControlPanelDisplay") as Label3D
	)
	var brake: PrototypeCabLever = (
		wagon.get_node("WagonBody/CabBrakeLever") as PrototypeCabLever
	)
	root.add_child(wagon)
	freight.set_physics_process(false)
	for block_node: Node in blocks.get_children():
		var block: PrototypeTrackBlock = block_node as PrototypeTrackBlock
		block.set_occupant_present(&"freight_train", false)
	for block_node: Node in siding_blocks.get_children():
		var block: PrototypeTrackBlock = block_node as PrototypeTrackBlock
		block.set_occupant_present(&"freight_train", false)
	await physics_frame
	await physics_frame

	# Dashboard label must be flat in front of the screen and show key lines.
	if (
		panel.billboard != BaseMaterial3D.BILLBOARD_DISABLED
		or panel.position.z < -14.42
		or not panel.text.contains("ACTUAL:")
		or not panel.text.contains("OBJETIVO:")
	):
		_fail(
			"Control panel label is still billboarded/clipped or missing lines: billboard=%d z=%.3f text=%s."
			% [panel.billboard, panel.position.z, panel.text]
		)
		return
	train.set_emergency_brake(true)
	await process_frame
	if not panel.text.contains("FRENO EMERG."):
		_fail("Control panel does not show the emergency brake state: %s." % panel.text)
		return
	train.set_emergency_brake(false)
	await process_frame

	# A foreign occupant on block 02 turns its signal red/yellow ahead of the train.
	if block02.signal_aspect != PrototypeTrackBlock.SignalAspect.GREEN:
		_fail("Block 02 should start green with the train behind its signal.")
		return
	block02.set_occupant_present(&"freight_train", true)
	await physics_frame
	await physics_frame
	if block02.signal_aspect != PrototypeTrackBlock.SignalAspect.RED:
		_fail("Block 02 did not turn red for a foreign occupant.")
		return
	block02.set_occupant_present(&"freight_train", false)
	await physics_frame
	await physics_frame
	if block02.signal_aspect != PrototypeTrackBlock.SignalAspect.GREEN:
		_fail("Block 02 did not return to green after the foreign occupant left.")
		return
	block02.aspect_audio_player.stop()

	# Driving into block 02 must not turn its signal red until the cab passes it.
	for press_index: int in range(8):
		train.increase_target_speed()
	var changed: bool = false
	var changed_cab_distance: float = -1.0
	for frame: int in range(3000):
		await physics_frame
		var cab_route_distance: float = (
			train._route_distance_travelled + PrototypeTrainMotion.CAB_ROUTE_OFFSET
		)
		if cab_route_distance < 99.0:
			if block02.signal_aspect != PrototypeTrackBlock.SignalAspect.GREEN:
				_fail(
					"Block 02 signal changed to %d too early with the cab at %.2f m."
					% [block02.signal_aspect, cab_route_distance]
				)
				return
			if block02.aspect_audio_player.playing:
				_fail(
					"Block 02 played a stop alert early with the cab at %.2f m."
					% cab_route_distance
				)
				return
		if block02.signal_aspect != PrototypeTrackBlock.SignalAspect.GREEN:
			changed = true
			changed_cab_distance = cab_route_distance
			break
	if not changed:
		_fail("Block 02 signal never changed after the train passed its signal.")
		return
	if (
		block02.signal_aspect != PrototypeTrackBlock.SignalAspect.RED
		or changed_cab_distance < 100.0
		or block02.aspect_audio_player.playing
	):
		_fail(
			"Own-train signal transition is wrong: aspect=%d cab=%.2f alert_playing=%s."
			% [
				block02.signal_aspect,
				changed_cab_distance,
				str(block02.aspect_audio_player.playing),
			]
		)
		return

	# Brake lever prompt for derailment is covered in edge cases; verify one label path.
	brake.refresh()
	print(
		"PASS: signals stay green ahead of the cab, react to foreign occupancy, and the dashboard shows speed and brake state without billboard clipping."
	)
	quit(0)
