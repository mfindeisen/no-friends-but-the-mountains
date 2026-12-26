extends Node3D
class_name TrailCompanion

## Someone on the goat trail who walks on their own legs: Dayê arm in arm at Avîn's
## left (ESCORT), or Mam Rostem going ahead to his post (WALK). In between they stand
## and breathe (IDLE).
##
## The named characters' own models are posed and have no leg pivots, so this builds a
## walking rig in the character's colours (VillagerLook.build_fixed). Where someone
## settles for good (Dayê on her bedding in the şikeft), the chapter swaps in the
## character's own model at the low point of a crouch.

enum State { IDLE, ESCORT, WALK }

## Where the companion walks in Avîn's facing frame (-Z ahead, +X to her right): at
## her left, a hand's breadth behind, so their arms cross behind their backs.
const ESCORT_OFFSET := Vector3(-0.37, 0.0, 0.04)
## How long it takes to fall in at Avîn's side.
const JOIN_TIME: float = 0.8

var avin: AvinController = null
## Ground point at (x, z), as a Vector3; set by the chapter.
var ground_at: Callable = Callable()
var state: State = State.IDLE

var _visual: Node3D = null
var _anim: HumanoidAnimator = null
var _can_lean: bool = false
var _side_shape: CollisionShape3D = null
var _join_t: float = 1.0
var _join_from := Vector3.ZERO
var _join_from_yaw: float = 0.0
var _path := PackedVector3Array()
var _path_i: int = 0
var _walk_speed: float = 1.2
var _on_arrive: Callable = Callable()
var _face_target: Variant = null # Vector3 to turn toward while idle, or null


func _ready() -> void:
	# After Avîn's own physics step, so an escorted companion is placed where she ended up.
	process_physics_priority = 10


## Builds the rig. `leaning` puts the right arm across the shoulders of whoever walks
## at the companion's right (Avîn, while escorting).
func setup(kind: VillagerLook.Kind, colors: Dictionary, body_scale: float, stoop_deg: float, leaning: bool) -> void:
	_setup_with_model(VillagerLook.build_fixed(kind, colors, body_scale), stoop_deg, leaning)


