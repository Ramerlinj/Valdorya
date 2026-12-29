extends SceneTree

const SCENE_PATH: String = "res://scenes/prototype_wagon/prototype_wagon.tscn"


class RoleTestInteractor extends Node3D:
	var opened_dialogue: PrototypeDialogue = null
	var open_count: int = 0

	func open_dialogue(dialogue: PrototypeDialogue) -> bool:
		opened_dialogue = dialogue
		open_count += 1
		return true


var _graphical: bool = false
var _last_option_dialogue: StringName = &""
var _last_option_line: StringName = &""
var _last_option_index: int = -1
var _last_action: StringName = &""
var _option_event_count: int = 0
var _closed_dialogue: StringName = &""


func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)


func _on_option_selected(
	dialogue_id: StringName,
	line_id: StringName,
	option_index: int,
	action_id: StringName
) -> void:
	_last_option_dialogue = dialogue_id
	_last_option_line = line_id
	_last_option_index = option_index
	_last_action = action_id
	_option_event_count += 1


func _on_dialogue_closed(dialogue_id: StringName) -> void:
	_closed_dialogue = dialogue_id


func _key_event(keycode: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	return event


func _focus_owner_is_option(prefix: String) -> bool:
	var focus_owner: Control = root.gui_get_focus_owner()
	if not (focus_owner is Button):
		return false
	return (focus_owner as Button).text.begins_with(prefix)


func _run() -> void:
	_graphical = DisplayServer.get_name() != "headless"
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
	var service: PrototypePassengerService = (
		wagon.get_node("StationPassengers") as PrototypePassengerService
	)
	var player: PrototypePlayer = wagon.get_node("Player") as PrototypePlayer
	var panel: PrototypeDialoguePanel = (
		wagon.get_node("Player/HUD/DialoguePanel") as PrototypeDialoguePanel
	)
	var pause_menu: PrototypePauseMenu = (
		wagon.get_node("Player/HUD/PauseMenu") as PrototypePauseMenu
	)

	root.add_child(wagon)
	train.set_physics_process(false)
	freight.set_physics_process(false)
	for block_node: Node in blocks.get_children():
		var block: PrototypeTrackBlock = block_node as PrototypeTrackBlock
		block.set_occupant_present(&"freight_train", false)
	await physics_frame
	await physics_frame

	if panel == null or pause_menu == null:
		_fail("DialoguePanel or PauseMenu is missing from the player HUD.")
		return
	if panel.is_open() or panel.visible:
		_fail("Dialogue panel should start closed.")
		return
	if not get_nodes_in_group(&"prototype_modal_dialogue").is_empty():
		_fail("Dialogue panel should not join the modal group before opening.")
		return

	var known_ids: Array[StringName] = PrototypeDialogueCatalog.get_known_ids()
	if known_ids.size() < 3:
		_fail("Expected at least three dialogue definitions in the catalog.")
		return
	for dialogue_id: StringName in known_ids:
		var dialogue: PrototypeDialogue = PrototypeDialogueCatalog.get_dialogue(dialogue_id)
		var validation_error: String = PrototypeDialogueCatalog.validate_dialogue(dialogue)
		if not validation_error.is_empty():
			_fail("Dialogue '%s' is invalid: %s" % [String(dialogue_id), validation_error])
			return
		var start_line: PrototypeDialogueLine = dialogue.get_start_line()
		if start_line == null or start_line.options.size() < 2:
			_fail("Dialogue '%s' does not open with choices." % String(dialogue_id))
			return
	if PrototypeDialogueCatalog.get_dialogue(&"unknown") != null:
		_fail("Unknown dialogue ids should not resolve to a graph.")
		return

	var nora: PrototypePassenger = service.get_passenger_by_name("Nora")
	var elena: PrototypePassenger = service.get_passenger_by_name("Elena")
	var tomas: PrototypePassenger = service.get_passenger_by_name("Tomás")
	if nora == null or elena == null or tomas == null:
		_fail("Expected Nora, Elena, and Tomás to be present.")
		return

	var speakers: Array[PrototypeDialogueSpeaker] = []
	var expected_speakers: Array[String] = ["Nora", "Elena", "Tomás"]
	var expected_ids: Array[StringName] = [&"nora", &"elena", &"tomas"]
	var passengers: Array[PrototypePassenger] = [nora, elena, tomas]
	for index: int in range(passengers.size()):
		var speaker: PrototypeDialogueSpeaker = (
			passengers[index].get_node_or_null("DialogueSpeaker") as PrototypeDialogueSpeaker
		)
		if speaker == null:
			_fail("Passenger %s has no DialogueSpeaker." % expected_speakers[index])
			return
		if (
			speaker.dialogue_id != expected_ids[index]
			or speaker.speaker_display_name != expected_speakers[index]
			or speaker.prompt_text != "Hablar con " + expected_speakers[index]
			or speaker.collision_layer != 2
			or speaker.collision_mask != 0
			or speaker.get_node_or_null("CollisionShape3D") == null
		):
			_fail(
				"DialogueSpeaker for %s has wrong metadata, prompt, or collision setup."
				% expected_speakers[index]
			)
			return
		var speaker_dialogue: PrototypeDialogue = speaker.get_dialogue()
		if speaker_dialogue == null or speaker_dialogue.dialogue_id != expected_ids[index]:
			_fail("DialogueSpeaker for %s does not resolve its catalog dialogue." % expected_speakers[index])
			return
		speakers.append(speaker)

	var role_interactor: RoleTestInteractor = RoleTestInteractor.new()
	root.add_child(role_interactor)
	for index: int in range(speakers.size()):
		speakers[index].interact(role_interactor)
		if (
			role_interactor.opened_dialogue == null
			or role_interactor.opened_dialogue.dialogue_id != expected_ids[index]
			or role_interactor.open_count != index + 1
		):
			_fail("Generic role interactor could not open dialogue from speaker %d." % index)
			return
	var plain_node: Node3D = Node3D.new()
	speakers[0].interact(plain_node)
	if role_interactor.open_count != speakers.size():
		_fail("A plain Node3D without open_dialogue should be ignored safely.")
		return
	plain_node.free()

	player.set_physics_process(false)
	player.set_process(false)
	player.set_process_unhandled_input(false)
	player.global_position = train.to_global(Vector3(0.55, 0.0, 0.0))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	player._camera_pitch = 0.0
	player.velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await physics_frame
	await physics_frame
	await process_frame
	player._update_interaction_target()
	if not (player._current_interactable is PrototypeDialogueSpeaker):
		_fail(
			"Interaction ray did not hit Nora's dialogue speaker; prompt='%s' collider=%s."
			% [player.interaction_prompt.text, str(player.interaction_ray.get_collider())]
		)
		return
	if player.interaction_prompt.text != "[E] Hablar con Nora":
		_fail("Unexpected prompt before dialogue: '%s'." % player.interaction_prompt.text)
		return

	panel.option_selected.connect(_on_option_selected)
	panel.dialogue_closed.connect(_on_dialogue_closed)
	player._interact_with_target()
	if (
		not panel.is_open()
		or not panel.visible
		or not player.is_dialogue_open()
		or Input.mouse_mode != Input.MOUSE_MODE_VISIBLE
	):
		_fail("Player interaction did not open the dialogue in modal mouse-visible mode.")
		return
	if not get_nodes_in_group(&"prototype_modal_dialogue").has(panel):
		_fail("Open dialogue was not registered as modal.")
		return
	await process_frame
	var nora_start: PrototypeDialogueLine = (
		PrototypeDialogueCatalog.get_dialogue(&"nora").get_start_line()
	)
	if (
		panel.get_current_speaker() != "Nora"
		or panel.get_current_text() != nora_start.text
		or panel.get_option_texts().size() != nora_start.options.size()
		or panel.get_option_texts()[0] != "1   ¿Viene de muy lejos?"
	):
		_fail("Dialogue panel did not render Nora's opening line and compact options.")
		return
	if player.interaction_prompt.text != "":
		_fail("Interaction prompt should be cleared while dialogue is open.")
		return
	if not _focus_owner_is_option("1"):
		_fail("Opening dialogue did not focus the first option.")
		return
	var start_panel_size: Vector2 = panel.panel_container.size
	if start_panel_size.x > 580.0 or start_panel_size.y > 260.0:
		_fail(
			"Dialogue panel is not compact: size=%s (max 580x260)."
			% str(start_panel_size)
		)
		return
	var option_buttons: Array[Button] = []
	for child: Node in panel.options_container.get_children():
		if child is Button:
			option_buttons.append(child as Button)
	if option_buttons.size() != 3:
		_fail("Expected three option buttons for Nora's opening line.")
		return
	if (
		option_buttons[0].focus_neighbor_top != option_buttons[0].get_path_to(option_buttons[2])
		or option_buttons[0].focus_neighbor_bottom != option_buttons[0].get_path_to(option_buttons[1])
		or option_buttons[1].focus_neighbor_top != option_buttons[1].get_path_to(option_buttons[0])
		or option_buttons[2].focus_neighbor_bottom != option_buttons[2].get_path_to(option_buttons[0])
	):
		_fail("Dialogue option focus neighbors do not wrap predictably.")
		return

	Input.action_press(&"move_forward")
	player._physics_process(0.016)
	Input.action_release(&"move_forward")
	if Vector2(player.velocity.x, player.velocity.z).length() > 0.001:
		_fail("Player kept walking while dialogue was open.")
		return
	var yaw_before: float = player.rotation.y
	var mouse_motion: InputEventMouseMotion = InputEventMouseMotion.new()
	mouse_motion.relative = Vector2(120.0, 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player._unhandled_input(mouse_motion)
	if not is_equal_approx(player.rotation.y, yaw_before):
		_fail("Mouse look changed player rotation while dialogue was open.")
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if player.open_dialogue(PrototypeDialogueCatalog.get_dialogue(&"elena")):
		_fail("A second dialogue should not open over an active one.")
		return

	var escape_event: InputEventKey = _key_event(KEY_ESCAPE)
	if not InputMap.event_is_action(escape_event, &"pause_menu"):
		_fail("Escape test event does not match the pause_menu action.")
		return
	pause_menu._input(escape_event)
	if pause_menu.visible or paused:
		_fail("Pause menu opened over an active dialogue.")
		return

	panel._input(_key_event(KEY_2))
	var nora_bell_line: PrototypeDialogueLine = (
		PrototypeDialogueCatalog.get_dialogue(&"nora").get_line(&"bell")
	)
	if (
		_option_event_count != 1
		or _last_option_dialogue != &"nora"
		or _last_option_line != &"start"
		or _last_option_index != 1
		or _last_action != PrototypeDialogueCatalog.ACTION_ASK_BELL
		or not panel.is_open()
		or panel.get_current_text() != nora_bell_line.text
		or panel.get_option_texts().size() != 1
		or panel.get_option_texts()[0] != "1   Despedirse."
	):
		_fail("Choosing option 2 did not advance to the bell branch with the right signal.")
		return
	await process_frame
	if not _focus_owner_is_option("1"):
		_fail("Advancing dialogue did not focus the new branch option.")
		return
	var branch_size: Vector2 = panel.panel_container.size
	if branch_size.y >= start_panel_size.y:
		_fail(
			"Compact dialogue panel did not shrink for the single option: start=%s branch=%s."
			% [str(start_panel_size), str(branch_size)]
		)
		return

	panel._input(_key_event(KEY_1))
	if (
		panel.is_open()
		or panel.visible
		or player.is_dialogue_open()
		or _closed_dialogue != &"nora"
		or (_graphical and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED)
		or not get_nodes_in_group(&"prototype_modal_dialogue").is_empty()
	):
		_fail("Closing option did not close dialogue and restore controls.")
		return

	player._update_interaction_target()
	player._interact_with_target()
	if not panel.is_open() or panel.get_current_speaker() != "Nora":
		_fail("Could not reopen Nora's dialogue through interaction.")
		return
	panel._input(_key_event(KEY_3))
	if panel.is_open() or player.is_dialogue_open() or _closed_dialogue != &"nora":
		_fail("Direct closing option did not end the conversation.")
		return

	player._update_interaction_target()
	player._interact_with_target()
	if not panel.is_open():
		_fail("Dialogue did not open again for the Escape test.")
		return
	panel._input(escape_event)
	if (
		panel.is_open()
		or player.is_dialogue_open()
		or (_graphical and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED)
	):
		_fail("Escape did not close the active dialogue.")
		return

	player._update_interaction_target()
	player._interact_with_target()
	if not panel.is_open():
		_fail("Dialogue did not open for the dispatched Escape test.")
		return
	Input.parse_input_event(escape_event)
	await process_frame
	await process_frame
	if panel.is_open() or player.is_dialogue_open() or pause_menu.visible or paused:
		_fail("Dispatched Escape did not close dialogue exclusively.")
		return

	pause_menu._input(escape_event)
	if not pause_menu.visible or not paused:
		_fail("Pause menu did not open after dialogue closed.")
		return
	pause_menu.close_menu()
	if paused or (_graphical and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED):
		_fail("Pause menu did not restore gameplay state after closing.")
		return

	if not player.open_dialogue(PrototypeDialogueCatalog.get_dialogue(&"tomas")):
		_fail("Could not open Tomás dialogue directly on the player.")
		return
	player.move_to_checkpoint_spawn("Pinoazul")
	if panel.is_open() or player.is_dialogue_open():
		_fail("Checkpoint restoration did not close the active dialogue.")
		return

	print(
		"PASS: compact dialogue panel, focus wrap, catalog, speakers, role-agnostic interaction, options, controls suppression, pause guard, and checkpoint close work."
	)
	quit(0)
