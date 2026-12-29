extends Resource

class_name PrototypeDialogue

## Branching conversation graph whose lines are linked by option target ids.

@export var dialogue_id: StringName = &""
@export var default_speaker: String = ""
@export var start_id: StringName = &"start"
@export var lines: Array[PrototypeDialogueLine] = []


## Returns the configured opening line, or null when the graph is incomplete.
func get_start_line() -> PrototypeDialogueLine:
	return get_line(start_id)


## Returns the line with the given id, or null when it does not exist.
func get_line(line_id: StringName) -> PrototypeDialogueLine:
	for line: PrototypeDialogueLine in lines:
		if line != null and line.id == line_id:
			return line
	return null
