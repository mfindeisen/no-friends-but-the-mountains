extends Node3D
class_name StrandedVillager

## A villager who is not running: someone too old or too spent to climb, sitting at the
## edge of the alley, kneeling over somebody, or lying on the ground. Nothing here says
## whether a lying figure is hurt, unconscious or worse; the game leaves that open, in
## keeping with the rule of showing tragedy through stillness, never through gore.
##
## The pose is static, set once on the rig's pivots (the same pivots HumanoidAnimator
## drives). Figures with `breathing` on keep a slow breath in the chest and head; those
## without it do not move at all. After posing, the body is lowered or raised so its
## lowest point rests on the ground at this node's origin.

enum Pose {
	SIT_WALL,    ## Sitting on the ground, back to a wall, knees up, head bowed.
	SIT_HEELS,   ## Kneeling back on the heels, folded forward, hands to the face.
	KNEEL_TEND,  ## Upright on both knees, leaning over, hands reaching down to someone.
	LIE_SIDE,    ## Lying on one side, curled up.
	LIE_FRONT,   ## Face down, one arm reaching ahead along the ground.
	LIE_BACK,    ## On the back, one knee raised, a hand on the chest.
	SIT_CROSS,   ## Sitting cross-legged by a fire, upright, hands on the knees.
	SIT_PRAY,    ## Sitting back on the heels in prayer, upright, hands on the thighs, eyes lowered.
}

