extends Control

class_name PrototypePauseMenu

## Pauses the prototype and provides the main and settings menu screens.

enum Screen {
	MAIN,
	SETTINGS,
}

const PANEL_MAX_WIDTH: float = 520.0
const PANEL_MIN_WIDTH: float = 360.0
const PANEL_WIDTH_RATIO: float = 0.55
const PANEL_HORIZONTAL_MARGIN: float = 24.0
const MODAL_DIALOGUE_GROUP: StringName = &"prototype_modal_dialogue"

signal sway_enabled_changed(enabled: bool)

@export var panel_container: PanelContainer
@export var main_page: Control
@export var settings_page: Control
@export var resume_button: Button
@export var settings_button: Button
@export var settings_back_button: Button
@export var quit_button: Button
@export var sway_toggle: CheckButton

var _current_screen: Screen = Screen.MAIN


func _ready() -> void:
	if (
		not is_instance_valid(panel_container)
		or not is_instance_valid(main_page)
		or not is_instance_valid(settings_page)
		or not is_instance_valid(resume_button)
		or not is_instance_valid(settings_button)
		or not is_instance_valid(settings_back_button)
		or not is_instance_valid(quit_button)
		or not is_instance_valid(sway_toggle)
	):
		push_error("PrototypePauseMenu requires all page, button, and sway toggle references.")
		set_process_input(false)
		return

	if not resume_button.pressed.is_connected(close_menu):
		resume_button.pressed.connect(close_menu)
	if not settings_button.pressed.is_connected(_on_settings_pressed):
		settings_button.pressed.connect(_on_settings_pressed)
	if not settings_back_button.pressed.is_connected(_on_settings_back_pressed):
		settings_back_button.pressed.connect(_on_settings_back_pressed)
	if not quit_button.pressed.is_connected(_on_quit_pressed):
		quit_button.pressed.connect(_on_quit_pressed)
	if not sway_toggle.toggled.is_connected(_on_sway_toggled):
		sway_toggle.toggled.connect(_on_sway_toggled)
	if not get_viewport().size_changed.is_connected(_on_viewport_size_changed):
		get_viewport().size_changed.connect(_on_viewport_size_changed)

	_set_screen(Screen.MAIN)
	_update_sway_toggle_text(sway_toggle.button_pressed)
	_on_viewport_size_changed()


## Returns whether camera sway is enabled in the settings menu.
func is_sway_enabled() -> bool:
	return sway_toggle.button_pressed


## Opens the pause menu and pauses gameplay.
func open_menu() -> void:
	if visible:
		return

	_set_screen(Screen.MAIN)
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	resume_button.grab_focus()


## Closes the pause menu and resumes gameplay.
func close_menu() -> void:
	if not visible:
		return

	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause_menu") or event.is_echo():
		return
	if not get_tree().get_nodes_in_group(MODAL_DIALOGUE_GROUP).is_empty():
		return

	get_viewport().set_input_as_handled()
	if not visible:
		open_menu()
	elif _current_screen == Screen.SETTINGS:
		_set_screen(Screen.MAIN)
		settings_button.grab_focus()
	else:
		close_menu()


func _on_settings_pressed() -> void:
	_set_screen(Screen.SETTINGS)
	sway_toggle.grab_focus()


func _on_settings_back_pressed() -> void:
	_set_screen(Screen.MAIN)
	settings_button.grab_focus()


func _on_quit_pressed() -> void:
	get_tree().paused = false
	get_tree().quit()


func _on_sway_toggled(enabled: bool) -> void:
	_update_sway_toggle_text(enabled)
	sway_enabled_changed.emit(enabled)


func _set_screen(screen: Screen) -> void:
	_current_screen = screen
	main_page.visible = screen == Screen.MAIN
	settings_page.visible = screen == Screen.SETTINGS


func _update_sway_toggle_text(enabled: bool) -> void:
	var state_text: String = "Activado" if enabled else "Desactivado"
	sway_toggle.text = "Balanceo de cámara: %s" % state_text


func _on_viewport_size_changed() -> void:
	var viewport_width: float = get_viewport_rect().size.x
	var available_width: float = maxf(
		viewport_width - PANEL_HORIZONTAL_MARGIN * 2.0,
		0.0
	)
	var desired_width: float = clampf(
		viewport_width * PANEL_WIDTH_RATIO,
		PANEL_MIN_WIDTH,
		PANEL_MAX_WIDTH
	)
	panel_container.custom_minimum_size.x = minf(desired_width, available_width)
