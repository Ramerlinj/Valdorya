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
	var route: Node3D = wagon.get_node("TrainRoute") as Node3D
	var station: Marker3D = route.get_node("Station_Pinoazul") as Marker3D
	var test_end: Marker3D = route.get_node("RoutePoint_TestEnd") as Marker3D
	var platform: Node3D = wagon.get_node("StationPlatform") as Node3D
	var train: PrototypeTrainMotion = wagon.get_node("WagonBody") as PrototypeTrainMotion
	var player: PrototypePlayer = wagon.get_node("Player") as PrototypePlayer
	var panel_label: Label3D = (
		wagon.get_node("WagonBody/WagonMeshes/ControlPanelDisplay") as Label3D
	)
	var sign_label: Label3D = wagon.get_node("SpeedLimitSign/LimitText") as Label3D
	var throttle: PrototypeCabLever = (
		wagon.get_node("WagonBody/CabThrottleLever") as PrototypeCabLever
	)
	var freight: PrototypeFreightTrain = (
		wagon.get_node("PrototypeFreightTrain") as PrototypeFreightTrain
	)
	var blocks: Node3D = wagon.get_node("TrackBlocks") as Node3D

	root.add_child(wagon)
	freight.set_physics_process(false)
	for block_node: Node in blocks.get_children():
		var block: PrototypeTrackBlock = block_node as PrototypeTrackBlock
		block.set_occupant_present(&"freight_train", false)
	await physics_frame
	await physics_frame

	# Realistic scale and km/h-based controls.
	if (
		not is_equal_approx(PrototypeTrainMotion.MAX_SPEED_KMH, 40.0)
		or not is_equal_approx(PrototypeTrainMotion.THROTTLE_STEP_KMH, 5.0)
		or not is_equal_approx(PrototypeTrainMotion.INITIAL_SPEED_KMH, 15.0)
		or PrototypeTrainMotion.ACCELERATION_RATE > 0.8
		or PrototypeTrainMotion.SERVICE_BRAKE_RATE >= PrototypeTrainMotion.EMERGENCY_BRAKE_RATE
		or not is_equal_approx(train.get_route_length(), 2000.0)
		or not is_equal_approx(station.position.z, -1500.0)
		or not is_equal_approx(test_end.position.z, -2000.0)
		or blocks.get_child_count() != 21
	):
		_fail(
			"Route/speed calibration is not the expected realistic 2 km / 40 km/h scale: route=%.1f station=%.1f blocks=%d."
			% [train.get_route_length(), station.position.z, blocks.get_child_count()]
		)
		return
	if (
		player.train_speed_label.text != "Velocidad: 15 km/h"
		or not player.stop_guidance_label.visible
		or player.stop_guidance_label.text != "Próxima estación: Pinoazul · 1.5 km"
		or train.get_stop_guidance_severity() != 0
		or not panel_label.text.contains("ACTUAL: 15 km/h")
		or not panel_label.text.contains("OBJETIVO: 15 km/h")
		or not panel_label.text.contains("HACIA PINOAZUL · 1.5 km")
		or not throttle.status_label.text.contains("15 km/h")
		or sign_label.text != "MAX\n20 km/h"
	):
		_fail(
			"Initial HUD/console/lever/sign clarity is wrong: speed='%s' stop='%s' panel='%s' lever='%s' sign='%s'."
			% [
				player.train_speed_label.text,
				player.stop_guidance_label.text,
				panel_label.text,
				throttle.status_label.text,
				sign_label.text,
			]
		)
		return

	# A near stop produces approach guidance, then braking, then a clear stop message.
	station.position = Vector3(0.0, 0.0, -25.0)
	test_end.position = Vector3(0.0, 0.0, -40.0)
	platform.position = Vector3(0.0, 0.0, -25.0)
	var saw_approach: bool = false
	var saw_braking: bool = false
	var stopped: bool = false
	for frame: int in range(900):
		await physics_frame
		var guidance: String = player.stop_guidance_label.text
		if guidance.begins_with("Aproximando a Pinoazul"):
			saw_approach = true
		if guidance.begins_with("Frenando para parar en Pinoazul"):
			saw_braking = true
		if train.is_at_station() and is_zero_approx(train.travel_speed):
			stopped = true
			break
	if not stopped:
		_fail("Train did not stop automatically at the test station marker.")
		return
	await physics_frame
	await physics_frame
	if (
		not saw_approach
		or not saw_braking
		or player.stop_guidance_label.text != "Parada en Pinoazul"
		or not panel_label.text.contains("ESTACIÓN: PINOAZUL")
		or not panel_label.text.contains("ACTUAL: 0 km/h")
		or not panel_label.text.contains("OBJETIVO: 0 km/h")
		or player.train_speed_label.text != "Velocidad: 0 km/h"
	):
		_fail(
			"Stop guidance did not progress clearly: approach=%s braking=%s final='%s' panel='%s' speed='%s'."
			% [
				str(saw_approach),
				str(saw_braking),
				player.stop_guidance_label.text,
				panel_label.text,
				player.train_speed_label.text,
			]
		)
		return

	print(
		"PASS: realistic km/h scale, 2 km route, clear HUD/console/lever/sign units, and step-by-step stop guidance work."
	)
	quit(0)