## Pivot rotations per pose (radians, Godot's YXZ Euler order), for an adult rig.
## hip/shoulder +x swings the limb forward, knee/forearm -x/+x bends it, torso and head
## -x lean forward. "pelvis_y" is the pelvis height for an adult; it is scaled by leg
## length for children. "root" turns the whole body to lie on the ground.
const POSES: Dictionary = {
	Pose.SIT_WALL: {
		"pelvis_y": 0.18, "hip_l": Vector3(2.15, 0.0, -0.14), "hip_r": Vector3(2.05, 0.0, 0.16),
		"knee_l": -1.75, "knee_r": -1.6, "torso": Vector3(0.16, 0.0, 0.0), "head": Vector3(-0.5, 0.0, 0.12),
		"sh_l": Vector3(0.45, 0.0, -0.08), "fa_l": 0.95, "sh_r": Vector3(0.5, 0.0, 0.08), "fa_r": 0.9,
		"skirt_f": Vector3(1.55, 0.0, 0.0), "skirt_b": Vector3(-0.3, 0.0, 0.0), "skirt_f_len": 0.55, "skirt_b_len": 0.3,
		"feq": -1.3,
	},
	Pose.SIT_HEELS: {
		"pelvis_y": 0.26, "hip_l": Vector3(1.45, 0.0, -0.05), "hip_r": Vector3(1.45, 0.0, 0.05),
		"knee_l": -2.75, "knee_r": -2.75, "torso": Vector3(-0.55, 0.0, 0.0), "head": Vector3(-0.45, 0.0, 0.0),
		"sh_l": Vector3(1.05, 0.0, 0.1), "fa_l": 1.95, "sh_r": Vector3(1.05, 0.0, -0.1), "fa_r": 1.95,
		"skirt_f": Vector3(1.4, 0.0, 0.0), "skirt_b": Vector3(-0.35, 0.0, 0.0), "skirt_f_len": 0.5, "skirt_b_len": 0.4,
		"feq": -2.5,
	},
	Pose.KNEEL_TEND: {
		"pelvis_y": 0.47, "hip_l": Vector3(0.3, 0.0, -0.05), "hip_r": Vector3(0.3, 0.0, 0.05),
		"knee_l": -1.85, "knee_r": -1.85, "torso": Vector3(-0.5, 0.0, 0.0), "head": Vector3(-0.12, 0.0, 0.0),
		"sh_l": Vector3(1.05, 0.0, 0.05), "fa_l": 0.55, "sh_r": Vector3(1.1, 0.0, -0.05), "fa_r": 0.5,
		"skirt_f": Vector3(0.35, 0.0, 0.0), "skirt_b": Vector3(-0.45, 0.0, 0.0), "skirt_f_len": 0.62, "skirt_b_len": 0.62,
		"feq": -1.2,
	},
	Pose.LIE_SIDE: {
		"root": Vector3(0.0, 0.0, PI * 0.5), "hip_l": Vector3(1.0, 0.0, 0.0), "hip_r": Vector3(0.75, 0.0, 0.0),
		"knee_l": -1.4, "knee_r": -1.1, "torso": Vector3(-0.3, 0.0, 0.0), "head": Vector3(-0.25, 0.0, 0.0),
		"sh_l": Vector3(1.2, 0.0, 0.0), "fa_l": 0.9, "sh_r": Vector3(0.7, 0.0, 0.0), "fa_r": 1.3,
		"skirt_f": Vector3(0.8, 0.0, 0.0), "skirt_b": Vector3(-0.3, 0.0, 0.0), "feq": -1.0,
	},
	Pose.LIE_FRONT: {
		"root": Vector3(-PI * 0.5, 0.0, 0.0), "hip_l": Vector3(0.05, 0.0, -0.32), "hip_r": Vector3(0.0, 0.0, 0.08),
		"knee_l": -0.25, "knee_r": -0.05, "torso": Vector3.ZERO, "head": Vector3(0.0, 1.2, 0.0),
		"sh_l": Vector3(0.15, 0.0, -0.35), "fa_l": 0.2, "sh_r": Vector3(2.8, 0.0, 0.2), "fa_r": 0.25,
		"feq": 0.0,
	},
	Pose.SIT_CROSS: {
		"pelvis_y": 0.15, "hip_l": Vector3(1.5, 0.0, -0.72), "hip_r": Vector3(1.5, 0.0, 0.72),
		"knee_l": -2.45, "knee_r": -2.45, "torso": Vector3(0.04, 0.0, 0.0), "head": Vector3(-0.18, 0.0, 0.0),
		"sh_l": Vector3(0.42, 0.0, -0.2), "fa_l": 0.85, "sh_r": Vector3(0.42, 0.0, 0.2), "fa_r": 0.85,
		"skirt_f": Vector3(1.45, 0.0, 0.0), "skirt_b": Vector3(-0.25, 0.0, 0.0), "skirt_f_len": 0.6, "skirt_b_len": 0.3,
		"feq": -1.1,
	},
	Pose.SIT_PRAY: {
		"pelvis_y": 0.26, "hip_l": Vector3(1.45, 0.0, -0.05), "hip_r": Vector3(1.45, 0.0, 0.05),
		"knee_l": -2.75, "knee_r": -2.75, "torso": Vector3(-0.10, 0.0, 0.0), "head": Vector3(-0.34, 0.0, 0.0),
		"sh_l": Vector3(0.34, 0.0, -0.06), "fa_l": 0.86, "sh_r": Vector3(0.34, 0.0, 0.06), "fa_r": 0.86,
		"skirt_f": Vector3(1.4, 0.0, 0.0), "skirt_b": Vector3(-0.35, 0.0, 0.0), "skirt_f_len": 0.5, "skirt_b_len": 0.4,
		"feq": -1.0,
	},
	Pose.LIE_BACK: {
		"root": Vector3(PI * 0.5, 0.0, 0.0), "hip_l": Vector3(0.95, 0.0, -0.08), "hip_r": Vector3(0.05, 0.0, 0.06),
		"knee_l": -1.7, "knee_r": -0.1, "torso": Vector3.ZERO, "head": Vector3(-0.4, 0.3, 0.0),
		"sh_l": Vector3(0.1, 0.0, -0.25), "fa_l": 0.2, "sh_r": Vector3(0.55, 0.0, -0.25), "fa_r": 1.9,
		"skirt_f": Vector3(0.6, 0.0, 0.0), "feq": -0.6,
	},
}

@export var kind: VillagerLook.Kind = VillagerLook.Kind.OLD_MAN
@export var pose: Pose = Pose.SIT_WALL
## Direction the figure faces (degrees about Y; 0 faces -Z, uphill).
@export var facing_deg: float = 0.0
## Tilt (degrees about X) to match a slope the figure lies along.
@export var ground_tilt_deg: float = 0.0
## Extra head roll (radians), e.g. a child leaning its head on a grandparent.
@export var head_lean: float = 0.0
@export var breathing: bool = true
@export var with_stick: bool = false
@export var look_seed: int = 0
## A named character on a walking rig (VillagerLook.build_fixed): material colours to
## use instead of the random villager palette, and the body scale.
@export var fixed_colors: Dictionary = {}
@export var fixed_scale: float = 1.0
## Optional dedicated character scene (daye.glb, xaltika_sirin.glb, mam_rostem.glb, bapir_hesen.glb).
var fixed_scene: PackedScene = null

