extends Node
class_name HumanoidAnimator

## Procedural articulated humanoid animator for Kurdish characters.
## Supports both smooth vertex-skinned Skeleton3D rigs (new gen_characters.py GLBs)
## and legacy rigid-pivot Node3D rigs seamlessly.
##
## Drives Pelvis, Torso, Chest, Neck, HeadPivot, VeilTail, ClavicleL/R, ShoulderL/R,
## ForearmL/R, HandL/R, FeqiyaneL/R, SkirtFront/Back, HipL/R, KneeL/R, FootL/R through
## biomechanically grounded Idle -> Walk -> Run cycles (double-peak bounce, lateral
## weight shift, contralateral pelvic drop, spine counter-twist, ankle heel-to-toe roll,
## slope leveling, start/stop inertia, secondary cloth lag), carrying poses, NPC
## breathing + gaze tracking, full-body interaction actions, and arm-in-arm escort.

## A foot lands (heel strike). `run_amount` 0 = walking, 1 = running.
signal footstep_triggered(run_amount: float)
signal action_midpoint(action_name: String)
signal action_finished(action_name: String)

## Gait phase (radians) between the legs' widest spread and the heel striking.
const HEEL_STRIKE_LAG: float = 0.15

@export var walk_ref_speed: float = 2.85
@export var run_ref_speed: float = 5.35
@export var carrying_right_shoulder: bool = false
@export var holding_cira_lamp: bool = false
@export var cira_covered: bool = false
@export var npc_idle_style: String = "" # "", "daye", "sirin", "rostem", "hesen"
@export var npc_seated: bool = false
## Left arm around the back of someone walking at this character's left (Avîn
## supporting Dapîr Gulê up the alley).
@export var supporting_left: bool = false
## Right arm laid across the shoulders of someone walking at this character's right
## (Dapîr Gulê leaning on Avîn).
@export var leaning_on_right: bool = false
## Ground grade along facing direction: > 0 walking uphill, < 0 walking downhill.
var slope_grade: float = 0.0
## Lateral lean during turns (-1..+1).
var turn_bank: float = 0.0
## True while an escorted companion labours through a slow, stooped stretch to get her breath (she keeps walking).
var catching_breath: bool = false
## True on the exposed Derbend pass: hunched crouch-walk while moving, deep hiding crouch while stopped.
@export var crouched: bool = false
## Child walking beside an adult and steadying them with their inner arm (-1 = left arm, +1 = right arm, 0 = none).
@export var supporting_adult_side: int = 0
## Elder walking between two shorter grandchildren, left hand resting on the nearer child's shoulder
## while the right hand steadies her walking stick out ahead.
@export var supported_by_children: bool = false

# Dual backend: Skeleton3D bones (preferred) or legacy Node3D pivots
var _skel: Skeleton3D = null
var _b_pelvis: int = -1
var _b_torso: int = -1
var _b_chest: int = -1
var _b_neck: int = -1
var _b_head: int = -1
var _b_veil: int = -1
var _b_clav_l: int = -1
var _b_clav_r: int = -1
var _b_sh_l: int = -1
var _b_sh_r: int = -1
var _b_fa_l: int = -1
var _b_fa_r: int = -1
var _b_hand_l: int = -1
var _b_hand_r: int = -1
var _b_feq_l: int = -1
var _b_feq_r: int = -1
var _b_skirt_f: int = -1
var _b_skirt_b: int = -1
var _b_hip_l: int = -1
var _b_hip_r: int = -1
var _b_knee_l: int = -1
var _b_knee_r: int = -1
var _b_foot_l: int = -1
var _b_foot_r: int = -1

var _pelvis: Node3D = null
var _torso: Node3D = null
var _head: Node3D = null
var _shoulder_l: Node3D = null
var _shoulder_r: Node3D = null
var _forearm_l: Node3D = null
var _forearm_r: Node3D = null
var _hip_l: Node3D = null
var _hip_r: Node3D = null
var _knee_l: Node3D = null
var _knee_r: Node3D = null
var _skirt_front: Node3D = null
var _skirt_back: Node3D = null
var _feqiyane_l: Node3D = null
var _feqiyane_r: Node3D = null

var _pelvis_base_pos: Vector3 = Vector3(0.0, 0.88, 0.0)
var _pelvis_base_y: float = 0.88
var _gait_phase: float = 0.0
var _prev_contact: float = 0.0
var _idle_time: float = 0.0
var _smooth_move: float = 0.0
var _smooth_run: float = 0.0
var _smooth_slope: float = 0.0
var _smooth_bank: float = 0.0
var _prev_speed: float = 0.0
var _smooth_accel: float = 0.0
var _smooth_breath_pause: float = 0.0
var _smooth_crouch: float = 0.0
var _smooth_support: float = 0.0
var _smooth_lean: float = 0.0
var _smooth_support_l: float = 0.0
var _smooth_support_r: float = 0.0
var _smooth_kid_supported: float = 0.0
var _smooth_look_yaw: float = 0.0
var _smooth_look_pitch: float = 0.0
var _look_target: Node3D = null
var _rig_owner: Node3D = null

# Spring-damped secondary cloth state (veil tail pitch/roll)
var _veil_pitch: float = 0.0
var _veil_pitch_vel: float = 0.0
var _veil_roll: float = 0.0
var _veil_roll_vel: float = 0.0
var _npc_look_yaw: float = 0.0

# Active interaction animation state
var _action_name: String = ""
var _action_time: float = 0.0
var _action_duration: float = 1.2
var _action_midpoint_t: float = 0.46
var _action_midpoint_emitted: bool = false
var _action_hold_peak: bool = false
var _action_holding: bool = false
var _action_hold_time: float = 0.0
var _action_blend: float = 0.0

# Brief NPC acknowledgment nod/gesture
var _npc_react_time: float = 0.0
var _npc_react_duration: float = 0.0


