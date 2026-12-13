extends Node3D
class_name FleeingVillager

## Background/corridor fleeing villager moving uphill along a path of points.

@export var move_speed: float = 2.6
@export var waypoints: PackedVector3Array = PackedVector3Array()
@export var loop_run: bool = true

@onready var _visual: Node3D = $Visual

var _wp_index: int = 0
var _bob_phase: float = 0.0
var _active: bool = false


func _ready() -> void:
	_bob_phase = randf() * TAU
	if waypoints.size() >= 2:
		global_position = waypoints[0]
		_wp_index = 1
		_active = true


func _process(delta: float) -> void:
	if not _active or waypoints.size() < 2:
		return
	var target: Vector3 = waypoints[_wp_index]
	var to_target: Vector3 = target - global_position
	var dist: float = to_target.length()
	if dist < 0.25:
		_wp_index += 1
		if _wp_index >= waypoints.size():
			if loop_run:
				global_position = waypoints[0]
				_wp_index = 1
			else:
				_active = false
				return
		return

	var dir: Vector3 = to_target / dist
	global_position += dir * move_speed * delta
	var yaw: float = atan2(-dir.x, -dir.z)
	_visual.rotation.y = lerp_angle(_visual.rotation.y, yaw, clampf(delta * 6.0, 0.0, 1.0))

	_bob_phase += delta * 8.5
	_visual.position.y = absf(sin(_bob_phase)) * 0.065
	_visual.rotation.z = sin(_bob_phase) * 0.04