var _visual: Node3D = null
var _model: Node3D = null
var _skel: Skeleton3D = null
var _b_torso: int = -1
var _b_head: int = -1
var _b_chest: int = -1
var _torso: Node3D = null
var _head: Node3D = null
var _torso_rest: Vector3 = Vector3.ZERO
var _head_rest: Vector3 = Vector3.ZERO
var _time: float = 0.0
var _rate: float = 1.0


func _ready() -> void:
	# Seen by the conversation camera (CameraRig.frame_conversation).
	add_to_group("people")
	var rng := RandomNumberGenerator.new()
	rng.seed = look_seed
	rotation.x = deg_to_rad(ground_tilt_deg)
	_visual = Node3D.new()
	_visual.name = "Visual"
	_visual.rotation.y = deg_to_rad(facing_deg)
	add_child(_visual)
	if fixed_scene != null:
		_model = fixed_scene.instantiate() as Node3D
		_model.scale = Vector3.ONE * fixed_scale
		# The palette rigs get the atlas shader when they are recoloured; a character's own
		# model has to be given it here, or it shows up as bare white cloth.
		WorldStyle.stylize_character(_model)
	elif fixed_colors.is_empty():
		_model = VillagerLook.build(kind, rng)
	else:
		_model = VillagerLook.build_fixed(kind, fixed_colors, fixed_scale)
	_visual.add_child(_model)
	_apply_pose()
	if with_stick:
		_lay_stick()
	_snap_to_ground()

	_time = rng.randf() * TAU
	# Children breathe faster; the old slower and shallower.
	_rate = 1.9 if VillagerLook.is_child(kind) else (1.1 if VillagerLook.is_elder(kind) else 1.4)
	set_process(breathing)


func _pivot(prefix: String) -> Node3D:
	return VillagerLook.find_by_prefix(_model, prefix)


func _apply_pose() -> void:
	var p: Dictionary = POSES[pose]
	_skel = VillagerLook.find_skeleton(_model)
	if _skel != null:
		_apply_skeleton_pose(p)
		return
	var pelvis := _pivot("Pelvis")
	if pelvis != null and p.has("pelvis_y"):
		var base_ratio: float = pelvis.position.y / VillagerLook.ADULT_PELVIS_Y
		pelvis.position.y = float(p["pelvis_y"]) * base_ratio
	for pair in [["hip_l", "HipL"], ["hip_r", "HipR"], ["torso", "Torso"], ["head", "HeadPivot"],
			["sh_l", "ShoulderL"], ["sh_r", "ShoulderR"], ["skirt_f", "SkirtFront"], ["skirt_b", "SkirtBack"]]:
		var node := _pivot(pair[1])
		if node != null and p.has(pair[0]):
			node.rotation = p[pair[0]]
	for pair in [["knee_l", "KneeL"], ["knee_r", "KneeR"], ["fa_l", "ForearmL"], ["fa_r", "ForearmR"]]:
		var node := _pivot(pair[1])
		if node != null and p.has(pair[0]):
			node.rotation = Vector3(float(p[pair[0]]), 0.0, 0.0)
	# Short-length skirts fold under the body instead of poking through the ground.
	for pair in [["skirt_f_len", "SkirtFront"], ["skirt_b_len", "SkirtBack"]]:
		var node := _pivot(pair[1])
		if node != null and p.has(pair[0]):
			node.scale = Vector3(1.0, float(p[pair[0]]), 1.0)
	# Long sleeve tails (feqiyane) hang with gravity rather than following the forearm.
	for side in ["FeqiyaneL", "FeqiyaneR"]:
		var node := _pivot(side)
		if node != null:
			node.rotation = Vector3(float(p.get("feq", 0.0)), 0.0, 0.0)

	_torso = _pivot("Torso")
	_head = _pivot("HeadPivot")
	if _head != null:
		_head.rotation.z += head_lean
	if _torso != null:
		_torso_rest = _torso.rotation
	if _head != null:
		_head_rest = _head.rotation
	_model.rotation = p.get("root", Vector3.ZERO)


