extends Node3D

class_name PrototypeTrackCorridor

## Simple blockout rails, sleepers, ballast, and walkable side strips until the world milestone.

const Ballast_Thickness: float = 0.12
const Rail_Size: float = 0.12
const Sleeper_Height: float = 0.06
const Sleeper_Depth: float = 0.22
const Minimum_Segment_Length: float = 0.01

@export_range(0.0, 200.0, 0.5) var track_start_z: float = 12.0
@export_range(-2500.0, 0.0, 0.5) var track_end_z: float = -2024.0
@export_range(0.8, 3.0, 0.05) var rail_gauge: float = 1.4
@export_range(0.5, 6.0, 0.05) var walkway_width: float = 1.9
@export_range(1.0, 4.0, 0.05) var walkway_inner_offset: float = 1.8
@export var walkway_top_y: float = -0.55
@export_range(0.05, 1.0, 0.01) var walkway_thickness: float = 0.24
@export_range(0.5, 6.0, 0.1) var sleeper_spacing: float = 2.0
@export_range(-2500.0, 0.0, 0.5) var platform_gap_center_z: float = -1500.0
@export_range(0.0, 80.0, 0.5) var platform_gap_length: float = 28.0


func _ready() -> void:
	if track_end_z >= track_start_z:
		push_error("PrototypeTrackCorridor requires track_end_z below track_start_z.")
		return
	if walkway_width <= 0.0 or walkway_thickness <= 0.0 or sleeper_spacing <= 0.0:
		push_error("PrototypeTrackCorridor walkway and sleeper dimensions must be positive.")
		return

	var ballast_material: StandardMaterial3D = _make_material(
		Color(0.24, 0.22, 0.18, 1.0),
		0.0,
		0.96
	)
	var rail_material: StandardMaterial3D = _make_material(
		Color(0.42, 0.45, 0.46, 1.0),
		0.65,
		0.56
	)
	var sleeper_material: StandardMaterial3D = _make_material(
		Color(0.25, 0.18, 0.12, 1.0),
		0.0,
		0.9
	)
	var walkway_material: StandardMaterial3D = _make_material(
		Color(0.45, 0.44, 0.4, 1.0),
		0.0,
		0.95
	)

	var corridor_length: float = track_start_z - track_end_z
	var corridor_center_z: float = (track_start_z + track_end_z) * 0.5
	_build_ballast(corridor_length, corridor_center_z, ballast_material)
	_build_rails(corridor_length, corridor_center_z, rail_material)
	_build_sleepers(corridor_length, sleeper_material)

	var center_offset: float = walkway_inner_offset + walkway_width * 0.5
	_build_walkway_segment(
		&"RightWalkway",
		&"RightWalkwayCollision",
		center_offset,
		corridor_length,
		corridor_center_z,
		walkway_material
	)
	_build_left_walkway(corridor_length, corridor_center_z, center_offset, walkway_material)


func _make_material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material


func _build_ballast(corridor_length: float, center_z: float, material: Material) -> void:
	var ballast_width: float = walkway_inner_offset * 2.0
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(ballast_width, Ballast_Thickness, corridor_length)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = &"BallastBed"
	instance.mesh = mesh
	instance.position = Vector3(
		0.0,
		walkway_top_y - 0.04 - Ballast_Thickness * 0.5,
		center_z
	)
	instance.material_override = material
	add_child(instance)


func _build_rails(corridor_length: float, center_z: float, material: Material) -> void:
	var half_gauge: float = rail_gauge * 0.5
	for side: float in [-1.0, 1.0]:
		var mesh: BoxMesh = BoxMesh.new()
		mesh.size = Vector3(Rail_Size, Rail_Size, corridor_length)
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.name = &"LeftRail" if side < 0.0 else &"RightRail"
		instance.mesh = mesh
		instance.position = Vector3(
			half_gauge * side,
			walkway_top_y - 0.02,
			center_z
		)
		instance.material_override = material
		add_child(instance)


func _build_sleepers(corridor_length: float, material: Material) -> void:
	var sleeper_count: int = int(floor(corridor_length / sleeper_spacing))
	if sleeper_count <= 0:
		return

	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(rail_gauge + 0.9, Sleeper_Height, Sleeper_Depth)
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = sleeper_count
	for index: int in range(sleeper_count):
		var sleeper_z: float = track_start_z - sleeper_spacing * (float(index) + 0.5)
		multimesh.set_instance_transform(
			index,
			Transform3D(
				Basis.IDENTITY,
				Vector3(0.0, walkway_top_y - Sleeper_Height * 0.5, sleeper_z)
			)
		)
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = &"Sleepers"
	instance.multimesh = multimesh
	instance.material_override = material
	add_child(instance)


func _build_left_walkway(
	corridor_length: float,
	center_z: float,
	x_center: float,
	material: Material
) -> void:
	var gap_high_z: float = platform_gap_center_z + platform_gap_length * 0.5
	var gap_low_z: float = platform_gap_center_z - platform_gap_length * 0.5
	var gap_start: float = clampf(gap_high_z, track_end_z, track_start_z)
	var gap_end: float = clampf(gap_low_z, track_end_z, track_start_z)
	if gap_start > gap_end:
		_build_walkway_segment(
			&"LeftWalkwayFront",
			&"LeftWalkwayFrontCollision",
			-x_center,
			track_start_z - gap_start,
			(track_start_z + gap_start) * 0.5,
			material
		)
		_build_walkway_segment(
			&"LeftWalkwayRear",
			&"LeftWalkwayRearCollision",
			-x_center,
			gap_end - track_end_z,
			(gap_end + track_end_z) * 0.5,
			material
		)
		return

	_build_walkway_segment(
		&"LeftWalkway",
		&"LeftWalkwayCollision",
		-x_center,
		corridor_length,
		center_z,
		material
	)


func _build_walkway_segment(
	mesh_name: StringName,
	collision_name: StringName,
	x_center: float,
	length: float,
	center_z: float,
	material: Material
) -> void:
	if length <= Minimum_Segment_Length:
		return

	var thickness_top_center_y: float = walkway_top_y - walkway_thickness * 0.5
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(walkway_width, walkway_thickness, length)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.position = Vector3(x_center, thickness_top_center_y, center_z)
	instance.material_override = material
	add_child(instance)

	var body: StaticBody3D = StaticBody3D.new()
	body.name = collision_name
	body.position = Vector3(x_center, thickness_top_center_y, center_z)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(walkway_width, walkway_thickness, length)
	var collision_shape: CollisionShape3D = CollisionShape3D.new()
	collision_shape.name = &"CollisionShape3D"
	collision_shape.shape = shape
	body.add_child(collision_shape)
	add_child(body)
