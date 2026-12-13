extends Node
class_name HumanoidAnimator

## Procedural articulated humanoid animator for Kurdish characters.
## Drives Pelvis, Torso, HeadPivot, ShoulderL/R, ForearmL/R, HipL/R, KneeL/R,
## SkirtFront/Back, and FeqiyaneL/R through seamless Idle -> Walk -> Run cycles,
## carrying poses (kelim / wool bundle), and subtle NPC breathing + gaze tracking.

signal footstep_triggered

@export var walk_ref_speed: float = 2.85
@export var run_ref_speed: float = 5.35
@export var carrying_right_shoulder: bool = false
@export var npc_idle_style: String = "" # "", "daye", "sirin", "rostem"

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

var _pelvis_base_y: float = 0.88
var _gait_phase: float = 0.0
var _prev_sin_sign: float = 0.0
var _idle_time: float = 0.0
var _smooth_move: float = 0.0
var _smooth_run: float = 0.0
var _look_target: Node3D = null
var _rig_owner: Node3D = null


func bind_to_model(model_root: Node3D) -> void:
	_rig_owner = model_root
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
		_pelvis_base_y = _pelvis.position.y
	_idle_time = randf() * TAU


func set_look_target(target: Node3D) -> void:
	_look_target = target


func _find_by_prefix(node: Node, prefix: String) -> Node3D:
	if node is Node3D and node.name.begins_with(prefix):
		return node as Node3D
	for child in node.get_children():
		var found: Node3D = _find_by_prefix(child, prefix)
		if found != null:
			return found
	return null


func update_locomotion(delta: float, horizontal_speed: float, is_running: bool) -> void:
	_idle_time += delta

	var target_move: float = clampf(horizontal_speed / maxf(walk_ref_speed, 0.1), 0.0, 1.0)
	var target_run: float = 0.0
	if horizontal_speed > walk_ref_speed * 0.85 and is_running:
		target_run = clampf((horizontal_speed - walk_ref_speed * 0.7) / maxf(run_ref_speed - walk_ref_speed * 0.7, 0.5), 0.0, 1.0)
	elif horizontal_speed > walk_ref_speed * 1.15:
		target_run = clampf((horizontal_speed - walk_ref_speed) / maxf(run_ref_speed - walk_ref_speed, 0.5), 0.0, 1.0)

	var blend_rate: float = clampf(delta * 9.5, 0.0, 1.0)
	_smooth_move = lerpf(_smooth_move, target_move, blend_rate)
	_smooth_run = lerpf(_smooth_run, target_run, blend_rate)

	if _smooth_move > 0.04:
		# Cadence scales naturally with actual speed (faster & punchier when running)
		var cadence: float = lerpf(6.8, 11.4, _smooth_run) * clampf(horizontal_speed / lerpf(walk_ref_speed, run_ref_speed, _smooth_run), 0.55, 1.25)
		_gait_phase += delta * cadence
		var cur_sin: float = sin(_gait_phase)
		if _prev_sin_sign != 0.0 and signf(cur_sin) != signf(_prev_sin_sign):
			footstep_triggered.emit()
		_prev_sin_sign = cur_sin
	else:
		_prev_sin_sign = 0.0

	var m: float = _smooth_move
	var r: float = _smooth_run
	var breath: float = sin(_idle_time * 2.1)

	# --- Pelvis: double-frequency vertical stride bounce + natural hip yaw & roll ---
	if _pelvis != null:
		var bounce_amp: float = lerpf(0.032, 0.072, r) * m
		var crouch_drop: float = lerpf(0.015, 0.055, r) * m
		_pelvis.position.y = _pelvis_base_y - crouch_drop + absf(sin(_gait_phase)) * bounce_amp
		_pelvis.rotation.y = sin(_gait_phase) * lerpf(0.08, 0.16, r) * m
		_pelvis.rotation.z = cos(_gait_phase) * lerpf(0.032, 0.055, r) * m

	# --- Legs (HipL/R & KneeL/R): positive X = swing forward (-Z), negative X = knee bend back ---
	var hip_amp: float = lerpf(0.46, 0.92, r) * m
	var knee_swing_amp: float = lerpf(0.56, 1.32, r) * m
	var knee_stance_amp: float = lerpf(0.06, 0.20, r) * m

	_drive_leg(_hip_l, _knee_l, _gait_phase, hip_amp, knee_swing_amp, knee_stance_amp)
	_drive_leg(_hip_r, _knee_r, _gait_phase + PI, hip_amp, knee_swing_amp, knee_stance_amp)

	# --- Avin's Flowing Dress Panels (SkirtFront / SkirtBack) ---
	var stride_abs: float = absf(sin(_gait_phase)) * m
	if _skirt_front != null:
		_skirt_front.rotation.x = lerpf(0.02, 0.34, r) * stride_abs + 0.06 * m
		_skirt_front.rotation.z = sin(_gait_phase) * 0.06 * m
	if _skirt_back != null:
		_skirt_back.rotation.x = -lerpf(0.05, 0.42, r) * stride_abs - 0.14 * r * m
		_skirt_back.rotation.z = -sin(_gait_phase) * 0.06 * m

	# --- Torso: forward lean (negative X), counter-rotation yaw opposite hips, idle breath ---
	if _torso != null:
		var lean: float = -lerpf(0.06, 0.23, r) * m
		_torso.rotation.x = lean + breath * 0.014 * (1.0 - m * 0.5)
		_torso.rotation.y = -sin(_gait_phase) * lerpf(0.09, 0.21, r) * m
		_torso.rotation.z = -cos(_gait_phase) * lerpf(0.02, 0.04, r) * m

	# --- Head: keep gaze level while running + subtle alive idle micro-motion ---
	if _head != null:
		_head.rotation.x = lerpf(0.04, 0.16, r) * m + breath * 0.012
		_head.rotation.y = sin(_idle_time * 0.65) * 0.06 * (1.0 - m)

	# --- Arms: counter-phase swing to legs (L arm with R leg), athletic elbow bend in run ---
	var arm_amp: float = lerpf(0.36, 0.84, r) * m
	var elbow_base: float = lerpf(0.14, 0.96, r) * m + 0.10 * (1.0 - m)

	if _shoulder_l != null:
		var swing_l: float = sin(_gait_phase + PI) * arm_amp
		_shoulder_l.rotation.x = swing_l
		_shoulder_l.rotation.z = 0.04 + 0.08 * r * m
	if _forearm_l != null:
		var extra_bend_l: float = maxf(0.0, sin(_gait_phase + PI)) * lerpf(0.18, 0.35, r) * m
		_forearm_l.rotation.x = elbow_base + extra_bend_l

	if carrying_right_shoulder:
		# Steadying the rolled kelim or shoulder wool bundle naturally with right hand
		if _shoulder_r != null:
			_shoulder_r.rotation.x = 0.46 + sin(_gait_phase) * 0.05 * m
			_shoulder_r.rotation.z = -0.10
		if _forearm_r != null:
			_forearm_r.rotation.x = 1.28 + cos(_gait_phase) * 0.04 * m
	else:
		if _shoulder_r != null:
			var swing_r: float = sin(_gait_phase) * arm_amp
			_shoulder_r.rotation.x = swing_r
			_shoulder_r.rotation.z = -(0.04 + 0.08 * r * m)
		if _forearm_r != null:
			var extra_bend_r: float = maxf(0.0, sin(_gait_phase)) * lerpf(0.18, 0.35, r) * m
			_forearm_r.rotation.x = elbow_base + extra_bend_r

	# --- Flowing Kurdish Feqiyane Sleeves trailing gracefully with speed & breeze ---
	var wind_flutter: float = sin(_idle_time * 3.6) * 0.06 + sin(_idle_time * 6.2) * 0.03
	var trail_back: float = -lerpf(0.16, 0.68, r) * m
	if _feqiyane_l != null:
		_feqiyane_l.rotation.x = trail_back + wind_flutter - maxf(0.0, sin(_gait_phase + PI)) * 0.18 * m
	if _feqiyane_r != null:
		_feqiyane_r.rotation.x = trail_back - wind_flutter - maxf(0.0, sin(_gait_phase)) * 0.18 * m