## Builds the rig as one particular villager: the same look the given seed has everywhere
## else in the game (Dapîr Gulê, Hêvî and Azad, see GuleFamily).
func setup_seeded(kind: VillagerLook.Kind, look_seed: int, stoop_deg: float, leaning: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = look_seed
	_setup_with_model(VillagerLook.build(kind, rng), stoop_deg, leaning)


## Builds the rig using a character's own skinned GLB (daye.glb, mam_rostem.glb, ...).
func setup_scene(packed: PackedScene, body_scale: float, stoop_deg: float, leaning: bool) -> void:
	var model := packed.instantiate() as Node3D
	model.scale = Vector3.ONE * body_scale
	_setup_with_model(model, stoop_deg, leaning)


func _setup_with_model(model: Node3D, stoop_deg: float, leaning: bool) -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	model.rotation.x = deg_to_rad(stoop_deg)
	_visual.add_child(model)
	_anim = HumanoidAnimator.new()
	_anim.name = "Animator"
	_can_lean = leaning
	_anim.leaning_on_right = false
	var legs: float = VillagerLook.leg_ratio(model)
	_anim.walk_ref_speed = 2.85 * legs
	_anim.run_ref_speed = 5.35 * legs
	add_child(_anim)
	_anim.bind_to_model(model)


func get_animator() -> HumanoidAnimator:
	return _anim


func set_crouched(crouched: bool, instant: bool = false) -> void:
	if _anim != null:
		if instant:
			_anim.snap_crouch(crouched)
		else:
			_anim.crouched = crouched


func get_yaw() -> float:
	return _visual.rotation.y if _visual != null else 0.0


## Stands still at `pos`, facing `yaw`.
func stand_at(pos: Vector3, yaw: float) -> void:
	state = State.IDLE
	global_position = pos
	_visual.rotation.y = yaw


## Turns toward `pos` while standing (null: keep facing as is).
func face_toward(pos: Variant) -> void:
	_face_target = pos


## Arm in arm at Avîn's left; she cannot run while supporting. `animate` lets the
## companion step over from where they stand instead of appearing at her side.
func start_escort(animate: bool = true) -> void:
	state = State.ESCORT
	_face_target = null
	_join_from = global_position
	_join_from_yaw = get_yaw()
	_join_t = 0.0 if animate else 1.0
	if _anim != null:
		_anim.leaning_on_right = _can_lean
	avin.set_supporting_left(true)
	_attach_side_collider()
	_place_at_side()


func stop_escort() -> void:
	if state != State.ESCORT:
		return
	state = State.IDLE
	if _anim != null:
		_anim.leaning_on_right = false
	avin.set_supporting_left(false)
	_detach_side_collider()


## Walks along `points` (ground positions) at `speed`, then calls `on_arrive`.
func walk_path(points: PackedVector3Array, speed: float, on_arrive: Callable = Callable()) -> void:
	if state == State.ESCORT:
		stop_escort()
	state = State.WALK
	_face_target = null
	_path = points
	_path_i = 0
	_walk_speed = speed
	_on_arrive = on_arrive


func play_action(action_name: String, hold_peak: bool = false) -> void:
	_anim.play_action(action_name, hold_peak)


func release_action() -> void:
	_anim.release_held_action()


func _avin_yaw() -> float:
	return avin.visual_root.rotation.y


func _place_at_side() -> void:
	var yaw: float = _avin_yaw()
	var at_side: Vector3 = avin.global_position + Basis(Vector3.UP, yaw) * ESCORT_OFFSET
	at_side.y = _ground(at_side.x, at_side.z).y
	if _join_t >= 1.0:
		global_position = at_side
		_visual.rotation.y = yaw
		return
	var k: float = _join_t * _join_t * (3.0 - 2.0 * _join_t)
	global_position = _join_from.lerp(at_side, k)
	_visual.rotation.y = lerp_angle(_join_from_yaw, yaw, k)


## The companion's body, as an extra capsule on Avîn, so the pair does not walk the
## companion into the cliff.
func _attach_side_collider() -> void:
	if _side_shape != null:
		return
	_side_shape = CollisionShape3D.new()
	_side_shape.name = "CompanionShape"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 1.4
	_side_shape.shape = cap
	avin.add_child(_side_shape)
	_update_side_collider()


func _detach_side_collider() -> void:
	if _side_shape != null:
		_side_shape.queue_free()
		_side_shape = null


func _update_side_collider() -> void:
	if _side_shape != null:
		_side_shape.position = Basis(Vector3.UP, _avin_yaw()) * ESCORT_OFFSET + Vector3(0.0, 0.72, 0.0)


func _ground(x: float, z: float) -> Vector3:
	if ground_at.is_valid():
		return ground_at.call(x, z)
	return Vector3(x, global_position.y, z)


func _physics_process(delta: float) -> void:
	if _anim == null:
		return
	match state:
		State.ESCORT:
			_update_side_collider()
			_join_t = minf(_join_t + delta / JOIN_TIME, 1.0)
			_place_at_side()
			var avin_speed: float = Vector2(avin.velocity.x, avin.velocity.z).length()
			var avin_anim: HumanoidAnimator = avin.get_animator()
			if avin_anim != null:
				_anim.set_gait_phase(avin_anim.get_gait_phase())
				_anim.slope_grade = avin_anim.slope_grade
			_anim.catching_breath = avin.is_escort_pausing()
			_anim.update_locomotion(delta, avin_speed, false)
		State.WALK:
			var speed: float = 0.0
			if _path_i < _path.size():
				var target: Vector3 = _path[_path_i]
				var to_t := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
				var dist: float = to_t.length()
				if dist < 0.08:
					_path_i += 1
				else:
					speed = _walk_speed
					global_position += to_t / dist * minf(speed * delta, dist)
					_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-to_t.x, -to_t.z), clampf(delta * 6.0, 0.0, 1.0))
				global_position.y = _ground(global_position.x, global_position.z).y
			if _path_i >= _path.size():
				state = State.IDLE
				if _on_arrive.is_valid():
					var cb: Callable = _on_arrive
					_on_arrive = Callable()
					cb.call()
			_anim.update_locomotion(delta, speed, false)
		_:
			if _face_target != null:
				var to_f: Vector3 = (_face_target as Vector3) - global_position
				if Vector2(to_f.x, to_f.z).length() > 0.05:
					_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-to_f.x, -to_f.z), clampf(delta * 3.0, 0.0, 1.0))
			_anim.update_locomotion(delta, 0.0, false)