func bind_to_model(model_root: Node3D) -> void:
	_rig_owner = model_root
	model_root.add_to_group("characters")
	WorldStyle.stylize_character(model_root)
	if model_root.get_node_or_null("ContactShadow") == null:
		model_root.add_child(OrganicFX.make_contact_shadow())

	_skel = _find_skeleton(model_root)
	if _skel != null:
		_b_pelvis = _skel.find_bone("Pelvis")
		_b_torso = _skel.find_bone("Torso")
		_b_chest = _skel.find_bone("Chest")
		_b_neck = _skel.find_bone("Neck")
		_b_head = _skel.find_bone("HeadPivot")
		_b_veil = _skel.find_bone("VeilTail")
		_b_clav_l = _skel.find_bone("ClavicleL")
		_b_clav_r = _skel.find_bone("ClavicleR")
		_b_sh_l = _skel.find_bone("ShoulderL")
		_b_sh_r = _skel.find_bone("ShoulderR")
		_b_fa_l = _skel.find_bone("ForearmL")
		_b_fa_r = _skel.find_bone("ForearmR")
		_b_hand_l = _skel.find_bone("HandL")
		_b_hand_r = _skel.find_bone("HandR")
		_b_feq_l = _skel.find_bone("FeqiyaneL")
		_b_feq_r = _skel.find_bone("FeqiyaneR")
		_b_skirt_f = _skel.find_bone("SkirtFront")
		_b_skirt_b = _skel.find_bone("SkirtBack")
		_b_hip_l = _skel.find_bone("HipL")
		_b_hip_r = _skel.find_bone("HipR")
		_b_knee_l = _skel.find_bone("KneeL")
		_b_knee_r = _skel.find_bone("KneeR")
		_b_foot_l = _skel.find_bone("FootL")
		_b_foot_r = _skel.find_bone("FootR")
		if _b_pelvis >= 0:
			_pelvis_base_pos = _skel.get_bone_rest(_b_pelvis).origin
			_pelvis_base_y = _pelvis_base_pos.y
	else:
		_pelvis = _find_by_prefix(model_root, "Pelvis")
		_torso = _find_by_prefix(model_root, "Torso")
		_head = _find_by_prefix(model_root, "HeadPivot")
		_shoulder_l = _find_by_prefix(model_root, "ShoulderL")
		_shoulder_r = _find_by_prefix(model_root, "ShoulderR")
		_forearm_l = _find_by_prefix(model_root, "ForearmL")
		_forearm_r = _find_by_prefix(model_root, "ForearmR")
		_hip_l = _find_by_prefix(model_root, "HipL")
		_hip_r = _find_by_prefix(model_root, "HipR")
		_knee_l = _find_by_prefix(model_root, "KneeL")
		_knee_r = _find_by_prefix(model_root, "KneeR")
		_skirt_front = _find_by_prefix(model_root, "SkirtFront")
		_skirt_back = _find_by_prefix(model_root, "SkirtBack")
		_feqiyane_l = _find_by_prefix(model_root, "FeqiyaneL")
		_feqiyane_r = _find_by_prefix(model_root, "FeqiyaneR")
		if _pelvis != null:
			_pelvis_base_pos = _pelvis.position
			_pelvis_base_y = _pelvis.position.y

	_idle_time = randf() * TAU


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null


func _set_bone_euler(bone_idx: int, euler: Vector3) -> void:
	if _skel != null and bone_idx >= 0:
		_skel.set_bone_pose_rotation(bone_idx, Basis.from_euler(euler, EULER_ORDER_YXZ).get_rotation_quaternion())


func _set_part_euler(legacy: Node3D, bone_idx: int, euler: Vector3) -> void:
	if _skel != null:
		_set_bone_euler(bone_idx, euler)
	elif legacy != null:
		legacy.rotation = euler


func _set_pelvis_pos(pos: Vector3) -> void:
	if _skel != null and _b_pelvis >= 0:
		_skel.set_bone_pose_position(_b_pelvis, pos)
	elif _pelvis != null:
		_pelvis.position = pos


func set_look_target(target: Node3D) -> void:
	_look_target = target


func snap_crouch(is_crouched: bool) -> void:
	crouched = is_crouched
	_smooth_crouch = 1.0 if is_crouched else 0.0
	update_locomotion(0.0, 0.0, false)


func is_action_playing() -> bool:
	return _action_name != ""


func is_action_holding() -> bool:
	return _action_holding


func play_action(action_name: String, hold_peak: bool = false) -> void:
	_action_name = action_name
	_action_time = 0.0
	_action_midpoint_emitted = false
	_action_hold_peak = hold_peak
	_action_holding = false
	_action_hold_time = 0.0

	match action_name:
		"kneel_water":
			_action_duration = 1.85
			_action_midpoint_t = 0.48
		"pickup_heavy":
			_action_duration = 1.20
			_action_midpoint_t = 0.44
		"pickup_gentle":
			_action_duration = 1.15
			_action_midpoint_t = 0.44
		"tend_fire":
			_action_duration = 1.30
			_action_midpoint_t = 0.46
		"offer_warmth":
			_action_duration = 1.25
			_action_midpoint_t = 0.45
		"inspect_low":
			_action_duration = 1.05
			_action_midpoint_t = 0.48
		"kneel_listen":
			_action_duration = 1.05
			_action_midpoint_t = 0.48
		"sit_beside":
			_action_duration = 1.95
			_action_midpoint_t = 0.50
		"greet_talk":
			_action_duration = 0.85
			_action_midpoint_t = 0.42
		"wave_over":
			_action_duration = 1.9
			_action_midpoint_t = 0.45
		"help_up":
			_action_duration = 1.9
			_action_midpoint_t = 0.45
		"rest_low":
			_action_duration = 2.2
			_action_midpoint_t = 0.5
		"duck_low":
			_action_duration = 0.9
			_action_midpoint_t = 0.45
		"rise_supported":
			_action_duration = 1.05
			_action_midpoint_t = 0.5
			_action_blend = 1.0
		"step_up":
			_action_duration = 2.40
			_action_midpoint_t = 0.45
		"pull_up_step":
			_action_duration = 5.40
			_action_midpoint_t = 0.48
		"climb_step_supported":
			_action_duration = 5.10
			_action_midpoint_t = 0.50
		_:
			_action_duration = 1.0
			_action_midpoint_t = 0.45


