extends Node3D

class_name PrototypeTrackBlock

## Represents a route-distance section and its occupancy signal.

signal occupancy_changed(block_name: StringName, is_occupied: bool)

@export_range(0.0, 1000.0, 0.1) var start_route_distance: float = 0.0
@export_range(0.0, 1000.0, 0.1) var end_route_distance: float = 10.0
@export var occupied_lamp: MeshInstance3D
@export var clear_lamp: MeshInstance3D
@export var occupied_light: OmniLight3D
@export var clear_light: OmniLight3D

var is_occupied: bool = false
var _invalid_interval_reported: bool = false


func _ready() -> void:
	if not _has_valid_interval():
		_mark_invalid_interval(false)
		return

	_update_signal_visuals()


## Updates occupancy when the train footprint intersects this block.
func update_occupancy(train_front_distance: float, train_rear_distance: float) -> void:
	if not _has_valid_interval():
		_mark_invalid_interval(true)
		return

	var should_be_occupied: bool = (
		train_front_distance >= start_route_distance
		and train_rear_distance <= end_route_distance
	)
	if should_be_occupied == is_occupied:
		return

	is_occupied = should_be_occupied
	_update_signal_visuals()
	occupancy_changed.emit(StringName(name), is_occupied)


func _has_valid_interval() -> bool:
	return end_route_distance > start_route_distance


func _mark_invalid_interval(emit_change: bool) -> void:
	if not _invalid_interval_reported:
		push_error("PrototypeTrackBlock end distance must be after its start distance.")
		_invalid_interval_reported = true
	if is_occupied:
		return

	is_occupied = true
	_update_signal_visuals()
	if emit_change:
		occupancy_changed.emit(StringName(name), is_occupied)


func _update_signal_visuals() -> void:
	if is_instance_valid(occupied_lamp):
		occupied_lamp.visible = is_occupied
	if is_instance_valid(clear_lamp):
		clear_lamp.visible = not is_occupied
	if is_instance_valid(occupied_light):
		occupied_light.visible = is_occupied
	if is_instance_valid(clear_light):
		clear_light.visible = not is_occupied
