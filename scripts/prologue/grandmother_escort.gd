extends Node3D
class_name GrandmotherEscort

## Dapîr Gulê and her grandchildren, Azad and Hêvî, halfway up the burning alley.
##
## Her knees gave out at the terrace wall; the children would not leave her. Avîn stops,
## helps her up, and walks her up to the pass arm in arm (her right arm across Avîn's
## shoulders, Avîn's left arm around her back) while the children follow in Avîn's
## footsteps. Below the crest they part: the three go on over the ridge on their own.
##
## WAITING     Dapîr sits against the wall (a StrandedVillager); the children stand by her.
## ESCORTING   Dapîr walks glued to Avîn's left side; the children trail behind.
## RELEASED    All three are handed to FleeingVillager and walk over the crest.
##
## The three keep the same look throughout: every stage builds its model from the
## same VillagerLook seed.

const VILLAGER_SCENE: PackedScene = preload("res://scenes/characters/FleeingVillager.tscn")
const K := VillagerLook.Kind

enum State { WAITING, ESCORTING, RELEASED }

const GRAN_SEED: int = 5121
const BOY_SEED: int = 5134
const GIRL_SEED: int = 5147

## Where Dapîr walks, in Avîn's facing frame (-Z ahead, +X to her right): at her left,
## a hand's breadth behind, so their arms cross behind their backs.
const GRAN_OFFSET := Vector3(-0.37, 0.0, 0.04)
## Spacing of the breadcrumbs Avîn leaves for the children to follow.
const TRAIL_STEP: float = 0.12
const TRAIL_MAX: int = 80
## Tight offsets in Avîn's facing frame (-Z ahead, +X right) so both children walk close
## enough to literally hold onto Dapîr Gulê's and Avîn's dresses.
const KID_FOLLOW: Array[Dictionary] = [
	{"kind": K.GIRL, "seed": GIRL_SEED, "offset": Vector3(-0.52, 0.0, 0.42), "hem_side": 1},  # Hêvî, right hand on Dapîr's dress
	{"kind": K.BOY, "seed": BOY_SEED, "offset": Vector3(0.16, 0.0, 0.44), "hem_side": -1},    # Azad, left hand on Avîn's dress
]

## Ground position where Dapîr sits, back to the wall, facing the alley (+X).
@export var sit_spot: Vector3 = Vector3.ZERO
## Where the children stand while she sits (ground positions, same order as KID_FOLLOW).
@export var kid_spots: PackedVector3Array = PackedVector3Array()

var avin: AvinController = null
## Ground height at (x, z); set by the Prologue controller.
var ground_at: Callable = Callable()

var state: State = State.WAITING

var _sitting: StrandedVillager = null
var _gran: Node3D = null
var _gran_visual: Node3D = null
var _gran_animator: HumanoidAnimator = null
var _kids: Array[Dictionary] = []
var _trail_pos: PackedVector3Array = PackedVector3Array() # newest first
var _trail_yaw: PackedFloat32Array = PackedFloat32Array()
var _side_shape: CollisionShape3D = null
var _watching_avin: bool = false
var _farewell_relaxed: bool = false
var _farewell_sep_t: float = 0.0
## 0 -> 1 while Dapîr rises and shifts from where she sat to Avîn's side.
var _rise_t: float = 1.0
const RISE_TIME: float = 1.05


