extends Node3D
class_name GrandmotherEscort

## Dapîr Gulê and her grandchildren, Azad and Hêvî, halfway up the burning alley.
##
## Her knees gave out at the terrace wall; the children would not leave her. Avîn stops
## and helps her up; from there Dapîr climbs on her own stick at her own slow pace along
## `route`, supported on each side by the children, while Avîn is free to go ahead. Dapîr never
## overtakes Avîn: she stops and waits when Avîn falls behind or stands close by. Once,
## midway up, she stops to catch her breath. When Avîn gets far ahead she calls after her
## (`called_out`, for a short non-blocking line). Below the crest they may part.
##
## WAITING     Dapîr sits against the wall (a StrandedVillager); the children stand by her.
## ESCORTING   Dapîr walks the route behind Avîn; the children steady her at each side.
## RELEASED    All three are handed to FleeingVillager and walk over the crest.
##
## The three keep the same look throughout: every stage builds its model from the
## same VillagerLook seed.

## Avîn is `call_distance` or more ahead: show call-out line `index` (0..CALL_LINES-1).
signal called_out(index: int)

const VILLAGER_SCENE: PackedScene = preload("res://scenes/characters/FleeingVillager.tscn")
const K := VillagerLook.Kind

enum State { WAITING, ESCORTING, RELEASED }

const GRAN_SEED: int = 5121
const BOY_SEED: int = 5134
const GIRL_SEED: int = 5147

## Where Dapîr stands up, in Avîn's facing frame (-Z ahead, +X to her right): at her left.
const RISE_OFFSET := Vector3(-0.45, 0.0, 0.05)
## Offsets in Dapîr's facing frame (-Z ahead, +X right): both children walk at her sides,
## each steadying her with the inner arm.
const KID_FOLLOW: Array[Dictionary] = [
	{"kind": K.GIRL, "seed": GIRL_SEED, "offset": Vector3(-0.41, 0.0, -0.09), "support_side": 1},  # Hêvî, right arm supporting Dapîr's left side
	{"kind": K.BOY, "seed": BOY_SEED, "offset": Vector3(0.39, 0.0, -0.09), "support_side": -1},    # Azad, left arm supporting Dapîr's right side
]
## How many call-out lines there are (called_out cycles through them).
const CALL_LINES: int = 3

## Ground position where Dapîr sits, back to the wall, facing the alley (+X).
@export var sit_spot: Vector3 = Vector3.ZERO
## Where the children stand while she sits (ground positions, same order as KID_FOLLOW).
@export var kid_spots: PackedVector3Array = PackedVector3Array()
## Dapîr's walking pace on the climb (m/s); Avîn walks 2.85.
@export var walk_speed: float = 1.2
## She stops once this close to Avîn (flat metres) and waits for her to go on.
@export var follow_gap: float = 2.0
## Avîn this far ahead (flat metres): Dapîr calls after her.
@export var call_distance: float = 9.0
## Beyond this Avîn is out of earshot: no more calling.
@export var call_max_distance: float = 30.0
## Seconds between two calls.
@export var call_cooldown: float = 12.0
## If she has not stopped for breath yet, she does once the route takes her past this z.
@export var auto_breath_z: float = -45.0
@export var breath_seconds: float = 3.6

var avin: AvinController = null
## Ground height at (x, z); set by the Prologue controller.
var ground_at: Callable = Callable()
## Ground points Dapîr climbs along, uphill (z decreasing); set by the Prologue controller.
var route: PackedVector3Array = PackedVector3Array()

var state: State = State.WAITING

var _sitting: StrandedVillager = null
var _gran: Node3D = null
var _gran_visual: Node3D = null
var _gran_animator: HumanoidAnimator = null
var _kids: Array[Dictionary] = []
var _watching_avin: bool = false
var _farewell_relaxed: bool = false
## 0 -> 1 while Dapîr rises and shifts from where she sat to Avîn's side.
var _rise_t: float = 1.0
var _rise_to: Vector3 = Vector3.ZERO
var _rise_yaw: float = 0.0
const RISE_TIME: float = 1.05
var _route_index: int = 0
var _speed: float = 0.0
var _breath_left: float = 0.0
var _breath_taken: bool = false
var _call_wait: float = 6.0
var _next_call: int = 0


func _ready() -> void:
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
			"support_side": spec["support_side"], "kind": spec["kind"], "seed": spec["seed"], "legs": legs})


## Where Avîn stands to help Dapîr up: beside her knees, facing uphill.
func help_spot() -> Vector3:
	return sit_spot + Vector3(1.05, 0.0, 0.0)


## The children turn to Avîn as she stops for them.
func watch_avin() -> void:
	_watching_avin = true


