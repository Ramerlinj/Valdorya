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
		_fail("Passenger service did not start when the left doors opened.")
		return
	for frame: int in range(45):
		await physics_frame
	doors.activate_door_control(PrototypeTrainDoors.SIDE_LEFT)
	if not await _wait_until(func() -> bool: return is_zero_approx(doors.get_open_progress())):
		_fail("Doors did not finish closing mid-transfer.")
		return
	await physics_frame
	if service.is_service_complete():
		_fail("Passenger service should still be pending after the interrupted transfer.")
		return
	if (
		doors.get_door_prompt(PrototypeTrainDoors.SIDE_LEFT) != "Abrir puertas"
		or doors.get_status_text(PrototypeTrainDoors.SIDE_LEFT) != "PASAJEROS PENDIENTES"
		or doors.get_side_status_short(PrototypeTrainDoors.SIDE_LEFT) != "PENDIENTE"
		or doors.is_departure_confirmed()
		or not doors.is_departure_blocked()
	):
		_fail(
			"Door control requested confirmation with pending passengers: prompt='%s' status='%s' short='%s'."
			% [
				doors.get_door_prompt(PrototypeTrainDoors.SIDE_LEFT),
				doors.get_status_text(PrototypeTrainDoors.SIDE_LEFT),
				doors.get_side_status_short(PrototypeTrainDoors.SIDE_LEFT),
			]
		)
		return
	doors.activate_door_control(PrototypeTrainDoors.SIDE_LEFT)
	if not doors.are_doors_open(PrototypeTrainDoors.SIDE_LEFT):
		_fail("Pressing the door control with pending passengers did not reopen the doors.")
		return
	if doors.is_departure_confirmed():
		_fail("Pending passengers allowed departure confirmation.")
		return
	if not await _wait_until(func() -> bool: return service.is_service_complete()):
		_fail("Passenger service did not complete after reopening.")
		return
	doors.activate_door_control(PrototypeTrainDoors.SIDE_LEFT)
	if not await _wait_until(func() -> bool: return is_zero_approx(doors.get_open_progress())):
		_fail("Doors did not finish closing after service completion.")
		return
	await physics_frame
	if (
		doors.get_door_prompt(PrototypeTrainDoors.SIDE_LEFT) != "Confirmar salida"
		or doors.get_status_text(PrototypeTrainDoors.SIDE_LEFT) != "CIERRE · CONFIRMAR SALIDA"
	):
		_fail("Door control did not offer confirmation after service completion.")
		return
	doors.activate_door_control(PrototypeTrainDoors.SIDE_LEFT)
	if not doors.is_departure_confirmed() or doors.is_departure_blocked():
		_fail("Door control did not confirm departure after service completion.")
		return

	print(
		"PASS: departure confirmation waits for pending passengers and reopens doors instead of confirming early."
	)
	quit(0)