## Walking phase in radians; two people walking arm in arm share it.
func get_gait_phase() -> float:
	return _gait_phase


func set_gait_phase(phase: float) -> void:
	_gait_phase = phase


func release_held_action() -> void:
	if _action_holding:
		_action_holding = false
		if _action_name != "help_up":
			_action_time = maxf(_action_time, _action_duration * 0.56)


func trigger_npc_acknowledge(duration: float = 1.1) -> void:
	_npc_react_time = 0.0
	_npc_react_duration = duration


func _find_by_prefix(node: Node, prefix: String) -> Node3D:
	if node is Node3D and node.name.begins_with(prefix):
		return node as Node3D
	for child in node.get_children():
		var found: Node3D = _find_by_prefix(child, prefix)
		if found != null:
			return found
	return null


## Biomechanical foot roll (heel-strike dorsiflexion -> flat stance -> toe-off push).
static func _foot_pitch(phase: float, m: float, r: float, slope: float) -> float:
	# sin(phase) = +1 at forward peak (heel strike), -1 at back peak (toe-off)
	var heel_lift: float = clampf(sin(phase + 0.25), 0.0, 1.0) * lerpf(0.24, 0.34, r)
	var toe_push: float = clampf(-sin(phase - 0.15), 0.0, 1.0) * lerpf(0.32, 0.48, r)
	var slope_lvl: float = -slope * 0.62
	return (heel_lift - toe_push) * m + slope_lvl * (1.0 - m * 0.3)


