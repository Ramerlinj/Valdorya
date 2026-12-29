extends SceneTree

const SCENE_PATH: String = "res://scenes/prototype_wagon/prototype_wagon.tscn"

var arrived_station_name: String = ""
var _bell_ring_events: int = 0
var _delivery_events: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)


func _on_station_arrived(station_name: String) -> void:
	arrived_station_name = station_name


func _on_bell_rung() -> void:
	_bell_ring_events += 1


func _on_delivery_completed(_count: int) -> void:
	_delivery_events += 1


func _wait_until(check: Callable, max_frames: int = 600) -> bool:
	for frame: int in range(max_frames):
		await physics_frame
		if check.call():
			return true
	return false


func _run() -> void:
	var scene: PackedScene = load(SCENE_PATH) as PackedScene
	var wagon: Node3D = scene.instantiate() as Node3D
	var route: Node3D = wagon.get_node("TrainRoute") as Node3D
	var station: Marker3D = route.get_node("Station_Pinoazul") as Marker3D
	var test_end: Marker3D = route.get_node("RoutePoint_TestEnd") as Marker3D
	var platform: Node3D = wagon.get_node("StationPlatform") as Node3D
	var train: PrototypeTrainMotion = wagon.get_node("WagonBody") as PrototypeTrainMotion
	var doors: PrototypeTrainDoors = wagon.get_node("WagonBody/TrainDoors") as PrototypeTrainDoors
	var service: PrototypePassengerService = (
		wagon.get_node("StationPassengers") as PrototypePassengerService
	)
	var delivery: PrototypeFirstDeliveryService = (
		wagon.get_node("FirstDelivery") as PrototypeFirstDeliveryService
	)
	var player: PrototypePlayer = wagon.get_node("Player") as PrototypePlayer
	var panel: PrototypeDialoguePanel = (
		wagon.get_node("Player/HUD/DialoguePanel") as PrototypeDialoguePanel
	)
	var ines: PrototypePassenger = platform.get_node("Ines") as PrototypePassenger
	var bell: PrototypeStationBell = platform.get_node("StationBell") as PrototypeStationBell
	var lantern: PrototypeFirstLantern = (
		platform.get_node("FirstLantern") as PrototypeFirstLantern
	)
	var freight: PrototypeFreightTrain = (
		wagon.get_node("PrototypeFreightTrain") as PrototypeFreightTrain
	)
	var blocks: Node3D = wagon.get_node("TrackBlocks") as Node3D

	station.position = Vector3(0.0, 0.0, -10.0)
	test_end.position = Vector3(0.0, 0.0, -30.0)
	platform.position = Vector3(0.0, 0.0, -10.0)
	train.speed_limit_start_route_distance = 20.0
	train.speed_limit_end_route_distance = 24.0
	train.speed_limit_warning_margin = 3.0
	freight.start_route_distance = 14.0
	freight.siding_transition_start_route_distance = 16.0
	freight.siding_entry_route_distance = 18.0
	for block_index: int in range(blocks.get_child_count()):
		var block: PrototypeTrackBlock = blocks.get_child(block_index) as PrototypeTrackBlock
		if block_index < 8:
			block.start_route_distance = float(block_index) * 10.0
			block.end_route_distance = float(block_index + 1) * 10.0
		else:
			block.start_route_distance = 200.0 + float(block_index) * 10.0
			block.end_route_distance = 210.0 + float(block_index) * 10.0

	root.add_child(wagon)
	freight.set_physics_process(false)
	for block_node: Node in blocks.get_children():
		var block: PrototypeTrackBlock = block_node as PrototypeTrackBlock
		block.set_occupant_present(&"freight_train", false)
	train.station_arrived.connect(_on_station_arrived)
	delivery.bell_rung.connect(_on_bell_rung)
	delivery.delivery_completed.connect(_on_delivery_completed)
	await physics_frame
	await physics_frame

	var lia: PrototypePassenger = service.get_passenger_by_name("Lía")
	if lia == null:
		_fail("Lía is not registered in StationPassengers.")
		return
	if (
		delivery.get_lia() != lia
		or lia.state != PrototypePassenger.State.ON_BOARD
		or lia.dialogue_id != PrototypeDialogueCatalog.DIALOGUE_LIA_ONBOARD
		or ines == null
		or ines.dialogue_id != PrototypeDialogueCatalog.DIALOGUE_INES_WAITING
		or delivery.is_letter_delivered()
		or bell.is_active()
		or bell.status_label.text != PrototypeStationBell.STATUS_SILENT
		or lantern.is_active()
		or lantern.lantern_light.visible
		or lantern.status_label.text != PrototypeFirstLantern.STATUS_DARK
	):
		_fail("Initial Lía/Inés/bell/lantern delivery state is incorrect.")
		return

	# Lía can be spoken to on board before the trip.
	var lia_speaker: PrototypeDialogueSpeaker = (
		lia.get_node("DialogueSpeaker") as PrototypeDialogueSpeaker
	)
	var ines_speaker: PrototypeDialogueSpeaker = (
		ines.get_node("DialogueSpeaker") as PrototypeDialogueSpeaker
	)
	lia_speaker.interact(player)
	if (
		not panel.is_open()
		or panel.get_current_speaker() != "Lía"
		or panel.get_current_text() != PrototypeDialogueCatalog.get_dialogue(
			PrototypeDialogueCatalog.DIALOGUE_LIA_ONBOARD
		).get_start_line().text
	):
		_fail("Lía's onboard dialogue did not open through her speaker.")
		return
	panel.close_dialogue()
	await process_frame

	for press_index: int in range(10):
		train.increase_target_speed()
	for frame: int in range(1200):
		await physics_frame
		if arrived_station_name == "Pinoazul" and train.is_at_station() and is_zero_approx(train.travel_speed):
			break
	if arrived_station_name != "Pinoazul" or not train.is_at_station():
		_fail("Train did not arrive at Pinoazul.")
		return
	doors.activate_door_control(PrototypeTrainDoors.SIDE_LEFT)
	if not await _wait_until(func() -> bool: return service.is_service_started()):
		_fail("Passenger service did not start.")
		return
	if not await _wait_until(func() -> bool: return lia.state == PrototypePassenger.State.ON_PLATFORM):
		_fail("Lía did not alight at Pinoazul.")
		return
	await physics_frame
	await physics_frame
	if (
		lia.dialogue_id != PrototypeDialogueCatalog.DIALOGUE_LIA_PLATFORM
		or lia_speaker.get_dialogue().dialogue_id != PrototypeDialogueCatalog.DIALOGUE_LIA_PLATFORM
	):
		_fail("Lía's platform dialogue did not activate after alighting.")
		return
	if delivery.is_letter_delivered() or bell.is_active() or lantern.is_active():
		_fail("Delivery completed before speaking to Inés.")
		return

	# Talk to Lía on the platform, then deliver the letter through Inés.
	lia_speaker.interact(player)
	if panel.get_current_speaker() != "Lía" or panel.get_option_texts().size() < 2:
		_fail("Lía's platform dialogue did not open with options.")
		return
	panel.close_dialogue()
	await process_frame
	ines_speaker.interact(player)
	if (
		not panel.is_open()
		or panel.get_current_speaker() != "Inés"
		or panel.get_option_texts()[0] != "1   Lía trae una carta de Mara."
	):
		_fail("Inés's waiting dialogue did not open with the delivery option.")
		return
	panel.select_option(0)
	if (
		not delivery.is_letter_delivered()
		or delivery.get_delivery_count() != 1
		or _delivery_events != 1
		or _bell_ring_events != 1
		or not bell.is_active()
		or bell.status_label.text != PrototypeStationBell.STATUS_ACTIVE
		or bell.prompt_text != PrototypeStationBell.PROMPT_RING
		or not bell.audio_player.playing
		or not lantern.is_active()
		or not lantern.lantern_light.visible
		or lantern.lantern_light.light_energy <= 0.0
		or lantern.status_label.text != PrototypeFirstLantern.STATUS_LIT
		or panel.get_current_speaker() != "Inés"
		or not panel.get_current_text().contains("Gracias, Lía")
	):
		_fail(
			"Delivery did not ring the bell/light the lantern or show the thanks line: delivered=%s count=%d events=%d ring=%d bell=%s lantern=%s line='%s'."
			% [
				str(delivery.is_letter_delivered()),
				delivery.get_delivery_count(),
				_delivery_events,
				_bell_ring_events,
				str(bell.is_active()),
				str(lantern.is_active()),
				panel.get_current_text(),
			]
		)
		return
	panel.close_dialogue()
	await physics_frame
	await physics_frame
	if (
		lia.dialogue_id != PrototypeDialogueCatalog.DIALOGUE_LIA_DELIVERED
		or ines.dialogue_id != PrototypeDialogueCatalog.DIALOGUE_INES_DELIVERED
	):
		_fail("Post-delivery dialogues did not switch to their delivered variants.")
		return
	lia_speaker.interact(player)
	if panel.get_current_speaker() != "Lía" or not panel.get_current_text().contains("campana volvió a sonar"):
		_fail("Lía's delivered dialogue is incorrect.")
		return
	panel.close_dialogue()
	await process_frame
	ines_speaker.interact(player)
	if panel.get_current_speaker() != "Inés" or not panel.get_current_text().contains("Pinoazul no olvida"):
		_fail("Inés's delivered dialogue is incorrect.")
		return
	panel.close_dialogue()
	await process_frame

	# The activated bell can be rung again by hand.
	bell.interact(player)
	if (
		not bell.audio_player.playing
		or _bell_ring_events != 1
	):
		_fail("Activated bell did not respond to manual interaction.")
		return
	for frame: int in range(8):
		await process_frame
	if is_zero_approx(bell.bell_pivot.rotation.x):
		_fail("Bell pivot did not swing after ringing.")
		return

	# Recurring-delivery state resets with the station checkpoint.
	var checkpoint: Dictionary[String, Variant] = train.get_last_station_checkpoint()
	if not train.restore_station_checkpoint(checkpoint):
		_fail("Could not restore Pinoazul checkpoint.")
		return
	for frame: int in range(10):
		await physics_frame
	if (
		delivery.is_letter_delivered()
		or delivery.get_delivery_count() != 1
		or bell.is_active()
		or bell.status_label.text != PrototypeStationBell.STATUS_SILENT
		or lantern.is_active()
		or lantern.lantern_light.visible
		or lantern.status_label.text != PrototypeFirstLantern.STATUS_DARK
		or lia.state != PrototypePassenger.State.ON_BOARD
		or lia.dialogue_id != PrototypeDialogueCatalog.DIALOGUE_LIA_ONBOARD
		or ines.dialogue_id != PrototypeDialogueCatalog.DIALOGUE_INES_WAITING
	):
		_fail("Checkpoint restore did not reset the first delivery, bell, lantern, and dialogues.")
		return

	print(
		"PASS: Lía travels and alights, Inés receives Mara's letter, the bell rings, the first lantern lights, and checkpoint restore resets the delivery."
	)
	quit(0)
