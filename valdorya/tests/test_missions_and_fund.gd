extends SceneTree

const SCENE_PATH: String = "res://scenes/prototype_wagon/prototype_wagon.tscn"

var arrived_station_name: String = ""


func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)


func _on_station_arrived(station_name: String) -> void:
	arrived_station_name = station_name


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
	var mission: PrototypeMissionService = (
		wagon.get_node("FirstMission") as PrototypeMissionService
	)
	var player: PrototypePlayer = wagon.get_node("Player") as PrototypePlayer
	var panel: PrototypeDialoguePanel = (
		wagon.get_node("Player/HUD/DialoguePanel") as PrototypeDialoguePanel
	)
	var ines: PrototypePassenger = platform.get_node("Ines") as PrototypePassenger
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
	await physics_frame
	await physics_frame

	var lia: PrototypePassenger = service.get_passenger_by_name("Lía")
	if (
		lia == null
		or not lia.carries_mailbag
		or (lia.get_node("Visual/Satchel").mesh as BoxMesh).size.x <= 0.14
		or mission.get_mission_state() != PrototypeMissionService.MissionState.AVAILABLE
		or mission.get_shared_money() != 0
		or mission.get_reward_amount() != 120
		or not player.mission_label.text.contains("La carta que esperaba la vía")
		or not player.mission_label.text.contains("Habla con Lía a bordo")
		or player.fund_label.text != "Fondo: 0 monedas"
	):
		_fail(
			"Initial mission/fund/mailbag state is wrong: state=%d money=%d mission='%s' fund='%s' mailbag=%s."
			% [
				mission.get_mission_state(),
				mission.get_shared_money(),
				player.mission_label.text,
				player.fund_label.text,
				str(lia.carries_mailbag) if lia != null else "missing",
			]
		)
		return

	# Accept the mission from Lía's onboard dialogue.
	var lia_speaker: PrototypeDialogueSpeaker = (
		lia.get_node("DialogueSpeaker") as PrototypeDialogueSpeaker
	)
	lia_speaker.interact(player)
	if not panel.is_open() or panel.get_option_texts()[2] != "3   Ayudaré con la carta.":
		_fail("Lía's onboard dialogue does not offer the mission acceptance option.")
		return
	panel.select_option(2)
	if (
		mission.get_mission_state() != PrototypeMissionService.MissionState.ACTIVE
		or not player.mission_label.text.contains("Lleva la carta de Mara a Inés en Pinoazul")
		or mission.accept_mission()
	):
		_fail("Accepting the mission did not move it to ACTIVE or updated HUD incorrectly.")
		return
	if not panel.get_current_text().contains("Mara estará tranquila"):
		_fail("Mission acceptance response line is missing.")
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
		_fail("Train did not arrive at Pinoazul for mission delivery.")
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

	# Deliver the letter to Inés -> mission becomes COMPLETED but money is not paid yet.
	var ines_speaker: PrototypeDialogueSpeaker = (
		ines.get_node("DialogueSpeaker") as PrototypeDialogueSpeaker
	)
	ines_speaker.interact(player)
	if panel.get_current_speaker() != "Inés" or panel.get_option_texts()[0] != "1   Lía trae una carta de Mara.":
		_fail("Inés delivery dialogue is incorrect.")
		return
	panel.select_option(0)
	if (
		not delivery.is_letter_delivered()
		or mission.get_mission_state() != PrototypeMissionService.MissionState.COMPLETED
		or mission.get_shared_money() != 0
		or player.fund_label.text != "Fondo: 0 monedas"
		or not player.mission_label.text.contains("Completada")
		or not player.mission_label.text.contains("Cobra 120 monedas con Inés")
		or not panel.get_current_text().contains("Pedidme la recompensa")
	):
		_fail(
			"Delivery did not complete the mission cleanly before claim: state=%d money=%d mission='%s' line='%s'."
			% [
				mission.get_mission_state(),
				mission.get_shared_money(),
				player.mission_label.text,
				panel.get_current_text(),
			]
		)
		return
	panel.close_dialogue()
	await physics_frame
	await physics_frame
	if ines.dialogue_id != PrototypeDialogueCatalog.DIALOGUE_INES_DELIVERED:
		_fail("Inés did not switch to her delivered dialogue after delivery.")
		return

	# Claim the reward from Inés's delivered dialogue.
	ines_speaker.interact(player)
	if (
		not panel.get_option_texts()[0].begins_with("1   Reclamar la recompensa de Mara.")
		or panel.get_option_texts().size() != 3
	):
		_fail("Inés's delivered dialogue does not offer the reward claim option.")
		return
	panel.select_option(0)
	if (
		mission.get_mission_state() != PrototypeMissionService.MissionState.CLAIMED
		or mission.get_shared_money() != 120
		or player.fund_label.text != "Fondo: 120 monedas"
		or not player.mission_label.text.contains("Misión cobrada")
		or not player.mission_label.text.contains("+120 monedas")
		or not panel.get_current_text().contains("120 monedas")
		or mission.claim_mission() != 0
		or mission.get_shared_money() != 120
	):
		_fail(
			"Claiming the mission did not pay 120 coins once and update HUD: state=%d money=%d fund='%s' line='%s'."
			% [
				mission.get_mission_state(),
				mission.get_shared_money(),
				player.fund_label.text,
				panel.get_current_text(),
			]
		)
		return
	panel.close_dialogue()
	for frame: int in range(4):
		await physics_frame
	if ines.dialogue_id != PrototypeDialogueCatalog.DIALOGUE_INES_CLAIMED:
		_fail("Inés did not switch to her claimed dialogue after payment.")
		return
	ines_speaker.interact(player)
	if (
		not panel.get_current_text().contains("Ya tenéis la recompensa de Mara")
		or panel.get_current_text().contains("Reclamar")
	):
		_fail("Inés's claimed dialogue is incorrect.")
		return
	panel.close_dialogue()
	await process_frame

	# Checkpoint restores the mission and delivery while the shared fund persists.
	var checkpoint: Dictionary[String, Variant] = train.get_last_station_checkpoint()
	if not train.restore_station_checkpoint(checkpoint):
		_fail("Could not restore the Pinoazul checkpoint.")
		return
	for frame: int in range(10):
		await physics_frame
	if (
		mission.get_mission_state() != PrototypeMissionService.MissionState.AVAILABLE
		or mission.get_shared_money() != 120
		or player.fund_label.text != "Fondo: 120 monedas"
		or not player.mission_label.text.contains("Habla con Lía a bordo")
		or delivery.is_letter_delivered()
		or ines.dialogue_id != PrototypeDialogueCatalog.DIALOGUE_INES_WAITING
		or not mission.accept_mission()
	):
		_fail(
			"Checkpoint restore did not reset mission/delivery while preserving the 120-coin fund: state=%d money=%d mission='%s'."
			% [mission.get_mission_state(), mission.get_shared_money(), player.mission_label.text]
		)
		return

	print(
		"PASS: mission accepts/completes/claims clearly, Lía carries the mailbag, delivery pays 120 coins once into the shared fund, and checkpoint restores mission state while keeping the fund."
	)
	quit(0)