func update_locomotion(delta: float, horizontal_speed: float, is_running: bool) -> void:
	_idle_time += delta
	var safe_dt: float = maxf(delta, 0.001)

	if _action_holding and horizontal_speed > 0.25:
		release_held_action()

	var target_move: float = clampf(horizontal_speed / maxf(walk_ref_speed, 0.1), 0.0, 1.0)
	var target_run: float = 0.0
	if horizontal_speed > walk_ref_speed * 0.85 and is_running:
		target_run = clampf((horizontal_speed - walk_ref_speed * 0.7) / maxf(run_ref_speed - walk_ref_speed * 0.7, 0.5), 0.0, 1.0)
	elif horizontal_speed > walk_ref_speed * 1.15:
		target_run = clampf((horizontal_speed - walk_ref_speed) / maxf(run_ref_speed - walk_ref_speed, 0.5), 0.0, 1.0)

	var blend_rate: float = clampf(delta * 9.5, 0.0, 1.0)
	_smooth_move = lerpf(_smooth_move, target_move, blend_rate)
	_smooth_run = lerpf(_smooth_run, target_run, blend_rate)

	# Forward acceleration / braking inertia for natural lean into starts & stops
	var raw_accel: float = clampf((horizontal_speed - _prev_speed) / safe_dt, -10.0, 10.0)
	_prev_speed = horizontal_speed
	_smooth_accel = lerpf(_smooth_accel, raw_accel, clampf(delta * 6.5, 0.0, 1.0))

	if _smooth_move > 0.04 and _action_name == "":
		var cadence: float = lerpf(6.5, 11.2, _smooth_run) * clampf(horizontal_speed / lerpf(walk_ref_speed, run_ref_speed, _smooth_run), 0.55, 1.25)
		_gait_phase += delta * cadence
		var contact: float = cos(_gait_phase - HEEL_STRIKE_LAG)
		if _prev_contact != 0.0 and signf(contact) != signf(_prev_contact):
			footstep_triggered.emit(_smooth_run)
		_prev_contact = contact
	else:
		_prev_contact = 0.0

	var m: float = _smooth_move
	var r: float = _smooth_run
	_smooth_slope = lerpf(_smooth_slope, clampf(slope_grade, -0.45, 0.45), clampf(delta * 5.0, 0.0, 1.0))
	_smooth_bank = lerpf(_smooth_bank, clampf(turn_bank, -1.0, 1.0), clampf(delta * 7.0, 0.0, 1.0))
	_smooth_breath_pause = lerpf(_smooth_breath_pause, 1.0 if catching_breath else 0.0, clampf(delta * 4.0, 0.0, 1.0))
	_smooth_crouch = lerpf(_smooth_crouch, 1.0 if crouched else 0.0, clampf(delta * 6.0, 0.0, 1.0))
	var pose_rate: float = clampf(delta * 5.5, 0.0, 1.0)
	_smooth_support = lerpf(_smooth_support, 1.0 if supporting_left else 0.0, pose_rate)
	_smooth_lean = lerpf(_smooth_lean, 1.0 if leaning_on_right else 0.0, pose_rate)
	_smooth_support_r = lerpf(_smooth_support_r, 1.0 if supporting_adult_side > 0 else 0.0, pose_rate)
	_smooth_support_l = lerpf(_smooth_support_l, 1.0 if supporting_adult_side < 0 else 0.0, pose_rate)
	_smooth_kid_supported = lerpf(_smooth_kid_supported, 1.0 if supported_by_children else 0.0, pose_rate)

	var uphill: float = maxf(_smooth_slope, 0.0)
	var downhill: float = minf(_smooth_slope, 0.0)
	var breath: float = sin(_idle_time * 1.95)
	var sigh: float = pow(maxf(0.0, sin(_idle_time * 0.37)), 5.0)
	var idle_w: float = 1.0 - m

	# Gentle alternating standing weight shift onto one hip during idle
	var weight_shift: float = sin(_idle_time * 0.46) * 0.018 * idle_w
	var shift_tilt: float = sin(_idle_time * 0.46) * 0.032 * idle_w

	# --- Base locomotion & idle biomechanics ---
	# Double-frequency vertical bounce: lowest at double-support contact, highest at mid-stance passing.
	var bounce: float = -cos(_gait_phase * 2.0) * lerpf(0.024, 0.056, r) * m
	var pelvis_x: float = _pelvis_base_pos.x + cos(_gait_phase) * lerpf(0.024, 0.036, r) * m + weight_shift
	var pelvis_y: float = _pelvis_base_y - lerpf(0.012, 0.052, r) * m - uphill * 0.048 * m + bounce - sigh * 0.008 * idle_w
	var pelvis_z: float = _pelvis_base_pos.z + sin(_gait_phase * 2.0) * lerpf(0.006, 0.015, r) * m
	var pelvis_rot := Vector3(
		-lerpf(0.02, 0.06, r) * m - clampf(_smooth_accel * 0.008, -0.04, 0.04),
		sin(_gait_phase) * lerpf(0.095, 0.175, r) * m,
		cos(_gait_phase) * lerpf(0.042, 0.064, r) * m + _smooth_bank * 0.055 * m + shift_tilt
	)

	# Asymmetric leg stride with mid-stance shock-absorption knee cushion
	var hip_amp: float = (lerpf(0.45, 0.94, r) + uphill * 0.18) * m
	var knee_swing_amp: float = (lerpf(0.58, 1.36, r) + uphill * 0.44) * m
	var knee_cushion: float = lerpf(0.11, 0.24, r) * m
	var ph_l: float = _gait_phase
	var ph_r: float = _gait_phase + PI
	var idle_knee_l: float = maxf(0.0, -sin(_idle_time * 0.46)) * 0.12 * idle_w
	var idle_knee_r: float = maxf(0.0, sin(_idle_time * 0.46)) * 0.12 * idle_w

	var hip_l_x: float = (sin(ph_l) + 0.10 * sin(ph_l * 2.0 - 0.5)) * hip_amp + idle_knee_l * 0.45
	var knee_l_x: float = -(clampf(cos(ph_l - 0.32), 0.0, 1.0) * knee_swing_amp + clampf(-sin(ph_l + 0.25), 0.0, 1.0) * knee_cushion) - idle_knee_l
	var foot_l_x: float = _foot_pitch(ph_l, m, r, _smooth_slope) + idle_knee_l * 0.55

	var hip_r_x: float = (sin(ph_r) + 0.10 * sin(ph_r * 2.0 - 0.5)) * hip_amp + idle_knee_r * 0.45
	var knee_r_x: float = -(clampf(cos(ph_r - 0.32), 0.0, 1.0) * knee_swing_amp + clampf(-sin(ph_r + 0.25), 0.0, 1.0) * knee_cushion) - idle_knee_r
	var foot_r_x: float = _foot_pitch(ph_r, m, r, _smooth_slope) + idle_knee_r * 0.55

	var stride_abs: float = absf(sin(_gait_phase)) * m
	var skirt_f_rot := Vector3(lerpf(0.03, 0.36, r) * stride_abs + 0.05 * m, 0.0, sin(_gait_phase) * 0.075 * m)
	var skirt_b_rot := Vector3(-lerpf(0.06, 0.44, r) * stride_abs - 0.15 * r * m, 0.0, -sin(_gait_phase) * 0.075 * m)

	# Full spine inclination & counter-twist (split organically across Torso + Chest when Skeleton3D exists)
	var accel_lean: float = clampf(-_smooth_accel * 0.022, -0.10, 0.11)
	var torso_rot := Vector3(
		-lerpf(0.055, 0.24, r) * m - uphill * 0.48 * m - downhill * 0.26 * m + accel_lean + breath * 0.018 * (1.0 - m * 0.35) - sigh * 0.028 * idle_w,
		-sin(_gait_phase) * lerpf(0.11, 0.23, r) * m,
		-cos(_gait_phase) * lerpf(0.028, 0.048, r) * m + _smooth_bank * 0.115 * m - shift_tilt * 0.85
	)
	var head_rot := Vector3(
		lerpf(0.04, 0.16, r) * m + uphill * 0.15 * m - accel_lean * 0.45 + breath * 0.014,
		sin(_idle_time * 0.52) * 0.075 * idle_w + sin(_idle_time * 0.19) * 0.06 * idle_w,
		-shift_tilt * 0.25
	)

	# Subtle head look-at toward nearby interactables/people during locomotion.
	var want_look_y: float = 0.0
	var want_look_x: float = 0.0
	if _look_target != null and is_instance_valid(_look_target) and _rig_owner != null and _action_name == "":
		var to_t: Vector3 = _look_target.global_position - (_rig_owner.global_position + Vector3(0.0, 1.38, 0.0))
		if to_t.length_squared() > 0.04 and to_t.length_squared() < 28.0:
			var local_dir: Vector3 = _rig_owner.global_transform.basis.inverse() * to_t.normalized()
			if local_dir.z < -0.15:
				want_look_y = clampf(atan2(-local_dir.x, -local_dir.z), -0.48, 0.48)
				want_look_x = clampf(asin(clampf(local_dir.y, -0.6, 0.6)), -0.24, 0.20)
	_smooth_look_yaw = lerpf(_smooth_look_yaw, want_look_y, clampf(delta * 5.2, 0.0, 1.0))
	_smooth_look_pitch = lerpf(_smooth_look_pitch, want_look_x, clampf(delta * 5.2, 0.0, 1.0))
	head_rot.y += _smooth_look_yaw
	head_rot.x += _smooth_look_pitch

	# Natural arm swing with slight inward elbow carry & relaxed wrists
	var arm_amp: float = lerpf(0.38, 0.88, r) * m
	var elbow_base: float = lerpf(0.18, 0.98, r) * m + 0.14 * idle_w
	var sh_l_rot := Vector3(sin(ph_r) * arm_amp, sin(ph_r) * 0.06 * m, 0.045 + 0.075 * r * m)
	var fa_l_x: float = elbow_base + maxf(0.0, sin(ph_r)) * lerpf(0.20, 0.38, r) * m
	var fa_l_y: float = -0.14 * m - 0.08 * idle_w
	var clav_l_rot := Vector3(0.0, sin(ph_r) * 0.075 * m, -breath * 0.018 * (1.0 - m * 0.5) + sigh * 0.024 * idle_w)
	var hand_l_rot := Vector3(0.06 + sin(ph_r - 0.5) * 0.09 * m, 0.0, 0.05)

	var sh_r_rot := Vector3.ZERO
	var fa_r_x: float = 0.0
	var fa_r_y: float = 0.14 * m + 0.08 * idle_w
	var clav_r_rot := Vector3(0.0, sin(ph_l) * 0.075 * m, breath * 0.018 * (1.0 - m * 0.5) - sigh * 0.024 * idle_w)
	var hand_r_rot := Vector3(0.06 + sin(ph_l - 0.5) * 0.09 * m, 0.0, -0.05)

	if carrying_right_shoulder:
		sh_r_rot = Vector3(0.46 + sin(_gait_phase) * 0.05 * m, 0.0, -0.10)
		fa_r_x = 1.28 + cos(_gait_phase) * 0.04 * m
		fa_r_y = 0.18
		clav_r_rot = Vector3(0.0, 0.04, -0.065) # subtle raised shoulder bearing heavy kelîm
		hand_r_rot = Vector3(0.24, 0.0, -0.10)
	elif holding_cira_lamp:
		if cira_covered:
			pelvis_y -= 0.06
			torso_rot.x -= 0.14
			sh_r_rot = Vector3(0.28, 0.0, 0.22)
			fa_r_x = 1.38
			fa_r_y = 0.24
			clav_r_rot = Vector3(0.0, -0.06, -0.04)
			hand_r_rot = Vector3(0.18, 0.0, -0.08)
		else:
			sh_r_rot = Vector3(0.56 + sin(_gait_phase) * 0.06 * m, 0.0, -0.06)
			fa_r_x = 0.72 + cos(_gait_phase) * 0.05 * m
			fa_r_y = 0.08
			hand_r_rot = Vector3(-0.18, 0.0, 0.0) # wrist holds lamp handle level!
	else:
		sh_r_rot = Vector3(sin(ph_l) * arm_amp, sin(ph_l) * 0.06 * m, -(0.045 + 0.075 * r * m))
		fa_r_x = elbow_base + maxf(0.0, sin(ph_l)) * lerpf(0.20, 0.38, r) * m

	# Walking arm in arm
	var step_bob: float = sin(_gait_phase * 2.0) * 0.04 * m
	if _smooth_support > 0.005:
		var sp: float = _smooth_support
		pelvis_y -= (0.032 + maxf(0.0, sin(_gait_phase)) * 0.02 * m) * sp
		sh_l_rot = sh_l_rot.lerp(Vector3(0.16, 0.56, -1.16 + step_bob), sp)
		fa_l_x = lerpf(fa_l_x, 1.28, sp)
		fa_l_y = lerpf(fa_l_y, 0.0, sp)
		clav_l_rot = clav_l_rot.lerp(Vector3(0.0, 0.04, 0.04), sp)
		torso_rot.z += (0.13 + sin(_gait_phase) * 0.035 * m) * sp
		torso_rot.x -= 0.10 * sp
		head_rot.y += 0.14 * sp
		head_rot.z += 0.05 * sp
	if _smooth_lean > 0.005:
		var ln: float = _smooth_lean
		pelvis_y -= (0.055 + maxf(0.0, sin(_gait_phase)) * 0.045 * m) * ln
		hip_l_x *= lerpf(1.0, 0.74, ln)
		hip_r_x *= lerpf(1.0, 0.54, ln)
		knee_r_x *= lerpf(1.0, 0.72, ln)
		sh_r_rot = sh_r_rot.lerp(Vector3(0.18, -0.44, 1.56 + step_bob), ln)
		fa_r_x = lerpf(fa_r_x, 0.82, ln)
		fa_r_y = lerpf(fa_r_y, 0.0, ln)
		sh_l_rot = sh_l_rot.lerp(Vector3(0.24 + sin(_gait_phase + PI) * 0.14 * m, 0.0, -0.14), ln)
		fa_l_x = lerpf(fa_l_x, 0.42, ln)
		torso_rot.z -= (0.21 + sin(_gait_phase) * 0.04 * m) * ln
		torso_rot.x -= 0.16 * ln
		head_rot.z -= 0.12 * ln
		head_rot.x -= 0.12 * ln
		if _smooth_breath_pause > 0.01:
			var bp: float = _smooth_breath_pause * ln
			var heave: float = sin(_idle_time * 3.1) * 0.045 * bp
			pelvis_y -= 0.042 * bp
			torso_rot.x -= 0.24 * bp - heave
			head_rot.x -= 0.16 * bp + heave * 0.8

	# Elder steadied on both sides by children, right hand forward on her stick, left resting on the child's shoulder
	if _smooth_kid_supported > 0.005:
		var ks: float = _smooth_kid_supported
		var stick_bob: float = sin(_gait_phase * 2.0) * 0.025 * m
		sh_l_rot = sh_l_rot.lerp(Vector3(0.06 + stick_bob, 0.0, -0.28), ks)
		fa_l_x = lerpf(fa_l_x, 0.24, ks)
		fa_l_y = lerpf(fa_l_y, 0.0, ks)
		sh_r_rot = sh_r_rot.lerp(Vector3(0.28 + stick_bob, -0.06, 0.0), ks)
		fa_r_x = lerpf(fa_r_x, 0.88, ks)
		fa_r_y = lerpf(fa_r_y, 0.0, ks)
		hand_r_rot = hand_r_rot.lerp(Vector3(-0.18, 0.0, 0.0), ks)
		torso_rot.x -= 0.06 * ks
		head_rot.x += 0.04 * ks

	# Child walking beside an adult and wrapping the inner arm behind their waist to steady them
	var sup_w: float = maxf(_smooth_support_l, _smooth_support_r)
	if sup_w > 0.005:
		var reach_bob: float = sin(_gait_phase) * 0.03 * m
		torso_rot.x -= 0.06 * sup_w
		head_rot.x += 0.04 * sup_w
		if _smooth_support_r > 0.005:
			var sr: float = _smooth_support_r
			sh_r_rot = sh_r_rot.lerp(Vector3(0.14 + reach_bob, -0.68, 1.06), sr)
			fa_r_x = lerpf(fa_r_x, 0.90, sr)
			fa_r_y = lerpf(fa_r_y, 0.0, sr)
			torso_rot.z -= 0.04 * sr
			head_rot.y -= 0.14 * sr
		if _smooth_support_l > 0.005:
			var sl: float = _smooth_support_l
			sh_l_rot = sh_l_rot.lerp(Vector3(0.14 + reach_bob, 0.68, -1.08), sl)
			fa_l_x = lerpf(fa_l_x, 0.90, sl)
			fa_l_y = lerpf(fa_l_y, 0.0, sl)
			torso_rot.z += 0.04 * sl
			head_rot.y += 0.14 * sl

	# Exposed-pass crouch
	if _smooth_crouch > 0.01:
		var cr: float = _smooth_crouch
		var drop: float = lerpf(0.42, 0.28, m) * cr
		pelvis_y -= drop
		var hip_bend_l: float = lerpf(1.28, 0.78, m) * cr
		var hip_bend_r: float = lerpf(1.12, 0.78, m) * cr
		var knee_bend_l: float = lerpf(1.78, 1.28, m) * cr
		var knee_bend_r: float = lerpf(1.66, 1.28, m) * cr
		hip_l_x = hip_l_x * lerpf(1.0, 0.72, cr) + hip_bend_l
		hip_r_x = hip_r_x * lerpf(1.0, 0.72, cr) + hip_bend_r
		knee_l_x -= knee_bend_l
		knee_r_x -= knee_bend_r
		foot_l_x = lerpf(foot_l_x, 0.38, cr * (1.0 - m * 0.45))
		foot_r_x = lerpf(foot_r_x, 0.38, cr * (1.0 - m * 0.45))
		torso_rot.x -= lerpf(0.66, 0.52, m) * cr
		head_rot.x += lerpf(0.28, 0.24, m) * cr
		if not supporting_left and not leaning_on_right and not supported_by_children:
			sh_l_rot.x = sh_l_rot.x * lerpf(1.0, 0.45, cr) + lerpf(0.52, 0.28, m) * cr
			sh_l_rot.z = lerpf(sh_l_rot.z, -0.16, cr * (1.0 - m * 0.5))
			fa_l_x += lerpf(1.18, 0.72, m) * cr
			if not carrying_right_shoulder and not holding_cira_lamp:
				sh_r_rot.x = sh_r_rot.x * lerpf(1.0, 0.45, cr) + lerpf(0.48, 0.28, m) * cr
				sh_r_rot.z = lerpf(sh_r_rot.z, 0.16, cr * (1.0 - m * 0.5))
				fa_r_x += lerpf(1.14, 0.72, m) * cr
		skirt_f_rot.x += lerpf(0.62, 0.36, m) * cr
		skirt_b_rot.x -= lerpf(0.30, 0.16, m) * cr

	# Secondary wind + inertia flutter for feqiyane sleeve tails and serpoş veil
	var wind_flutter: float = sin(_idle_time * 3.1) * 0.055 + sin(_idle_time * 5.8 + 0.7) * 0.025
	var wind_sway: float = sin(_idle_time * 1.85 + 0.4) * 0.055 + cos(_idle_time * 3.9) * 0.022
	var trail_back: float = -lerpf(0.14, 0.62, r) * m
	var hang_l: float = -(pelvis_rot.x + torso_rot.x + sh_l_rot.x + fa_l_x)
	var hang_r: float = -(pelvis_rot.x + torso_rot.x + sh_r_rot.x + fa_r_x)
	var feq_l_x: float = hang_l + trail_back + wind_flutter - maxf(0.0, sin(ph_r)) * 0.18 * m
	var feq_r_x: float = hang_r + trail_back - wind_flutter - maxf(0.0, sin(ph_l)) * 0.18 * m

	# Spring-damped veil tail trailing cleanly behind head movement, wind, and gait
	var want_veil_pitch: float = clampf(-(pelvis_rot.x + torso_rot.x + head_rot.x) * 0.75 + lerpf(0.06, 0.36, r) * m + wind_flutter * 0.65 - _smooth_accel * 0.025, -0.35, 0.65)
	var want_veil_roll: float = clampf(-_smooth_bank * 0.28 + wind_sway + sin(_gait_phase) * 0.045 * m, -0.40, 0.40)
	_veil_pitch_vel += (want_veil_pitch - _veil_pitch) * 32.0 * safe_dt
	_veil_pitch_vel *= exp(-6.2 * safe_dt)
	_veil_pitch = clampf(_veil_pitch + _veil_pitch_vel * safe_dt, -0.45, 0.72)
	_veil_roll_vel += (want_veil_roll - _veil_roll) * 26.0 * safe_dt
	_veil_roll_vel *= exp(-5.6 * safe_dt)
	_veil_roll = clampf(_veil_roll + _veil_roll_vel * safe_dt, -0.45, 0.45)

	# --- Blend active full-body interaction pose over locomotion ---
	if _action_name != "":
		if _action_holding:
			_action_hold_time += delta
		else:
			_action_time += delta

		var t: float = clampf(_action_time / maxf(_action_duration, 0.1), 0.0, 1.0)
		if not _action_midpoint_emitted and t >= _action_midpoint_t:
			_action_midpoint_emitted = true
			if _action_hold_peak:
				_action_holding = true
			action_midpoint.emit(_action_name)

		var pose: Dictionary = _sample_action_pose(_action_name, t, _action_hold_time)
		var w: float = float(pose.get("weight", 0.0))
		_action_blend = lerpf(_action_blend, w, clampf(delta * 14.0, 0.0, 1.0))
		var b: float = _action_blend

		pelvis_y = lerpf(pelvis_y, _pelvis_base_y + float(pose.get("pelvis_dy", 0.0)), b)
		pelvis_rot = pelvis_rot.lerp(pose.get("pelvis_rot", Vector3.ZERO) as Vector3, b)
		hip_l_x = lerpf(hip_l_x, float(pose.get("hip_l_x", 0.0)), b)
		knee_l_x = lerpf(knee_l_x, float(pose.get("knee_l_x", 0.0)), b)
		hip_r_x = lerpf(hip_r_x, float(pose.get("hip_r_x", 0.0)), b)
		knee_r_x = lerpf(knee_r_x, float(pose.get("knee_r_x", 0.0)), b)
		foot_l_x = lerpf(foot_l_x, clampf(-(hip_l_x + knee_l_x) * 0.45, -0.35, 0.45), b)
		foot_r_x = lerpf(foot_r_x, clampf(-(hip_r_x + knee_r_x) * 0.45, -0.35, 0.45), b)
		skirt_f_rot = skirt_f_rot.lerp(pose.get("skirt_f", Vector3.ZERO) as Vector3, b)
		skirt_b_rot = skirt_b_rot.lerp(pose.get("skirt_b", Vector3.ZERO) as Vector3, b)
		torso_rot = torso_rot.lerp(pose.get("torso", Vector3.ZERO) as Vector3, b)
		head_rot = head_rot.lerp(pose.get("head", Vector3.ZERO) as Vector3, b)
		sh_l_rot = sh_l_rot.lerp(pose.get("sh_l", Vector3.ZERO) as Vector3, b)
		fa_l_x = lerpf(fa_l_x, float(pose.get("fa_l_x", 0.12)), b)
		sh_r_rot = sh_r_rot.lerp(pose.get("sh_r", Vector3.ZERO) as Vector3, b)
		fa_r_x = lerpf(fa_r_x, float(pose.get("fa_r_x", 0.12)), b)
		feq_l_x = lerpf(feq_l_x, float(pose.get("feq_l_x", 0.12)) + wind_flutter * 0.5, b)
		feq_r_x = lerpf(feq_r_x, float(pose.get("feq_r_x", 0.12)) - wind_flutter * 0.5, b)

		if not _action_holding and t >= 1.0:
			var finished_name: String = _action_name
			_action_name = ""
			_action_blend = 0.0
			action_finished.emit(finished_name)
	else:
		_action_blend = lerpf(_action_blend, 0.0, clampf(delta * 10.0, 0.0, 1.0))

	# --- Apply final joint transforms ---
	_set_pelvis_pos(Vector3(pelvis_x, pelvis_y, pelvis_z))
	_set_part_euler(_pelvis, _b_pelvis, pelvis_rot)
	_set_part_euler(_hip_l, _b_hip_l, Vector3(hip_l_x, 0.0, 0.0))
	_set_part_euler(_knee_l, _b_knee_l, Vector3(knee_l_x, 0.0, 0.0))
	_set_part_euler(_hip_r, _b_hip_r, Vector3(hip_r_x, 0.0, 0.0))
	_set_part_euler(_knee_r, _b_knee_r, Vector3(knee_r_x, 0.0, 0.0))
	_set_bone_euler(_b_foot_l, Vector3(foot_l_x, 0.0, 0.0))
	_set_bone_euler(_b_foot_r, Vector3(foot_r_x, 0.0, 0.0))
	_set_part_euler(_skirt_front, _b_skirt_f, skirt_f_rot)
	_set_part_euler(_skirt_back, _b_skirt_b, skirt_b_rot)

	if _skel != null:
		# Split spine & neck naturally so torso/ribcage/head bend like a real human spine!
		_set_bone_euler(_b_torso, torso_rot * 0.44)
		_set_bone_euler(_b_chest, torso_rot * 0.56 + Vector3(breath * 0.012, 0.0, 0.0))
		_set_bone_euler(_b_neck, head_rot * 0.38)
		_set_bone_euler(_b_head, head_rot * 0.62)
		_set_bone_euler(_b_veil, Vector3(_veil_pitch, 0.0, _veil_roll))
		_set_bone_euler(_b_clav_l, clav_l_rot)
		_set_bone_euler(_b_clav_r, clav_r_rot)
		_set_bone_euler(_b_hand_l, hand_l_rot)
		_set_bone_euler(_b_hand_r, hand_r_rot)
	else:
		_set_part_euler(_torso, _b_torso, torso_rot)
		_set_part_euler(_head, _b_head, head_rot)

	_set_part_euler(_shoulder_l, _b_sh_l, sh_l_rot)
	_set_part_euler(_forearm_l, _b_fa_l, Vector3(fa_l_x, fa_l_y, 0.0))
	_set_part_euler(_shoulder_r, _b_sh_r, sh_r_rot)
	_set_part_euler(_forearm_r, _b_fa_r, Vector3(fa_r_x, fa_r_y, 0.0))

	_set_part_euler(_feqiyane_l, _b_feq_l, Vector3(feq_l_x, 0.0, wind_sway * 0.6))
	_set_part_euler(_feqiyane_r, _b_feq_r, Vector3(feq_r_x, 0.0, -wind_sway * 0.6))
	if _skel == null:
		if _feqiyane_l != null and supporting_left:
			_hang_plumb(_feqiyane_l, wind_flutter)
		if _feqiyane_r != null and leaning_on_right:
			_hang_plumb(_feqiyane_r, -wind_flutter)