## Called at the low point of Avîn's "help_up" crouch: the seated figure is replaced by
## the walking one, who rises with her help and steps off on her own stick.
func stand_up_beside_avin(animate_rise: bool = true) -> void:
	_watching_avin = false
	if _sitting != null:
		_sitting.queue_free()
		_sitting = null
	_build_walking_gran()
	state = State.ESCORTING
	_rise_yaw = avin.visual_root.rotation.y
	_rise_to = avin.global_position + Basis(Vector3.UP, _rise_yaw) * RISE_OFFSET
	_rise_to.y = _ground(_rise_to.x, _rise_to.z).y
	_rise_t = 0.0 if animate_rise else 1.0
	_place_rising_gran()
	_route_index = _first_route_index_above(_gran.global_position.z)
	_gran_animator.supported_by_children = true
	for kid in _kids:
		(kid["anim"] as HumanoidAnimator).supporting_adult_side = int(kid["support_side"])
	if animate_rise:
		_gran_animator.play_action("rise_supported")


## Restores the climb from a save: Dapîr a few steps downhill of Avîn, children supporting her sides.
func resume_escort() -> void:
	stand_up_beside_avin(false)
	var back: Vector3 = avin.global_position + Vector3(0.0, 0.0, 1.6)
	_gran.global_position = _ground(back.x, back.z)
	_gran_visual.rotation.y = 0.0
	_route_index = _first_route_index_above(_gran.global_position.z)
	for kid in _kids:
		(kid["root"] as Node3D).global_position = _kid_target(kid)
	# Already paused once if the save was made further up than the pause point.
	_breath_taken = _gran.global_position.z < auto_breath_z


## Dapîr stops for a few seconds to catch her breath (only the first time it is asked,
## and only while she is climbing).
func pause_for_breath() -> bool:
	if state != State.ESCORTING or _breath_taken or _farewell_relaxed or _rise_t < 1.0:
		return false
	_breath_taken = true
	_breath_left = breath_seconds
	return true


func is_climbing() -> bool:
	return state == State.ESCORTING and not _farewell_relaxed


## Flat distance from Avîn to the nearest of the three (INF once they are gone).
func group_distance_to(pos: Vector3) -> float:
	if state != State.ESCORTING or _gran == null:
		return INF
	var best: float = _flat_dist(_gran.global_position, pos)
	for kid in _kids:
		best = minf(best, _flat_dist((kid["root"] as Node3D).global_position, pos))
	return best


## Called as Avîn and Dapîr Gulê stop to part ways: the children lower their arms and
## turn to Avîn with their grandmother.
func relax_for_farewell() -> void:
	if state != State.ESCORTING:
		return
	_farewell_relaxed = true
	_breath_left = 0.0
	if _gran_animator != null:
		_gran_animator.supported_by_children = false
	for kid in _kids:
		(kid["anim"] as HumanoidAnimator).supporting_adult_side = 0


## Below the crest: the three go on without Avîn, slowly, and fade out past the ridge.
func release(crest_points: Array[Vector2]) -> void:
	if state != State.ESCORTING:
		return
	relax_for_farewell()
	state = State.RELEASED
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
	model.rotation.x = deg_to_rad(-9.0) # stooped over her stick
	_gran_visual.add_child(model)
	var s: float = model.scale.y
	# Her stick planted ahead in her right hand, clear of Azad beside her.
	var stick := VillagerLook.make_stick(1.05 * s)
	stick.position = Vector3(0.22, 0.49, -0.40) * s
	stick.rotation_degrees = Vector3(-10.0, 0.0, 4.0)
	_gran_visual.add_child(stick)

	var legs: float = VillagerLook.leg_ratio(model)
	_gran_animator = HumanoidAnimator.new()
	_gran_animator.walk_ref_speed = 2.6 * legs
	_gran_animator.run_ref_speed = 4.6 * legs
	_gran.add_child(_gran_animator)
	_gran_animator.bind_to_model(model)


func _place_rising_gran() -> void:
	var k: float = _rise_t * _rise_t * (3.0 - 2.0 * _rise_t)
	var from := Vector3(sit_spot.x, _rise_to.y, sit_spot.z)
	_gran.global_position = from.lerp(_rise_to, k)
	_gran_visual.rotation.y = lerp_angle(deg_to_rad(-90.0), _rise_yaw, k)


func _first_route_index_above(z: float) -> int:
	for i in range(route.size()):
		if route[i].z < z - 0.3:
			return i
	return route.size()


## Where a child walks: right beside Dapîr, in her facing frame.
func _kid_target(kid: Dictionary) -> Vector3:
	var off: Vector3 = kid["offset"] as Vector3
	var out: Vector3 = _gran.global_position + Basis(Vector3.UP, _gran_visual.rotation.y) * off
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


