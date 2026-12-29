extends Control

class_name PrototypeDialoguePanel

## Bottom dialogue box with selectable options, shared by every crew role.

signal dialogue_opened(dialogue: PrototypeDialogue)
signal option_selected(
	dialogue_id: StringName,
	line_id: StringName,
	option_index: int,
	action_id: StringName
)
signal dialogue_closed(dialogue_id: StringName)

const MODAL_DIALOGUE_GROUP: StringName = &"prototype_modal_dialogue"

@export var panel_container: PanelContainer
@export var speaker_label: Label
@export var line_label: Label
@export var options_container: VBoxContainer
@export var hint_label: Label

var _dialogue: PrototypeDialogue = null
var _current_line: PrototypeDialogueLine = null
var _option_buttons: Array[Button] = []
var _is_open: bool = false


func _ready() -> void:
	if (
		not is_instance_valid(panel_container)
		or not is_instance_valid(speaker_label)
		or not is_instance_valid(line_label)
		or not is_instance_valid(options_container)
		or not is_instance_valid(hint_label)
	):
		push_error(
			"PrototypeDialoguePanel requires panel, speaker, line, options, and hint references."
		)
		set_process_input(false)
		return

	visible = false


## Reports whether the dialogue box is currently waiting for an option.
func is_open() -> bool:
	return _is_open


## Opens the dialogue graph at its start line. Returns false if busy or invalid.
func open_dialogue(dialogue: PrototypeDialogue) -> bool:
	if _is_open or dialogue == null:
		return false
	var start_line: PrototypeDialogueLine = dialogue.get_start_line()
	if start_line == null:
		push_error(
			"Dialogue '%s' has no start line." % String(dialogue.dialogue_id)
		)
		return false

	_dialogue = dialogue
	_is_open = true
	visible = true
	add_to_group(MODAL_DIALOGUE_GROUP)
	_show_line(start_line)
	dialogue_opened.emit(_dialogue)
	return true


## Closes the dialogue box and releases the modal group.
func close_dialogue() -> void:
	if not _is_open:
		return
	var closed_id: StringName = (
		_dialogue.dialogue_id if _dialogue != null else &""
	)
	_is_open = false
	_dialogue = null
	_current_line = null
	visible = false
	remove_from_group(MODAL_DIALOGUE_GROUP)
	_clear_options()
	dialogue_closed.emit(closed_id)


## Activates the option at the given index of the current line.
func select_option(option_index: int) -> void:
	if not _is_open or _current_line == null:
		return
	if option_index < 0 or option_index >= _current_line.options.size():
		return
	var option: PrototypeDialogueOption = _current_line.options[option_index]
	option_selected.emit(
		_dialogue.dialogue_id,
		_current_line.id,
		option_index,
		option.action_id
	)
	if option.next_id.is_empty():
		close_dialogue()
		return
	var next_line: PrototypeDialogueLine = _dialogue.get_line(option.next_id)
	if next_line == null:
		push_error(
			"Dialogue '%s' option points to missing line '%s'."
			% [String(_dialogue.dialogue_id), String(option.next_id)]
		)
		close_dialogue()
		return
	_show_line(next_line)


## Returns the label of the speaker currently on screen, or an empty string.
func get_current_speaker() -> String:
	if not _is_open:
		return ""
	return speaker_label.text


## Returns the text currently shown in the dialogue box, or an empty string.
func get_current_text() -> String:
	if not _is_open:
		return ""
	return line_label.text


## Returns the visible option texts in display order.
func get_option_texts() -> Array[String]:
	var texts: Array[String] = []
	for button: Button in _option_buttons:
		texts.append(button.text)
	return texts


func _show_line(line: PrototypeDialogueLine) -> void:
	_current_line = line
	var speaker: String = line.speaker
	if speaker.is_empty() and _dialogue != null:
		speaker = _dialogue.default_speaker
	speaker_label.text = speaker
	line_label.text = line.text
	_clear_options()
	for option_index: int in range(line.options.size()):
		var option: PrototypeDialogueOption = line.options[option_index]
		var button: Button = Button.new()
		button.text = "%d · %s" % [option_index + 1, option.text]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0.0, 38.0)
		button.focus_mode = Control.FOCUS_ALL
		button.add_theme_font_size_override("font_size", 16)
		button.pressed.connect(select_option.bind(option_index))
		options_container.add_child(button)
		_option_buttons.append(button)
	hint_label.text = "Elige con 1–%d o el ratón · Esc cerrar" % line.options.size()
	if not _option_buttons.is_empty():
		call_deferred(&"_focus_first_option")


func _focus_first_option() -> void:
	if not _is_open or _option_buttons.is_empty():
		return
	var first_button: Button = _option_buttons[0]
	if is_instance_valid(first_button) and first_button.is_inside_tree():
		first_button.grab_focus()


func _clear_options() -> void:
	for button: Button in _option_buttons:
		if is_instance_valid(button):
			if button.get_parent() != null:
				button.get_parent().remove_child(button)
			button.queue_free()
	_option_buttons.clear()


func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		if key_event.keycode == KEY_ESCAPE or key_event.physical_keycode == KEY_ESCAPE:
			close_dialogue()
			get_viewport().set_input_as_handled()
			return
		if key_event.keycode >= KEY_1 and key_event.keycode <= KEY_9:
			select_option(int(key_event.keycode - KEY_1))
			get_viewport().set_input_as_handled()
