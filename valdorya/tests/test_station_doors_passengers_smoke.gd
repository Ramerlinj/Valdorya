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


func _run() -> void:
	var scene: PackedScene = load(SCENE_PATH) as PackedScene
	if scene == null:
		_fail("Could not load the prototype scene.")
		return

	var wagon: Node3D = scene.instantiate() as Node3D
	var route: Node3D = wagon.get_node("TrainRoute") as Node3D
	var station: Marker3D = route.get_node("Station_Pinoazul") as Marker3D
	var test_end: Marker3D = route.get_node("RoutePoint_TestEnd") as Marker3D
	var platform: Node3D = wagon.get_node("StationPlatform") as Node3D
	var train: PrototypeTrainMotion = wagon.get_node("WagonBody") as PrototypeTrainMotion
	var doors: PrototypeTrainDoors = wagon.get_node("WagonBody/TrainDoors") as PrototypeTrainDoors
	var door_control: PrototypeDoorControl = (
		doors.get_node("DoorControl") as PrototypeDoorControl
	)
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
		_fail("Train did not stop at Pinoazul.")
		return
	if (
		not doors.is_station_service_active()
		or not doors.is_departure_blocked()
		or door_control.prompt_text != "Abrir puertas"
		or door_control.doorway_shape.disabled
	):
		_fail("Station arrival did not arm the door control correctly.")
		return

	doors.activate_door_control()
	if not doors.are_doors_open() or not door_control.doorway_shape.disabled:
		_fail("Opening at the station did not open the doors and clear the doorway interaction.")
		return
	var service_started: bool = false
	for frame: int in range(90):
		await physics_frame
		if service.is_service_started():
			service_started = true
			break
	if not service_started:
		_fail("Passenger service did not start when the door control opened the doors.")
		return
	var nora: PrototypePassenger = service.get_passenger_by_name("Nora")
	var elena: PrototypePassenger = service.get_passenger_by_name("Elena")
	var tomas: PrototypePassenger = service.get_passenger_by_name("Tomás")
	var transferred: bool = false
	for frame: int in range(500):
		await physics_frame
		if (
			nora.state == PrototypePassenger.State.ON_PLATFORM
			and elena.state == PrototypePassenger.State.ON_BOARD
			and tomas.state == PrototypePassenger.State.ON_BOARD
			and not service.is_transfer_in_progress()
		):
			transferred = true
			break
	if not transferred or service.get_on_board_count() != 2:
		_fail("Passenger boarding/alighting did not complete with the new door control.")
		return

	doors.activate_door_control()
	for frame: int in range(90):
		await physics_frame
		if is_zero_approx(doors.get_open_progress()):
			break
	if (
		doors.are_doors_open()
		or door_control.prompt_text != "Confirmar salida"
		or door_control.doorway_shape.disabled
		or not doors.is_departure_blocked()
	):
		_fail("Door control did not reach departure confirmation after passenger service.")
		return
	doors.activate_door_control()
	if not doors.is_departure_confirmed() or doors.is_departure_blocked():
		_fail("Door control did not confirm departure.")
		return
	train.increase_target_speed()
	var origin: Vector3 = train.global_position
	for frame: int in range(120):
		await physics_frame
	if train.global_position.distance_to(origin) < 0.5:
		_fail("Train did not depart after door control confirmation.")
		return

	var checkpoint: Dictionary[String, Variant] = train.get_last_station_checkpoint()
	if not train.restore_station_checkpoint(checkpoint):
		_fail("Could not restore the Pinoazul checkpoint.")
		return
	for frame: int in range(8):
		await physics_frame
	if (
		service.is_service_started()
		or nora.state != PrototypePassenger.State.ON_BOARD
		or elena.state != PrototypePassenger.State.WAITING_ON_PLATFORM
		or tomas.state != PrototypePassenger.State.WAITING_ON_PLATFORM
		or doors.are_doors_open()
		or door_control.prompt_text != "Abrir puertas"
		or door_control.doorway_shape.disabled
	):
		_fail("Checkpoint restore did not reset doors, door control, and passengers.")
		return

	print(
		"PASS: station arrival, E door control, passenger service, departure confirmation, and checkpoint reset work together."
	)
	quit(0)
