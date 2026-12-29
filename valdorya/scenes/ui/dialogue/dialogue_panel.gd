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

const BUTTON_FONT_SIZE: int = 13
const BUTTON_HEIGHT: float = 30.0
const OPTION_NORMAL_COLOR: Color = Color(0.86, 0.9, 0.92, 1.0)
const OPTION_ACTIVE_COLOR: Color = Color(1.0, 0.98, 0.94, 1.0)

var _dialogue: PrototypeDialogue = null
var _current_line: PrototypeDialogueLine = null
var _option_buttons: Array[Button] = []
var _is_open: bool = false
var _option_normal_style: StyleBoxFlat = StyleBoxFlat.new()
var _option_hover_style: StyleBoxFlat = StyleBoxFlat.new()
var _option_focus_style: StyleBoxFlat = StyleBoxFlat.new()
var _option_pressed_style: StyleBoxFlat = StyleBoxFlat.new()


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

	_build_option_styles()
	visible = false


func _build_option_styles() -> void:
	_option_normal_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_option_hover_style.bg_color = Color(0.3, 0.62, 0.66, 0.16)
	_option_focus_style.bg_color = Color(0.3, 0.62, 0.66, 0.22)
	_option_focus_style.border_width_left = 2
	_option_focus_style.border_color = Color(0.95, 0.8, 0.48, 0.95)
	_option_pressed_style.bg_color = Color(0.3, 0.62, 0.66, 0.3)
	for style: StyleBoxFlat in [
		_option_normal_style,
		_option_hover_style,
		_option_focus_style,
		_option_pressed_style,
	]:
		style.content_margin_left = 10.0
		style.content_margin_right = 10.0
		style.content_margin_top = 4.0
		style.content_margin_bottom = 4.0
		style.corner_radius_top_left = 5
		style.corner_radius_top_right = 5
		style.corner_radius_bottom_right = 5
		style.corner_radius_bottom_left = 5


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
	var dialogue: PrototypeDialogue = _dialogue
	var line_id: StringName = _current_line.id
	option_selected.emit(
		dialogue.dialogue_id,
		line_id,
		option_index,
		option.action_id
	)
	if not _is_open or _dialogue != dialogue:
		return
	if option.next_id.is_empty():
		close_dialogue()
		return
	var next_line: PrototypeDialogueLine = dialogue.get_line(option.next_id)
	if next_line == null:
		push_error(
			"Dialogue '%s' option points to missing line '%s'."
			% [String(dialogue.dialogue_id), String(option.next_id)]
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
		button.text = "%d   %s" % [option_index + 1, option.text]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0.0, BUTTON_HEIGHT)
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
		button.add_theme_color_override("font_color", OPTION_NORMAL_COLOR)
		button.add_theme_color_override("font_hover_color", OPTION_ACTIVE_COLOR)
		button.add_theme_color_override("font_focus_color", OPTION_ACTIVE_COLOR)
		button.add_theme_color_override("font_pressed_color", OPTION_ACTIVE_COLOR)
		button.add_theme_stylebox_override("normal", _option_normal_style)
		button.add_theme_stylebox_override("hover", _option_hover_style)
		button.add_theme_stylebox_override("focus", _option_focus_style)
		button.add_theme_stylebox_override("pressed", _option_pressed_style)
		button.pressed.connect(select_option.bind(option_index))
		options_container.add_child(button)
		_option_buttons.append(button)
	_wire_focus_neighbors()
	var option_count: int = line.options.size()
	if option_count == 0:
		hint_label.text = "Esc cerrar"
	else:
		var option_hint: String = "1" if option_count == 1 else "1–%d" % option_count
		hint_label.text = "%s o clic  ·  Esc cerrar" % option_hint
	if not _option_buttons.is_empty():
		call_deferred(&"_focus_first_option")


func _wire_focus_neighbors() -> void:
	var count: int = _option_buttons.size()
	if count == 0:
		return
	for index: int in range(count):
		var button: Button = _option_buttons[index]
		var previous_button: Button = _option_buttons[(index - 1 + count) % count]
		var next_button: Button = _option_buttons[(index + 1) % count]
		button.focus_neighbor_top = button.get_path_to(previous_button)
		button.focus_neighbor_bottom = button.get_path_to(next_button)
		button.focus_neighbor_left = button.get_path_to(button)
		button.focus_neighbor_right = button.get_path_to(button)
		if count == 1:
			button.focus_next = button.get_path_to(button)
			button.focus_previous = button.get_path_to(button)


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
