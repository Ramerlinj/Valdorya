extends Interactable

class_name PrototypeDialogueSpeaker

## Generic talk interaction usable by any crew controller that can open dialogues.

@export var dialogue_id: StringName = &""
@export var speaker_display_name: String = ""


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	refresh_prompt()


## Sets the dialogue and display name after the parent passenger has configured itself.
func configure(new_dialogue_id: StringName, new_speaker_name: String) -> void:
	dialogue_id = new_dialogue_id
	speaker_display_name = new_speaker_name
	refresh_prompt()


## Updates the contextual prompt with the current speaker name.
func refresh_prompt() -> void:
	if speaker_display_name.is_empty():
		prompt_text = "Hablar"
	else:
		prompt_text = "Hablar con " + speaker_display_name


## Returns the dialogue graph for this speaker, or null when the id is unknown.
func get_dialogue() -> PrototypeDialogue:
	return PrototypeDialogueCatalog.get_dialogue(dialogue_id)


## Opens this speaker's dialogue on any interactor that implements open_dialogue.
func interact(interactor: Node3D) -> void:
	if interactor == null or not interactor.has_method(&"open_dialogue"):
		return
	var dialogue: PrototypeDialogue = get_dialogue()
	if dialogue == null:
		push_error(
			"PrototypeDialogueSpeaker has no dialogue for id: " + String(dialogue_id)
		)
		return
	interactor.call(&"open_dialogue", dialogue)