## Poses a skinned character model directly into one of the static poses (e.g. seating
## Dayê or Bapîr Hesen cross-legged while HumanoidAnimator still drives their breathing).
static func pose_model_static(model: Node3D, target_pose: Pose) -> void:
	var skel := VillagerLook.find_skeleton(model)
	if skel == null:
		return
	var p: Dictionary = POSES[target_pose]
	var bi_pelvis: int = skel.find_bone("Pelvis")
	if bi_pelvis >= 0 and p.has("pelvis_y"):
		var rest: Vector3 = skel.get_bone_rest(bi_pelvis).origin
		var ratio: float = rest.y / VillagerLook.ADULT_PELVIS_Y
		skel.set_bone_pose_position(bi_pelvis, Vector3(rest.x, float(p["pelvis_y"]) * ratio, rest.z))
	for pair in [["hip_l", "HipL"], ["hip_r", "HipR"], ["sh_l", "ShoulderL"], ["sh_r", "ShoulderR"],
			["skirt_f", "SkirtFront"], ["skirt_b", "SkirtBack"]]:
		var bi: int = skel.find_bone(pair[1])
		if bi >= 0 and p.has(pair[0]):
			skel.set_bone_pose_rotation(bi, Basis.from_euler(p[pair[0]], EULER_ORDER_YXZ).get_rotation_quaternion())
	for pair in [["knee_l", "KneeL"], ["knee_r", "KneeR"], ["fa_l", "ForearmL"], ["fa_r", "ForearmR"]]:
		var bi: int = skel.find_bone(pair[1])
		if bi >= 0 and p.has(pair[0]):
			skel.set_bone_pose_rotation(bi, Basis.from_euler(Vector3(float(p[pair[0]]), 0.0, 0.0), EULER_ORDER_YXZ).get_rotation_quaternion())
	for pair in [["skirt_f_len", "SkirtFront"], ["skirt_b_len", "SkirtBack"]]:
		var bi: int = skel.find_bone(pair[1])
		if bi >= 0 and p.has(pair[0]):
			skel.set_bone_pose_scale(bi, Vector3(1.0, float(p[pair[0]]), 1.0))
	for side in ["FeqiyaneL", "FeqiyaneR"]:
		var bi: int = skel.find_bone(side)
		if bi >= 0:
			skel.set_bone_pose_rotation(bi, Basis.from_euler(Vector3(float(p.get("feq", 0.0)), 0.0, 0.0), EULER_ORDER_YXZ).get_rotation_quaternion())


func _apply_skeleton_pose(p: Dictionary) -> void:
	var bi_pelvis: int = _skel.find_bone("Pelvis")
	if bi_pelvis >= 0 and p.has("pelvis_y"):
		var rest: Vector3 = _skel.get_bone_rest(bi_pelvis).origin
		var ratio: float = rest.y / VillagerLook.ADULT_PELVIS_Y
		_skel.set_bone_pose_position(bi_pelvis, Vector3(rest.x, float(p["pelvis_y"]) * ratio, rest.z))

	var set_bone := func(bname: String, euler: Vector3) -> void:
		var bi: int = _skel.find_bone(bname)
		if bi >= 0:
			_skel.set_bone_pose_rotation(bi, Basis.from_euler(euler, EULER_ORDER_YXZ).get_rotation_quaternion())

	for pair in [["hip_l", "HipL"], ["hip_r", "HipR"], ["sh_l", "ShoulderL"], ["sh_r", "ShoulderR"],
			["skirt_f", "SkirtFront"], ["skirt_b", "SkirtBack"]]:
		if p.has(pair[0]):
			set_bone.call(pair[1], p[pair[0]])
	for pair in [["knee_l", "KneeL"], ["knee_r", "KneeR"], ["fa_l", "ForearmL"], ["fa_r", "ForearmR"]]:
		if p.has(pair[0]):
			set_bone.call(pair[1], Vector3(float(p[pair[0]]), 0.0, 0.0))
	for pair in [["skirt_f_len", "SkirtFront"], ["skirt_b_len", "SkirtBack"]]:
		var bi: int = _skel.find_bone(pair[1])
		if bi >= 0 and p.has(pair[0]):
			_skel.set_bone_pose_scale(bi, Vector3(1.0, float(p[pair[0]]), 1.0))
	for side in ["FeqiyaneL", "FeqiyaneR"]:
		set_bone.call(side, Vector3(float(p.get("feq", 0.0)), 0.0, 0.0))

	var torso_e: Vector3 = p.get("torso", Vector3.ZERO)
	var head_e: Vector3 = p.get("head", Vector3.ZERO)
	head_e.z += head_lean
	set_bone.call("Torso", torso_e * 0.45)
	set_bone.call("Chest", torso_e * 0.55)
	set_bone.call("Neck", head_e * 0.35)
	set_bone.call("HeadPivot", head_e * 0.65)
	_b_torso = _skel.find_bone("Torso")
	_b_chest = _skel.find_bone("Chest")
	_b_head = _skel.find_bone("HeadPivot")
	_torso_rest = torso_e
	_head_rest = head_e
	_model.rotation = p.get("root", Vector3.ZERO)


