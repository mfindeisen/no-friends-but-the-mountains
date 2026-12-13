extends Node3D
class_name FleeingVillager

## Fleeing villager running uphill along waypoints with full articulated limb motion.

@export var move_speed: float = 4.2
@export var waypoints: PackedVector3Array = PackedVector3Array()
@export var loop_run: bool = true

@onready var _visual: Node3D = $Visual
@onready var _model: Node3D = $Visual/VillagerModel

var _animator: HumanoidAnimator = null
var _wp_index: int = 0
var _active: bool = false


func _ready() -> void:
	_animator = HumanoidAnimator.new()
	_animator.name = "HumanoidAnimator"
	_animator.walk_ref_speed = 2.6
	_animator.run_ref_speed = 4.6
	_animator.carrying_right_shoulder = true
	add_child(_animator)
	_animator.bind_to_model(_model)

	if waypoints.size() >= 2:
		global_position = waypoints[0]
		_wp_index = 1
		_active = true


func _process(delta: float) -> void:
	if not _active or waypoints.size() < 2:
		if _animator != null:
			_animator.update_locomotion(delta, 0.0, false)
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
	_visual.rotation.y = lerp_angle(_visual.rotation.y, yaw, clampf(delta * 7.5, 0.0, 1.0))

	if _animator != null:
		_animator.update_locomotion(delta, move_speed, move_speed >= 3.4)