func _hang_plumb(tail: Node3D, flutter: float) -> void:
	if _rig_owner == null or not tail.is_inside_tree():
		return
	tail.global_basis = _rig_owner.global_basis * Basis(Vector3.RIGHT, -0.1 + flutter * 0.5)


func _smooth_bell(t: float, rise_end: float = 0.30, fall_start: float = 0.72) -> float:
	if t < rise_end:
		var u: float = clampf(t / maxf(rise_end, 0.01), 0.0, 1.0)
		return u * u * (3.0 - 2.0 * u)
	elif t <= fall_start:
		return 1.0
	else:
		var u: float = clampf((1.0 - t) / maxf(1.0 - fall_start, 0.01), 0.0, 1.0)
		return u * u * (3.0 - 2.0 * u)


func _sample_action_pose(action_name: String, t: float, hold_t: float) -> Dictionary:
	return HumanoidActionPoses.sample(action_name, t, hold_t)


func update_npc_idle(delta: float) -> void:
	_idle_time += delta
	var breath: float = sin(_idle_time * 1.65)
	var slow_sway: float = sin(_idle_time * 0.52)
	var sigh: float = pow(maxf(0.0, sin(_idle_time * 0.29 + 1.1)), 6.0)

	var react_wave: float = 0.0
	if _npc_react_duration > 0.0:
		_npc_react_time += delta
		var rt: float = clampf(_npc_react_time / _npc_react_duration, 0.0, 1.0)
		react_wave = sin(rt * PI)
		if rt >= 1.0:
			_npc_react_duration = 0.0

	var torso_e := Vector3(breath * 0.018, 0.0, 0.0)
	var sh_l_e := Vector3(0.42, 0.0, -0.18) if npc_seated else Vector3.ZERO
	var sh_r_e := Vector3(0.42, 0.0, 0.18) if npc_seated else Vector3.ZERO
	var fa_l_e := Vector3(0.85 if npc_seated else 0.18, 0.0, 0.0)
	var fa_r_e := Vector3(0.85 if npc_seated else 0.20, 0.0, 0.0)

	match npc_idle_style:
		"daye":
			# Tired, steady seated breathing with occasional deep sigh & quiet hand settle
			torso_e = Vector3(breath * 0.026 - sigh * 0.042 - react_wave * 0.11, slow_sway * 0.025, sin(_idle_time * 0.42) * 0.018)
			if npc_seated:
				sh_l_e = Vector3(0.42 + sin(_idle_time * 0.7) * 0.018, 0.0, -0.18)
				sh_r_e = Vector3(0.42 + react_wave * 0.26, 0.0, 0.18)
				fa_l_e = Vector3(0.86 + sigh * 0.04, 0.0, 0.0)
				fa_r_e = Vector3(0.86 + react_wave * 0.34, 0.0, 0.0)
			else:
				sh_l_e = Vector3(0.06 + sin(_idle_time * 0.7) * 0.02, 0.0, 0.04)
				sh_r_e = Vector3(0.08 + react_wave * 0.40, 0.0, -0.04)
				fa_l_e = Vector3(0.24 + sigh * 0.05, 0.0, 0.0)
				fa_r_e = Vector3(0.26 + react_wave * 0.62, 0.0, 0.0)
		"sirin":
			# Practical rhythmic tending of hearth/dough with subtle alternating forearm work
			var work: float = sin(_idle_time * 2.2)
			torso_e = Vector3(-0.065 + sin(_idle_time * 1.4) * 0.036 - react_wave * 0.12, sin(_idle_time * 0.78) * 0.075, work * 0.018)
			sh_l_e = Vector3(0.09 + work * 0.09 + react_wave * 0.30, 0.0, 0.05)
			sh_r_e = Vector3(0.12 - work * 0.09 + react_wave * 0.38, 0.0, -0.05)
			fa_l_e = Vector3(0.32 + maxf(0.0, work) * 0.16, 0.0, 0.0)
			fa_r_e = Vector3(0.30 + react_wave * 0.52 + maxf(0.0, -work) * 0.16, 0.0, 0.0)
		"rostem":
			# Watchful elder scanning the valley with subtle standing weight shift
			torso_e = Vector3(breath * 0.018 - react_wave * 0.07, sin(_idle_time * 0.38) * 0.065, slow_sway * 0.018)
			sh_r_e = Vector3(0.05 + react_wave * 0.25, 0.0, -0.04)
			fa_r_e = Vector3(0.22 + react_wave * 0.45, 0.0, 0.0)
		"hesen":
			# Dengbêj gently swaying to his own hummed lawik cadence
			torso_e = Vector3(-0.045 + sin(_idle_time * 1.08) * 0.038 - react_wave * 0.09, sin(_idle_time * 0.48) * 0.045, sin(_idle_time * 0.68) * 0.034)
			if npc_seated:
				sh_l_e = Vector3(0.42, 0.0, -0.18)
				sh_r_e = Vector3(0.42 + sin(_idle_time * 1.08) * 0.035 + react_wave * 0.22, 0.0, 0.18)
				fa_l_e = Vector3(0.85, 0.0, 0.0)
				fa_r_e = Vector3(0.85 + react_wave * 0.30, 0.0, 0.0)
			else:
				sh_r_e = Vector3(sin(_idle_time * 1.08) * 0.06 + react_wave * 0.36, 0.0, -0.03)
				fa_r_e = Vector3(0.24 + react_wave * 0.56, 0.0, 0.0)
		_:
			torso_e = Vector3(breath * 0.020, slow_sway * 0.02, 0.0)

	if _skel != null:
		_set_bone_euler(_b_torso, torso_e * 0.42)
		_set_bone_euler(_b_chest, torso_e * 0.58)
		_set_bone_euler(_b_clav_l, Vector3(0.0, 0.0, -breath * 0.016))
		_set_bone_euler(_b_clav_r, Vector3(0.0, 0.0, breath * 0.016))
		_set_bone_euler(_b_veil, Vector3(sin(_idle_time * 2.2) * 0.04, 0.0, sin(_idle_time * 1.4) * 0.035))
	else:
		_set_part_euler(_torso, _b_torso, torso_e)

	_set_part_euler(_shoulder_l, _b_sh_l, sh_l_e)
	_set_part_euler(_forearm_l, _b_fa_l, fa_l_e)
	_set_part_euler(_shoulder_r, _b_sh_r, sh_r_e)
	_set_part_euler(_forearm_r, _b_fa_r, fa_r_e)

	# Gentle warm gaze tracking toward Avin when she approaches within 5.5m
	var target_yaw: float = sin(_idle_time * 0.48) * (0.24 if npc_idle_style == "rostem" else 0.09)
	if _look_target != null and is_instance_valid(_look_target) and _rig_owner != null:
		var dist: float = _rig_owner.global_position.distance_to(_look_target.global_position)
		if dist < 5.5:
			var local_target: Vector3 = _rig_owner.to_local(_look_target.global_position)
			var desired: float = atan2(-local_target.x, -local_target.z)
			target_yaw = clampf(desired, -0.78, 0.78)
	_npc_look_yaw = lerp_angle(_npc_look_yaw, target_yaw, clampf(delta * 3.5, 0.0, 1.0))
	var head_e := Vector3(breath * 0.018 - sigh * 0.03 - react_wave * 0.14, _npc_look_yaw, slow_sway * 0.015)
	if _skel != null:
		_set_bone_euler(_b_neck, head_e * 0.36)
		_set_bone_euler(_b_head, head_e * 0.64)
	else:
		_set_part_euler(_head, _b_head, head_e)