func _drive_leg(hip: Node3D, knee: Node3D, phase: float, hip_amp: float, knee_swing_amp: float, knee_stance_amp: float) -> void:
	if hip != null:
		# Slight bias forward during run for crisp high-knee drive
		var drive: float = sin(phase) * hip_amp
		hip.rotation.x = drive
	if knee != null:
		# Asymmetric knee flexion: deep bend on swing-through (cos > 0), soft absorb on stance
		var swing_factor: float = clampf(cos(phase - 0.35), 0.0, 1.0)
		var stance_factor: float = clampf(-sin(phase), 0.0, 1.0)
		knee.rotation.x = -(swing_factor * knee_swing_amp + stance_factor * knee_stance_amp)


func update_npc_idle(delta: float) -> void:
	_idle_time += delta
	var breath: float = sin(_idle_time * 1.75)

	if _torso != null:
		match npc_idle_style:
			"daye":
				_torso.rotation.x = breath * 0.022
				_torso.rotation.z = sin(_idle_time * 0.6) * 0.015
			"sirin":
				# Gentle practical motion tending embers / dough
				_torso.rotation.x = -0.06 + sin(_idle_time * 1.6) * 0.035
				_torso.rotation.y = sin(_idle_time * 0.85) * 0.06
			"rostem":
				# Steady watchful posture overlooking the valley
				_torso.rotation.x = breath * 0.016
				_torso.rotation.y = sin(_idle_time * 0.42) * 0.05
			_:
				_torso.rotation.x = breath * 0.018

	if npc_idle_style == "sirin":
		if _shoulder_l != null:
			_shoulder_l.rotation.x = sin(_idle_time * 2.1) * 0.08
		if _shoulder_r != null:
			_shoulder_r.rotation.x = cos(_idle_time * 2.1) * 0.08

	# Gentle warm gaze tracking toward Avin when she approaches within 5.5m
	if _head != null and _rig_owner != null:
		var target_yaw: float = sin(_idle_time * 0.52) * (0.22 if npc_idle_style == "rostem" else 0.08)
		if _look_target != null and is_instance_valid(_look_target):
			var dist: float = _rig_owner.global_position.distance_to(_look_target.global_position)
			if dist < 5.5:
				var local_target: Vector3 = _rig_owner.to_local(_look_target.global_position)
				var desired: float = atan2(-local_target.x, -local_target.z)
				target_yaw = clampf(desired, -0.75, 0.75)
		_head.rotation.y = lerp_angle(_head.rotation.y, target_yaw, clampf(delta * 3.5, 0.0, 1.0))
		_head.rotation.x = breath * 0.016
