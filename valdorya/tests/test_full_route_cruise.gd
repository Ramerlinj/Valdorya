extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var scene: PackedScene = load("res://scenes/prototype_wagon/prototype_wagon.tscn") as PackedScene
	var wagon: Node3D = scene.instantiate() as Node3D
	var train: PrototypeTrainMotion = wagon.get_node("WagonBody") as PrototypeTrainMotion
	var player: PrototypePlayer = wagon.get_node("Player") as PrototypePlayer
	root.add_child(wagon)
	await physics_frame
	var arrived: bool = false
	var frames: int = 0
	for frame: int in range(40000):
		frames = frame
		await physics_frame
		if train.is_at_station() and is_zero_approx(train.travel_speed):
			arrived = true
			break
	if not arrived:
		push_error("FAIL: no arrival, pos=%s status=%s derailed=%s waiting=%s" % [str(train.global_position), train.get_route_status(), str(train.is_derailed()), str(train.is_waiting_for_freight_clear())])
		quit(1)
		return
	if train.is_derailed() or train.is_waiting_for_freight_clear():
		push_error("FAIL: incident on default cruise derailed=%s waiting=%s pos=%s" % [str(train.is_derailed()), str(train.is_waiting_for_freight_clear()), str(train.global_position)])
		quit(1)
		return
	print("FULL ROUTE PASS: frames=", frames, " time=", frames/60.0, " pos=", train.global_position, " guidance='", player.stop_guidance_label.text, "' speed='", player.train_speed_label.text, "'")
	quit(0)