## The world holds still while a dialogue, the pause menu or the satchel is open.
func _world_paused() -> bool:
	return GameState.is_dialogue_active or GameState.is_pause_open or GameState.is_inventory_open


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
	if _rise_t < 1.0:
		_rise_t = minf(_rise_t + delta / RISE_TIME, 1.0)
		_place_rising_gran()
		_gran_animator.update_locomotion(delta, 0.0, false)
		_update_kids(delta, 0.0)
		return

	var want_speed: float = 0.0
	var dir := Vector3.ZERO
	var to_avin: Vector3 = avin.global_position - _gran.global_position
	var avin_dist: float = _flat_dist(avin.global_position, _gran.global_position)
	if _farewell_relaxed:
		_face_node(_gran_visual, to_avin, clampf(delta * 4.0, 0.0, 1.0))
	elif not _world_paused():
		if _breath_left > 0.0:
			_breath_left = maxf(_breath_left - delta, 0.0)
		elif not _breath_taken and _gran.global_position.z < auto_breath_z:
			pause_for_breath()
		# She climbs while Avîn is level with her or ahead, and not right beside her.
		var avin_ahead: bool = avin.global_position.z < _gran.global_position.z + 1.0
		if _breath_left <= 0.0 and avin_ahead and avin_dist > follow_gap and _route_index < route.size():
			var target: Vector3 = route[_route_index]
			var flat := Vector3(target.x - _gran.global_position.x, 0.0, target.z - _gran.global_position.z)
			if flat.length() < 0.25:
				_route_index += 1
			else:
				dir = flat.normalized()
				want_speed = walk_speed
		_update_call_out(delta, avin_dist)

	_speed = move_toward(_speed, want_speed, delta * (2.4 if want_speed > _speed else 3.5))
	if _speed > 0.01:
		if dir == Vector3.ZERO and _route_index < route.size():
			dir = Vector3(route[_route_index].x - _gran.global_position.x, 0.0, route[_route_index].z - _gran.global_position.z).normalized()
		var before_y: float = _gran.global_position.y
		var p: Vector3 = _gran.global_position + dir * _speed * delta
		_gran.global_position = _ground(p.x, p.z)
		_gran_animator.slope_grade = (_gran.global_position.y - before_y) / maxf(_speed * delta, 0.001)
		_face_node(_gran_visual, dir, clampf(delta * 6.0, 0.0, 1.0))
	elif not _farewell_relaxed and avin_dist < 6.0:
		# Standing: she keeps an eye on Avîn.
		_face_node(_gran_visual, to_avin, clampf(delta * 2.5, 0.0, 1.0))
	else:
		_gran_animator.slope_grade = 0.0
	_gran_animator.catching_breath = _breath_left > 0.0
	_gran_animator.update_locomotion(delta, _speed, false)
	_update_kids(delta, _speed)


func _update_call_out(delta: float, avin_dist: float) -> void:
	_call_wait = maxf(_call_wait - delta, 0.0)
	if _call_wait > 0.0 or avin_dist < call_distance or avin_dist > call_max_distance:
		return
	if avin.global_position.z > _gran.global_position.z:
		return # Avîn is below her, not running ahead
	_call_wait = call_cooldown
	called_out.emit(_next_call)
	_next_call = (_next_call + 1) % CALL_LINES


func _update_kids(delta: float, gran_speed: float) -> void:
	for kid in _kids:
		var root: Node3D = kid["root"]
		var anim: HumanoidAnimator = kid["anim"] as HumanoidAnimator
		if _farewell_relaxed:
			# Standing calmly with arms lowered during the farewell talk.
			_face_node(kid["visual"], avin.global_position - root.global_position, clampf(delta * 4.0, 0.0, 1.0))
			root.global_position.y = _ground(root.global_position.x, root.global_position.z).y
			anim.update_locomotion(delta, 0.0, false)
			continue
		var target: Vector3 = _kid_target(kid)
		var to_t: Vector3 = target - root.global_position
		var flat := Vector2(to_t.x, to_t.z)
		var dist: float = flat.length()
		var speed: float = 0.0
		if dist > 0.03:
			# Briskly enough to stay right at her side.
			speed = minf(maxf(dist * 6.5, gran_speed), 3.6 * float(kid["legs"]))
			var step: float = minf(speed * delta, dist)
			root.global_position += Vector3(to_t.x, 0.0, to_t.z) / dist * step
		# Face Dapîr's heading once in place, angled slightly inward to steady her.
		var desired_dir: Vector3 = to_t
		if dist <= 0.22:
			var inward: float = -deg_to_rad(10.0) * float(kid["support_side"])
			desired_dir = Basis(Vector3.UP, _gran_visual.rotation.y + inward) * Vector3.FORWARD
		_face_node(kid["visual"], desired_dir, clampf(delta * 8.5, 0.0, 1.0))
		root.global_position.y = _ground(root.global_position.x, root.global_position.z).y
		var anim_speed: float = gran_speed if (dist <= 0.22 and gran_speed > 0.05) else speed
		if dist <= 0.22 and gran_speed > 0.05 and _gran_animator != null:
			anim.set_gait_phase(_gran_animator.get_gait_phase())
		anim.slope_grade = _gran_animator.slope_grade
		anim.update_locomotion(delta, anim_speed, false)
