extends Resource

class_name PrototypeDialogueLine

## A single spoken line with optional selectable responses.

@export var id: StringName = &""
@export var speaker: String = ""
@export_multiline var text: String = ""
@export var options: Array[PrototypeDialogueOption] = []
