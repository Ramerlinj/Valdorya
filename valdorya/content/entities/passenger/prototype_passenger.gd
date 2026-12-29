extends Node3D

class_name PrototypePassenger

## Blockout passenger that can wait on a platform, board, ride, and alight.

enum State {
	WAITING_ON_PLATFORM,
	BOARDING,
	ON_BOARD,
	ALIGHTING,
	ON_PLATFORM,
}

@export var display_name: String = "Pasajero"
@export var carries_mailbag: bool = false
@export var dialogue_id: StringName = &""
@export var body_color: Color = Color(0.35, 0.48, 0.56, 1.0)
@export var starts_on_board: bool = false
@export var boards_at_station: bool = true
@export var alights_at_station: bool = false
@export var platform_spot: Vector3 = Vector3.ZERO
@export var wagon_spot: Vector3 = Vector3.ZERO
@export_range(0.0, 3.0, 0.05) var board_delay: float = 0.0
@export_range(0.0, 3.0, 0.05) var alight_delay: float = 0.0
@export_range(0.2, 3.0, 0.05) var transfer_duration: float = 1.1

var state: State = State.WAITING_ON_PLATFORM
var transfer_progress: float = 0.0
var _visual_root: Node3D = null


func _ready() -> void:
	_build_visual()
	_configure_dialogue_speaker()


func _configure_dialogue_speaker() -> void:
	var speaker: PrototypeDialogueSpeaker = (
		get_node_or_null("DialogueSpeaker") as PrototypeDialogueSpeaker
	)
	if speaker == null:
		return
	speaker.configure(dialogue_id, display_name)


## Changes the active dialogue graph used by this passenger's speaker.
func set_dialogue_id(new_dialogue_id: StringName) -> void:
	if dialogue_id == new_dialogue_id:
		return
	dialogue_id = new_dialogue_id
	_configure_dialogue_speaker()


func _build_visual() -> void:
	if is_instance_valid(_visual_root):
		return

	_visual_root = Node3D.new()
	_visual_root.name = "Visual"
	add_child(_visual_root)

	var coat_material: StandardMaterial3D = StandardMaterial3D.new()
	coat_material.albedo_color = body_color
	coat_material.roughness = 0.86
	var trousers_material: StandardMaterial3D = StandardMaterial3D.new()
	trousers_material.albedo_color = body_color.darkened(0.42)
	trousers_material.roughness = 0.92
	var skin_material: StandardMaterial3D = StandardMaterial3D.new()
	skin_material.albedo_color = Color(0.78, 0.62, 0.48, 1.0)
	skin_material.roughness = 0.8
	var hat_material: StandardMaterial3D = StandardMaterial3D.new()
	hat_material.albedo_color = body_color.darkened(0.58)
	hat_material.roughness = 0.9
	var satchel_material: StandardMaterial3D = StandardMaterial3D.new()
	satchel_material.albedo_color = Color(0.28, 0.17, 0.09, 1.0)
	satchel_material.roughness = 0.88

	var torso_mesh: BoxMesh = BoxMesh.new()
	torso_mesh.size = Vector3(0.42, 0.66, 0.25)
	var torso: MeshInstance3D = MeshInstance3D.new()
	torso.name = "Torso"
	torso.position = Vector3(0.0, 0.93, 0.0)
	torso.mesh = torso_mesh
	torso.material_override = coat_material
	_visual_root.add_child(torso)

	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = 0.15
	head_mesh.height = 0.3
	var head: MeshInstance3D = MeshInstance3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 1.42, 0.0)
	head.mesh = head_mesh
	head.material_override = skin_material
	_visual_root.add_child(head)

	var hat_mesh: CylinderMesh = CylinderMesh.new()
	hat_mesh.top_radius = 0.17
	hat_mesh.bottom_radius = 0.19
	hat_mesh.height = 0.09
	var hat: MeshInstance3D = MeshInstance3D.new()
	hat.name = "Hat"
	hat.position = Vector3(0.0, 1.62, 0.0)
	hat.mesh = hat_mesh
	hat.material_override = hat_material
	_visual_root.add_child(hat)

	var leg_mesh: BoxMesh = BoxMesh.new()
	leg_mesh.size = Vector3(0.14, 0.6, 0.16)
	for side: float in [-0.11, 0.11]:
		var leg: MeshInstance3D = MeshInstance3D.new()
		leg.name = "LegLeft" if side < 0.0 else "LegRight"
		leg.position = Vector3(side, 0.3, 0.0)
		leg.mesh = leg_mesh
		leg.material_override = trousers_material
		_visual_root.add_child(leg)

	var satchel_mesh: BoxMesh = BoxMesh.new()
	satchel_mesh.size = (
		Vector3(0.17, 0.27, 0.26) if carries_mailbag else Vector3(0.12, 0.22, 0.2)
	)
	if carries_mailbag:
		satchel_material.albedo_color = Color(0.85, 0.64, 0.2, 1.0)
	var satchel: MeshInstance3D = MeshInstance3D.new()
	satchel.name = "Satchel"
	satchel.position = Vector3(0.29, 0.8, 0.02)
	satchel.mesh = satchel_mesh
	satchel.material_override = satchel_material
	_visual_root.add_child(satchel)


## Updates the blockout walking bob while the passenger crosses the platform or doorway.
func set_walking(is_walking: bool, phase: float) -> void:
	if not is_instance_valid(_visual_root):
		return
	_visual_root.position.y = absf(sin(phase)) * 0.03 if is_walking else 0.0
