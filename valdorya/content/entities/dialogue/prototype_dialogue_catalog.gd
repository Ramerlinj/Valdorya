extends RefCounted

class_name PrototypeDialogueCatalog

## Deterministic dialogue definitions for the blockout characters.

const DIALOGUE_NORA: StringName = &"nora"
const DIALOGUE_ELENA: StringName = &"elena"
const DIALOGUE_TOMAS: StringName = &"tomas"

const ACTION_GREET: StringName = &"greet"
const ACTION_ASK_BELL: StringName = &"ask_bell"
const ACTION_BOARD_TRAIN: StringName = &"board_train"


## Returns every dialogue id available in the prototype catalog.
static func get_known_ids() -> Array[StringName]:
	return [DIALOGUE_NORA, DIALOGUE_ELENA, DIALOGUE_TOMAS]


## Builds the dialogue graph associated with an id, or null when unknown.
static func get_dialogue(dialogue_id: StringName) -> PrototypeDialogue:
	match dialogue_id:
		DIALOGUE_NORA:
			return _build_nora_dialogue()
		DIALOGUE_ELENA:
			return _build_elena_dialogue()
		DIALOGUE_TOMAS:
			return _build_tomas_dialogue()
		_:
			return null


## Checks that every line has text/options and each option points to a valid line.
static func validate_dialogue(dialogue: PrototypeDialogue) -> String:
	if dialogue == null:
		return "dialogue is null"
	if dialogue.lines.is_empty():
		return "dialogue has no lines"
	var start_line: PrototypeDialogueLine = dialogue.get_start_line()
	if start_line == null:
		return "start line '%s' is missing" % String(dialogue.start_id)
	if start_line.options.size() < 2:
		return "start line must offer at least two options"
	for line: PrototypeDialogueLine in dialogue.lines:
		if line == null:
			return "dialogue contains a null line"
		if line.id.is_empty():
			return "dialogue contains a line without id"
		if line.text.strip_edges().is_empty():
			return "line '%s' has no text" % String(line.id)
		if line.options.is_empty():
			return "line '%s' has no options" % String(line.id)
		for option: PrototypeDialogueOption in line.options:
			if option == null:
				return "line '%s' contains a null option" % String(line.id)
			if option.text.strip_edges().is_empty():
				return "line '%s' contains an option without text" % String(line.id)
			if option.next_id.is_empty():
				continue
			if dialogue.get_line(option.next_id) == null:
				return (
					"line '%s' points to missing line '%s'"
					% [String(line.id), String(option.next_id)]
				)
	return ""


static func _build_nora_dialogue() -> PrototypeDialogue:
	var line_far: PrototypeDialogueLine = _line(
		&"far",
		"Nora",
		"Desde Puerto Bruma, con más niebla de la que recuerdo. Antes la línea era el único camino seguro.",
		[_option("Despedirse.")]
	)
	var line_bell: PrototypeDialogueLine = _line(
		&"bell",
		"Nora",
		"A doña Inés la despertaba cada amanecer la campana del pueblo. Dicen que ahora nadie la hace sonar.",
		[_option("Despedirse.")]
	)
	var start_line: PrototypeDialogueLine = _line(
		&"start",
		"Nora",
		"¿Pinoazul? Pensé que ya no vería sus tejados. Gracias por llevar el tren con tanto cuidado.",
		[
			_option("¿Viene de muy lejos?", &"far"),
			_option("¿Conoce a la campanera?", &"bell", ACTION_ASK_BELL),
			_option("Buen viaje, Nora.", &"", ACTION_GREET),
		]
	)

	var dialogue: PrototypeDialogue = PrototypeDialogue.new()
	dialogue.dialogue_id = DIALOGUE_NORA
	dialogue.default_speaker = "Nora"
	dialogue.start_id = &"start"
	dialogue.lines = [start_line, line_far, line_bell]
	return dialogue


static func _build_elena_dialogue() -> PrototypeDialogue:
	var line_destination: PrototypeDialogueLine = _line(
		&"destination",
		"Elena",
		"A la estación del lago. Llevo una carta para mi hermana y noticias del valle.",
		[_option("Que llegue pronto.", &"", ACTION_GREET)]
	)
	var line_bell: PrototypeDialogueLine = _line(
		&"bell",
		"Elena",
		"Solo sé que la campanera, Inés, espera a alguien del tren. La campana calla desde que se apagó el farol.",
		[_option("Lo tendremos en cuenta.", &"", ACTION_GREET)]
	)
	var start_line: PrototypeDialogueLine = _line(
		&"start",
		"Elena",
		"¡Por fin llega El Lucero! Temía quedarme otro día en el andén.",
		[
			_option("¿Adónde se dirige?", &"destination"),
			_option("¿Sabe qué pasa con la campana?", &"bell", ACTION_ASK_BELL),
			_option("Suba con cuidado.", &"", ACTION_BOARD_TRAIN),
		]
	)

	var dialogue: PrototypeDialogue = PrototypeDialogue.new()
	dialogue.dialogue_id = DIALOGUE_ELENA
	dialogue.default_speaker = "Elena"
	dialogue.start_id = &"start"
	dialogue.lines = [start_line, line_destination, line_bell]
	return dialogue


static func _build_tomas_dialogue() -> PrototypeDialogue:
	var line_confirm: PrototypeDialogueLine = _line(
		&"confirm",
		"Tomás",
		"Gracias. El tren de carga siempre me deja esperando en la vía muerta.",
		[_option("Buen viaje.", &"", ACTION_GREET)]
	)
	var line_freight: PrototypeDialogueLine = _line(
		&"freight",
		"Tomás",
		"Lo sé bien. Mejor esperar que lamentar un choque en la niebla.",
		[_option("Paciencia, pues.", &"", ACTION_GREET)]
	)
	var start_line: PrototypeDialogueLine = _line(
		&"start",
		"Tomás",
		"Buenos días. ¿Este vagón sigue hasta el embarcadero? Traigo herramientas para el muelle.",
		[
			_option("Sí, suba.", &"confirm", ACTION_BOARD_TRAIN),
			_option("El tren de carga tiene preferencia.", &"freight"),
			_option("Disculpe, tengo que atender la cabina.", &"", ACTION_GREET),
		]
	)

	var dialogue: PrototypeDialogue = PrototypeDialogue.new()
	dialogue.dialogue_id = DIALOGUE_TOMAS
	dialogue.default_speaker = "Tomás"
	dialogue.start_id = &"start"
	dialogue.lines = [start_line, line_confirm, line_freight]
	return dialogue


static func _line(
	line_id: StringName,
	speaker: String,
	text: String,
	options: Array[PrototypeDialogueOption] = []
) -> PrototypeDialogueLine:
	var line: PrototypeDialogueLine = PrototypeDialogueLine.new()
	line.id = line_id
	line.speaker = speaker
	line.text = text
	line.options = options
	return line


static func _option(
	text: String,
	next_id: StringName = &"",
	action_id: StringName = &""
) -> PrototypeDialogueOption:
	var option: PrototypeDialogueOption = PrototypeDialogueOption.new()
	option.text = text
	option.next_id = next_id
	option.action_id = action_id
	return option