func _ready() -> void:
	# Run after Avîn's own physics step, so Dapîr is placed where Avîn ended up.
	process_physics_priority = 10

	_sitting = StrandedVillager.new()
	_sitting.name = "DapirGuleSitting"
	_sitting.kind = K.OLD_WOMAN
	_sitting.pose = StrandedVillager.Pose.SIT_WALL
	_sitting.facing_deg = -90.0
	_sitting.with_stick = true
	_sitting.look_seed = GRAN_SEED
	_sitting.position = sit_spot
	add_child(_sitting)

	for i in range(KID_FOLLOW.size()):
		var spec: Dictionary = KID_FOLLOW[i]
		var root := Node3D.new()
		root.name = "Kid%d" % i
		add_child(root)
		var visual := Node3D.new()
		root.add_child(visual)
		var rng := RandomNumberGenerator.new()
		rng.seed = spec["seed"]
		var model: Node3D = VillagerLook.build(spec["kind"], rng)
		visual.add_child(model)
		var legs: float = VillagerLook.leg_ratio(model)
		var anim := HumanoidAnimator.new()
		anim.walk_ref_speed = 2.6 * legs
		anim.run_ref_speed = 4.6 * legs
		root.add_child(anim)
		anim.bind_to_model(model)
		if i < kid_spots.size():
			root.global_position = kid_spots[i]
		# Turned toward their grandmother until Avîn comes close.
		_face_node(visual, sit_spot - root.global_position, 1.0)
		_kids.append({"root": root, "visual": visual, "anim": anim, "offset": spec["offset"],
			"hem_side": spec["hem_side"], "kind": spec["kind"], "seed": spec["seed"], "legs": legs})


## Where Avîn stands to help Dapîr up: beside her knees, facing uphill.
func help_spot() -> Vector3:
	return sit_spot + Vector3(1.05, 0.0, 0.0)


## The children turn to Avîn as she stops for them.
func watch_avin() -> void:
	_watching_avin = true


## Called at the low point of Avîn's "help_up" crouch: the seated figure is replaced
## by the walking one, who rises with her and shifts over to her left side.
func stand_up_beside_avin(animate_rise: bool = true) -> void:
	_watching_avin = false
	if _sitting != null:
		_sitting.queue_free()
		_sitting = null
	_build_walking_gran()
	_seed_trail()
	_attach_side_collider()
	state = State.ESCORTING
	_rise_t = 0.0 if animate_rise else 1.0
	_place_gran()
	for kid in _kids:
		(kid["anim"] as HumanoidAnimator).holding_hem_side = int(kid["hem_side"])
	if animate_rise:
		_gran_animator.play_action("rise_supported")


## Restores the walk from a save: Dapîr at Avîn's side, the children right behind.
func resume_escort() -> void:
	stand_up_beside_avin(false)
	for kid in _kids:
		(kid["root"] as Node3D).global_position = _trail_target(kid)


## Called as Avîn and Dapîr Gulê stop to part ways: children let go of the dresses and
## lower their arms, and Dapîr Gulê steps off Avîn's shoulder onto her own stick.
func relax_for_farewell() -> void:
	if state != State.ESCORTING:
		return
	_farewell_relaxed = true
	if _gran_animator != null:
		_gran_animator.leaning_on_right = false
	if avin != null:
		avin.set_supporting_left(false)
	for kid in _kids:
		(kid["anim"] as HumanoidAnimator).holding_hem_side = 0


## Below the crest: the three go on without Avîn, slowly, and fade out past the ridge.
func release(crest_points: Array[Vector2]) -> void:
	if state != State.ESCORTING:
		return
	relax_for_farewell()
	state = State.RELEASED
	_detach_side_collider()
	var walkers: Array[Dictionary] = [{"node": _gran, "kind": K.OLD_WOMAN, "seed": GRAN_SEED}]
	for kid in _kids:
		walkers.append({"node": kid["root"], "kind": kid["kind"], "seed": kid["seed"]})
	for w in walkers:
		var from: Vector3 = (w["node"] as Node3D).global_position
		var pts := PackedVector3Array([from])
		var lane: float = clampf(from.x, -1.2, 1.2) * 0.4
		for cp in crest_points:
			if cp.y < from.z - 0.5:
				pts.append(_ground(cp.x + lane, cp.y))
		if pts.size() < 2:
			continue
		var v := VILLAGER_SCENE.instantiate() as FleeingVillager
		v.kind = w["kind"]
		v.look_seed = w["seed"]
		v.move_speed = 1.15 if w["kind"] == K.OLD_WOMAN else 1.3
		v.waypoints = pts
		v.fade_in = false # already in view: no fading in, no waiting
		get_parent().add_child(v)
		(w["node"] as Node3D).queue_free()
	_gran = null
	_kids.clear()


