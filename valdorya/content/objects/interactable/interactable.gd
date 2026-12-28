extends StaticBody3D

class_name Interactable

## Base class for physical objects that can be used by the player.

@export var prompt_text: String = "Interact"


func interact(_interactor: Node3D) -> void:
	pass
