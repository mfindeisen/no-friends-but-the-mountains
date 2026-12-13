extends Node3D
class_name CameraRig

## Elevated 3/4 cinematic camera (FOV ~38 deg) with smooth damped follow.

@export var target_path: NodePath
@export var follow_offset: Vector3 = Vector3(8.5, 10.5, 11.5)
@export var look_offset: Vector3 = Vector3(0.0, 1.15, -2.0)
@export var follow_damping: float = 4.2

@onready var camera: Camera3D = $Camera3D

var _target: Node3D = null


func _ready() -> void:
	if target_path != NodePath():
		_target = get_node_or_null(target_path) as Node3D
	if _target != null:
		global_position = _target.global_position + follow_offset
		camera.look_at(_target.global_position + look_offset, Vector3.UP)


func set_target(node: Node3D) -> void:
	_target = node
	if _target != null:
		global_position = _target.global_position + follow_offset
		camera.look_at(_target.global_position + look_offset, Vector3.UP)


func _process(delta: float) -> void:
	if _target == null:
		return
	var desired_pos: Vector3 = _target.global_position + follow_offset
	global_position = global_position.lerp(desired_pos, 1.0 - exp(-follow_damping * delta))
	camera.look_at(_target.global_position + look_offset, Vector3.UP)