func _build_walking_gran() -> void:
	_gran = Node3D.new()
	_gran.name = "DapirGule"
	add_child(_gran)
	_gran_visual = Node3D.new()
	_gran.add_child(_gran_visual)
	var rng := RandomNumberGenerator.new()
	rng.seed = GRAN_SEED
	var model: Node3D = VillagerLook.build(K.OLD_WOMAN, rng)
	model.rotation.x = deg_to_rad(-6.0) # a little stooped, leaning into Avîn
	_gran_visual.add_child(model)
	var s: float = model.scale.y
	# Her stick in her free (left) hand.
	var stick := VillagerLook.make_stick(1.05 * s)
	stick.position = Vector3(-0.3, 0.5, -0.3) * s
	stick.rotation_degrees = Vector3(-10.0, 0.0, -6.0)
	_gran_visual.add_child(stick)

	_gran_animator = HumanoidAnimator.new()
	_gran_animator.leaning_on_right = true
	# Same reference speeds as Avîn so both step in the same rhythm.
	_gran_animator.walk_ref_speed = avin.walk_speed
	_gran_animator.run_ref_speed = avin.run_speed
	_gran.add_child(_gran_animator)
	_gran_animator.bind_to_model(model)


## Avîn's rotation about Y, the way she faces.
func _avin_yaw() -> float:
	return avin.visual_root.rotation.y


func _place_gran() -> void:
	var yaw: float = _avin_yaw()
	var sep: float = _farewell_sep_t * _farewell_sep_t * (3.0 - 2.0 * _farewell_sep_t)
	var gran_off: Vector3 = GRAN_OFFSET + Vector3(-0.24 * sep, 0.0, -0.06 * sep)
	var at_side: Vector3 = avin.global_position + Basis(Vector3.UP, yaw) * gran_off
	if _rise_t >= 1.0:
		at_side.y = _ground(at_side.x, at_side.z).y
		_gran.global_position = at_side
		_gran_visual.rotation.y = yaw - deg_to_rad(28.0) * sep
		return
	var k: float = _rise_t * _rise_t * (3.0 - 2.0 * _rise_t)
	at_side.y = avin.global_position.y
	_gran.global_position = Vector3(sit_spot.x, avin.global_position.y, sit_spot.z).lerp(at_side, k)
	_gran_visual.rotation.y = lerp_angle(deg_to_rad(-90.0), yaw, k)


## Dapîr's body, as an extra capsule on Avîn, so the pair does not walk her into walls.
func _attach_side_collider() -> void:
	if _side_shape != null:
		return
	_side_shape = CollisionShape3D.new()
	_side_shape.name = "SupportedElderShape"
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
		_side_shape.position = Basis(Vector3.UP, _avin_yaw()) * GRAN_OFFSET + Vector3(0.0, 0.72, 0.0)


func _seed_trail() -> void:
	# A straight path behind Avîn, so the children have somewhere to fall in.
	_trail_pos.clear()
	_trail_yaw.clear()
	var yaw: float = _avin_yaw()
	var back: Vector3 = Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, TRAIL_STEP)
	for i in range(int(3.0 / TRAIL_STEP)):
		var p: Vector3 = avin.global_position + back * float(i)
		p.y = _ground(p.x, p.z).y
		_trail_pos.append(p)
		_trail_yaw.append(yaw)


func _record_trail() -> void:
	var p: Vector3 = avin.global_position
	if not _trail_pos.is_empty() and _flat_dist(p, _trail_pos[0]) < TRAIL_STEP:
		return
	_trail_pos.insert(0, p)
	_trail_yaw.insert(0, _avin_yaw())
	if _trail_pos.size() > TRAIL_MAX:
		_trail_pos.resize(TRAIL_MAX)
		_trail_yaw.resize(TRAIL_MAX)