func _lay_stick() -> void:
	# Laid on the ground beside the figure, along its right side.
	var s: float = _model.scale.y
	var stick := VillagerLook.make_stick(1.05 * s)
	stick.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	stick.position = Vector3(0.42 * s, 0.03, -0.25 * s)
	_visual.add_child(stick)


func _snap_to_ground() -> void:
	# Skinned meshes report rest-pose AABBs, so use known seated/lying ground offsets for them.
	if _skel != null:
		var s: float = _model.scale.y
		var bounds := AABB(Vector3(-0.28 * s, 0.0, -0.28 * s), Vector3(0.56 * s, 0.95 * s, 0.56 * s))
		if pose in [Pose.LIE_SIDE, Pose.LIE_FRONT, Pose.LIE_BACK]:
			_model.position.y = 0.14 * s
			bounds = AABB(Vector3(-0.35 * s, 0.0, -0.82 * s), Vector3(0.70 * s, 0.36 * s, 1.64 * s))
		elif pose in [Pose.SIT_WALL, Pose.SIT_CROSS, Pose.SIT_HEELS, Pose.SIT_PRAY]:
			_model.position.y = -0.04 * s
		elif pose == Pose.KNEEL_TEND:
			_model.position.y = -0.02 * s
		_add_blocker(bounds)
		return
	var inv: Transform3D = global_transform.affine_inverse()
	var bounds := AABB()
	var first: bool = true
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var box: AABB = (inv * m.global_transform) * m.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	if first:
		return
	# Sink a couple of centimetres so cloth meets the uneven cobbles.
	var drop: float = bounds.position.y + 0.025
	_model.position.y -= drop
	bounds.position.y -= drop
	_add_blocker(bounds)


## Keeps Avîn from walking through the figure (same obstacle layer as prop blockers).
func _add_blocker(bounds: AABB) -> void:
	var sb := StaticBody3D.new()
	sb.name = "Blocker"
	sb.add_to_group(NavGrid.DYNAMIC_GROUP)
	sb.collision_layer = CollisionLayers.OBSTACLE
	sb.collision_mask = CollisionLayers.NONE
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(bounds.size.x * 0.85, minf(bounds.size.y, 1.0), bounds.size.z * 0.85)
	cs.shape = box
	cs.position = bounds.get_center()
	cs.position.y = box.size.y * 0.5
	sb.add_child(cs)
	add_child(sb)


## Lifts a bowed head for `hold` seconds, as when everyone hears the same sound, and lets
## it sink again.
func raise_head(hold: float) -> void:
	var rest_x: float = _head_rest.x
	var tw := create_tween()
	tw.tween_property(self, "_head_rest:x", 0.16, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(self, "_head_rest:x", rest_x, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _process(delta: float) -> void:
	_time += delta * _rate
	var breath: float = sin(_time)
	if _skel != null:
		if _b_chest >= 0:
			_skel.set_bone_pose_rotation(_b_chest, Basis.from_euler(Vector3(_torso_rest.x * 0.55 + breath * 0.024, _torso_rest.y * 0.55, _torso_rest.z * 0.55), EULER_ORDER_YXZ).get_rotation_quaternion())
		if _b_head >= 0:
			_skel.set_bone_pose_rotation(_b_head, Basis.from_euler(Vector3(_head_rest.x * 0.65 + sin(_time - 0.6) * 0.014, _head_rest.y * 0.65, _head_rest.z * 0.65), EULER_ORDER_YXZ).get_rotation_quaternion())
		return
	if _torso != null:
		_torso.rotation.x = _torso_rest.x + breath * 0.022
	if _head != null:
		_head.rotation.x = _head_rest.x + sin(_time - 0.6) * 0.012
