extends Node3D
class_name FleeingVillager

## A villager fleeing uphill through the Prologue alley.
##
## The look (model, age, clothing colours) comes from VillagerLook: adults on the
## villager/Avîn rigs, children on their own child rigs, and elders who stoop, lean on
## a stick and walk instead of running. Each villager stays hidden for `start_delay`
## seconds (so families leave a doorway one after another), follows its waypoints,
## and frees itself at the last one, out of view past the pass.

@export var kind: VillagerLook.Kind = VillagerLook.Kind.MAN
@export var move_speed: float = 4.2
@export var waypoints: PackedVector3Array = PackedVector3Array()
@export var start_delay: float = 0.0
@export var carrying: bool = false
@export var look_seed: int = 0
## Off for people who are already in view when they start walking (e.g. Dapîr Gulê
## and her grandchildren going on alone): shown at once, without fading in.
@export var fade_in: bool = true

@onready var _visual: Node3D = $Visual

var _model: Node3D = null
var _animator: HumanoidAnimator = null
var _wp_index: int = 0
var _active: bool = false
var _wait: float = 0.0
var _meshes: Array[GeometryInstance3D] = []
var _shown_for: float = 0.0 # seconds since stepping out of the doorway
var _alpha: float = -1.0 # last applied opacity; -1 = never applied

## Seconds to fade in when stepping out of a doorway.
const FADE_IN_TIME: float = 0.45
## Distance before the last waypoint over which the villager fades out of sight.
const FADE_OUT_DIST: float = 4.0


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = look_seed
	_model = VillagerLook.build(kind, rng)
	_visual.add_child(_model)
	var body_scale: float = _model.scale.y
	var legs: float = VillagerLook.leg_ratio(_model)

	if _is_elder():
		_model.rotation.x = deg_to_rad(-9.0) # stoop forward (model faces -Z)
		_add_walking_stick(body_scale)

	_animator = HumanoidAnimator.new()
	_animator.name = "HumanoidAnimator"
	_animator.walk_ref_speed = 2.6 * legs
	_animator.run_ref_speed = 4.6 * legs
	_animator.carrying_right_shoulder = carrying
	add_child(_animator)
	_animator.bind_to_model(_model)

	for g in _visual.find_children("*", "GeometryInstance3D", true, false):
		_meshes.append(g as GeometryInstance3D)

	_wait = start_delay
	if not fade_in:
		_shown_for = FADE_IN_TIME
	visible = false
	if waypoints.size() >= 2:
		global_position = waypoints[0]
		_face(waypoints[1] - waypoints[0], 1.0)
		_wp_index = 1
		_active = true


func _is_elder() -> bool:
	return VillagerLook.is_elder(kind)


func _add_walking_stick(body_scale: float) -> void:
	var stick := VillagerLook.make_stick(1.05 * body_scale)
	# Planted ahead and to the right, leaning back into the hand.
	stick.position = Vector3(0.3, 0.5, -0.32) * body_scale
	stick.rotation_degrees = Vector3(-10.0, 0.0, 6.0)
	_visual.add_child(stick)


func _face(dir: Vector3, weight: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	var yaw: float = atan2(-dir.x, -dir.z)
	_visual.rotation.y = lerp_angle(_visual.rotation.y, yaw, weight)


func _process(delta: float) -> void:
	if not _active:
		return
	if _wait > 0.0:
		_wait -= delta
		if _wait > 0.0:
			return
	visible = true
	_shown_for += delta

	var target: Vector3 = waypoints[_wp_index]
	var to_target: Vector3 = target - global_position
	var dist: float = to_target.length()
	var step: float = move_speed * delta
	if dist <= step:
		global_position = target
		_wp_index += 1
		if _wp_index >= waypoints.size():
			queue_free() # over the crest, out of sight
		return

	var dir: Vector3 = to_target / dist
	global_position += dir * step
	_face(dir, clampf(delta * 7.5, 0.0, 1.0))
	if _animator != null:
		_animator.update_locomotion(delta, move_speed, not _is_elder() and move_speed >= 3.0)
	_update_fade(dist)


## Fades in out of the doorway and out over the last metres before the pass.
func _update_fade(dist_to_target: float) -> void:
	var opacity: float = clampf(_shown_for / FADE_IN_TIME, 0.0, 1.0)
	if _wp_index == waypoints.size() - 1:
		opacity = minf(opacity, clampf(dist_to_target / FADE_OUT_DIST, 0.0, 1.0))
	if is_equal_approx(opacity, _alpha):
		return
	_alpha = opacity
	for g in _meshes:
		g.transparency = 1.0 - opacity