## Target ground position right at Dapîr Gulê's / Avîn's hem in Avîn's current facing frame.
func _trail_target(kid: Dictionary) -> Vector3:
	var yaw: float = _avin_yaw()
	var off: Vector3 = kid["offset"] as Vector3
	var out: Vector3 = avin.global_position + Basis(Vector3.UP, yaw) * off
	out.y = _ground(out.x, out.z).y
	return out


## Distance along the ground (heights ignored: settling onto the slope is not walking).
func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _ground(x: float, z: float) -> Vector3:
	if ground_at.is_valid():
		return ground_at.call(x, z)
	return Vector3(x, avin.global_position.y if avin != null else 0.0, z)


func _face_node(visual: Node3D, dir: Vector3, weight: float) -> void:
	dir.y = 0.0
	if dir.length_squared() < 0.0004:
		return
	visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-dir.x, -dir.z), weight)


func _physics_process(delta: float) -> void:
	if avin == null or state == State.RELEASED:
		return
	if state == State.WAITING:
		for kid in _kids:
			var root: Node3D = kid["root"]
			if _watching_avin:
				_face_node(kid["visual"], avin.global_position - root.global_position, clampf(delta * 4.0, 0.0, 1.0))
			(kid["anim"] as HumanoidAnimator).update_locomotion(delta, 0.0, false)
		return

	# ESCORTING
	_update_side_collider()
	_record_trail()
	_rise_t = minf(_rise_t + delta / RISE_TIME, 1.0)
	if _farewell_relaxed:
		_farewell_sep_t = minf(_farewell_sep_t + delta / 0.65, 1.0)
	_place_gran()
	var avin_speed: float = Vector2(avin.velocity.x, avin.velocity.z).length()
	var avin_anim: HumanoidAnimator = avin.get_animator()
	if avin_anim != null:
		_gran_animator.set_gait_phase(avin_anim.get_gait_phase())
		_gran_animator.slope_grade = avin_anim.slope_grade
	_gran_animator.catching_breath = avin.is_escort_pausing() and not _farewell_relaxed
	_gran_animator.update_locomotion(delta, avin_speed, false)

	for kid in _kids:
		var root: Node3D = kid["root"]
		var anim: HumanoidAnimator = kid["anim"] as HumanoidAnimator
		if _farewell_relaxed:
			# Standing calmly with arms lowered during the farewell talk.
			_face_node(kid["visual"], avin.global_position - root.global_position, clampf(delta * 4.0, 0.0, 1.0))
			root.global_position.y = _ground(root.global_position.x, root.global_position.z).y
			anim.update_locomotion(delta, 0.0, false)
			continue
		var target: Vector3 = _trail_target(kid)
		var to_t: Vector3 = target - root.global_position
		var flat := Vector2(to_t.x, to_t.z)
		var dist: float = flat.length()
		var speed: float = 0.0
		var anchor_pos: Vector3 = _gran.global_position if int(kid["hem_side"]) > 0 else avin.global_position
		if dist > 0.03:
			# Move briskly to stay glued to the dress hem as Avîn and Dapîr walk.
			speed = minf(maxf(dist * 6.5, avin_speed), 3.6 * float(kid["legs"]))
			var step: float = minf(speed * delta, dist)
			root.global_position += Vector3(to_t.x, 0.0, to_t.z) / dist * step
		# Face forward with the group while walking, angled slightly toward the hem they hold.
		var desired_dir: Vector3 = (anchor_pos - root.global_position) if dist <= 0.16 else to_t
		_face_node(kid["visual"], desired_dir, clampf(delta * 8.5, 0.0, 1.0))
		root.global_position.y = _ground(root.global_position.x, root.global_position.z).y
		var anim_speed: float = avin_speed if (dist <= 0.18 and avin_speed > 0.05) else speed
		if avin_anim != null:
			anim.slope_grade = avin_anim.slope_grade
		anim.update_locomotion(delta, anim_speed, false)
