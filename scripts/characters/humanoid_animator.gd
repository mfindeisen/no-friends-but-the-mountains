extends Node
class_name HumanoidAnimator

## Procedural articulated humanoid animator for Kurdish characters.
## Drives Pelvis, Torso, HeadPivot, ShoulderL/R, ForearmL/R, HipL/R, KneeL/R,
## SkirtFront/Back, and FeqiyaneL/R through seamless Idle -> Walk -> Run cycles,
## carrying poses, NPC breathing + gaze tracking, and full-body interaction
## animations (kneel_water, pickup_heavy, pickup_gentle, tend_fire, offer_warmth,
## inspect_low, kneel_listen, greet_talk, help_up, rise_supported), and walking arm in
## arm (supporting_left / leaning_on_right).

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
## Child clutching the dress/hem ahead while walking (-1 = left hand, +1 = right hand, 0 = none).
@export var holding_hem_side: int = 0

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
var _prev_contact: float = 0.0
var _idle_time: float = 0.0
var _smooth_move: float = 0.0
var _smooth_run: float = 0.0
var _smooth_slope: float = 0.0
var _smooth_bank: float = 0.0
var _smooth_breath_pause: float = 0.0
var _smooth_crouch: float = 0.0
var _smooth_support: float = 0.0
var _smooth_lean: float = 0.0
var _smooth_hem_l: float = 0.0
var _smooth_hem_r: float = 0.0
var _smooth_look_yaw: float = 0.0
var _smooth_look_pitch: float = 0.0
var _look_target: Node3D = null
var _rig_owner: Node3D = null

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
			# Sitting down slowly and quietly beside Dayê under the tarp (held until dusk settles).
			_action_duration = 1.95
			_action_midpoint_t = 0.50
		"greet_talk":
			_action_duration = 0.85
			_action_midpoint_t = 0.42
		"help_up":
			_action_duration = 1.9
			_action_midpoint_t = 0.45
		"rest_low":
			# An old woman sinking down on her heels to get her breath back (held).
			_action_duration = 2.2
			_action_midpoint_t = 0.5
		"duck_low":
			# Dropping low and small, out of a searchlight (held).
			_action_duration = 0.9
			_action_midpoint_t = 0.45
		"rise_supported":
			# Starts fully crouched (no blend-in) and straightens up under Avîn's arm.
			_action_duration = 1.05
			_action_midpoint_t = 0.5
			_action_blend = 1.0
		"step_up":
			# Very slow, careful high-knee step up onto a rock ledge.
			_action_duration = 2.40
			_action_midpoint_t = 0.45
		"pull_up_step":
			# Standing on a rock ledge, slowly leaning down to reach out a hand and pull Dayê up.
			_action_duration = 5.40
			_action_midpoint_t = 0.48
		"climb_step_supported":
			# Slow, arduous climb onto a stone slab while being steadied and pulled from above.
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
		# Resume smoothly from just past peak to stand back up (help_up goes on from its
		# hold point: the lift starts right there).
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


func update_locomotion(delta: float, horizontal_speed: float, is_running: bool) -> void:
	_idle_time += delta

	# If player starts walking while holding a pose, smoothly release it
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

	if _smooth_move > 0.04 and _action_name == "":
		var cadence: float = lerpf(6.8, 11.4, _smooth_run) * clampf(horizontal_speed / lerpf(walk_ref_speed, run_ref_speed, _smooth_run), 0.55, 1.25)
		_gait_phase += delta * cadence
		# A heel lands where the legs are furthest apart (sin(phase) = ±1), just as the
		# swinging knee straightens: that is where cos() crosses zero, plus a small lag.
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
	_smooth_hem_r = lerpf(_smooth_hem_r, 1.0 if holding_hem_side > 0 else 0.0, pose_rate)
	_smooth_hem_l = lerpf(_smooth_hem_l, 1.0 if holding_hem_side < 0 else 0.0, pose_rate)
	var uphill: float = maxf(_smooth_slope, 0.0)
	var downhill: float = minf(_smooth_slope, 0.0)
	var breath: float = sin(_idle_time * 2.1)

	# --- Base locomotion & idle pose values ---
	var pelvis_y: float = _pelvis_base_y - lerpf(0.015, 0.055, r) * m - uphill * 0.045 * m + absf(sin(_gait_phase)) * lerpf(0.032, 0.072, r) * m
	var pelvis_rot := Vector3(0.0, sin(_gait_phase) * lerpf(0.08, 0.16, r) * m, cos(_gait_phase) * lerpf(0.032, 0.055, r) * m + _smooth_bank * 0.055 * m)

	var hip_amp: float = (lerpf(0.46, 0.92, r) + uphill * 0.18) * m
	var knee_swing_amp: float = (lerpf(0.56, 1.32, r) + uphill * 0.42) * m
	var knee_stance_amp: float = lerpf(0.06, 0.20, r) * m
	var hip_l_x: float = sin(_gait_phase) * hip_amp
	var knee_l_x: float = -(clampf(cos(_gait_phase - 0.35), 0.0, 1.0) * knee_swing_amp + clampf(-sin(_gait_phase), 0.0, 1.0) * knee_stance_amp)
	var hip_r_x: float = sin(_gait_phase + PI) * hip_amp
	var knee_r_x: float = -(clampf(cos(_gait_phase + PI - 0.35), 0.0, 1.0) * knee_swing_amp + clampf(-sin(_gait_phase + PI), 0.0, 1.0) * knee_stance_amp)

	var stride_abs: float = absf(sin(_gait_phase)) * m
	var skirt_f_rot := Vector3(lerpf(0.02, 0.34, r) * stride_abs + 0.06 * m, 0.0, sin(_gait_phase) * 0.06 * m)
	var skirt_b_rot := Vector3(-lerpf(0.05, 0.42, r) * stride_abs - 0.14 * r * m, 0.0, -sin(_gait_phase) * 0.06 * m)

	var torso_rot := Vector3(
		-lerpf(0.06, 0.23, r) * m - uphill * 0.48 * m - downhill * 0.28 * m + breath * 0.014 * (1.0 - m * 0.5),
		-sin(_gait_phase) * lerpf(0.09, 0.21, r) * m,
		-cos(_gait_phase) * lerpf(0.02, 0.04, r) * m + _smooth_bank * 0.11 * m
	)
	var head_rot := Vector3(
		lerpf(0.04, 0.16, r) * m + uphill * 0.14 * m + breath * 0.012,
		sin(_idle_time * 0.65) * 0.06 * (1.0 - m),
		0.0
	)
	# Subtle head look-at toward nearby interactables/people during locomotion.
	var want_look_y: float = 0.0
	var want_look_x: float = 0.0
	if _look_target != null and is_instance_valid(_look_target) and _rig_owner != null and _action_name == "":
		var to_t: Vector3 = _look_target.global_position - (_rig_owner.global_position + Vector3(0.0, 1.35, 0.0))
		if to_t.length_squared() > 0.04 and to_t.length_squared() < 25.0:
			var local_dir: Vector3 = _rig_owner.global_transform.basis.inverse() * to_t.normalized()
			if local_dir.z < -0.15:
				want_look_y = clampf(atan2(-local_dir.x, -local_dir.z), -0.44, 0.44)
				want_look_x = clampf(asin(clampf(local_dir.y, -0.6, 0.6)), -0.22, 0.18)
	_smooth_look_yaw = lerpf(_smooth_look_yaw, want_look_y, clampf(delta * 5.0, 0.0, 1.0))
	_smooth_look_pitch = lerpf(_smooth_look_pitch, want_look_x, clampf(delta * 5.0, 0.0, 1.0))
	head_rot.y += _smooth_look_yaw
	head_rot.x += _smooth_look_pitch

	var arm_amp: float = lerpf(0.36, 0.84, r) * m
	var elbow_base: float = lerpf(0.14, 0.96, r) * m + 0.10 * (1.0 - m)
	var sh_l_rot := Vector3(sin(_gait_phase + PI) * arm_amp, 0.0, 0.04 + 0.08 * r * m)
	var fa_l_x: float = elbow_base + maxf(0.0, sin(_gait_phase + PI)) * lerpf(0.18, 0.35, r) * m

	var sh_r_rot := Vector3.ZERO
	var fa_r_x: float = 0.0
	if carrying_right_shoulder:
		sh_r_rot = Vector3(0.46 + sin(_gait_phase) * 0.05 * m, 0.0, -0.10)
		fa_r_x = 1.28 + cos(_gait_phase) * 0.04 * m
	elif holding_cira_lamp:
		if cira_covered:
			# Shielding the brass çira lamp close beneath her shawl/êlek while crouching subtly
			pelvis_y -= 0.06
			torso_rot.x -= 0.14
			sh_r_rot = Vector3(0.28, 0.0, 0.22)
			fa_r_x = 1.38
		else:
			# Holding the glowing çira oil lamp forward to light the Zagros goat trail
			sh_r_rot = Vector3(0.56 + sin(_gait_phase) * 0.06 * m, 0.0, -0.06)
			fa_r_x = 0.72 + cos(_gait_phase) * 0.05 * m
	else:
		sh_r_rot = Vector3(sin(_gait_phase) * arm_amp, 0.0, -(0.04 + 0.08 * r * m))
		fa_r_x = elbow_base + maxf(0.0, sin(_gait_phase)) * lerpf(0.18, 0.35, r) * m

	# Walking arm in arm: Avîn braces and carries weight with her left arm wrapped firmly
	# around the companion's back, while the companion leans heavily into Avîn's shoulder
	# with a shorter, limping stride. Smoothly blends in/out when taking or releasing hold.
	var step_bob: float = sin(_gait_phase * 2.0) * 0.04 * m
	if _smooth_support > 0.005:
		var sp: float = _smooth_support
		pelvis_y -= (0.032 + maxf(0.0, sin(_gait_phase)) * 0.02 * m) * sp
		sh_l_rot = sh_l_rot.lerp(Vector3(0.16, 0.56, -1.16 + step_bob), sp)
		fa_l_x = lerpf(fa_l_x, 1.28, sp)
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
		sh_l_rot = sh_l_rot.lerp(Vector3(0.24 + sin(_gait_phase + PI) * 0.14 * m, 0.0, -0.14), ln)
		fa_l_x = lerpf(fa_l_x, 0.42, ln)
		torso_rot.z -= (0.21 + sin(_gait_phase) * 0.04 * m) * ln
		torso_rot.x -= 0.16 * ln
		head_rot.z -= 0.12 * ln
		head_rot.x -= 0.12 * ln
		# Visible stoop & heavy breath heave through a slow, laboured stretch mid-climb.
		if _smooth_breath_pause > 0.01:
			var bp: float = _smooth_breath_pause * ln
			var heave: float = sin(_idle_time * 3.1) * 0.045 * bp
			pelvis_y -= 0.042 * bp
			torso_rot.x -= 0.24 * bp - heave
			head_rot.x -= 0.16 * bp + heave * 0.8

	# Child holding tightly onto the dress/hem of the woman walking right ahead;
	# smoothly lowers their arm back to their side when holding_hem_side returns to 0.
	var hem_w: float = maxf(_smooth_hem_l, _smooth_hem_r)
	if hem_w > 0.005:
		var reach_bob: float = sin(_gait_phase) * 0.05 * m
		torso_rot.x -= 0.10 * hem_w
		head_rot.x += 0.08 * hem_w
		if _smooth_hem_r > 0.005:
			sh_r_rot = sh_r_rot.lerp(Vector3(0.88 + reach_bob, -0.20, -0.08), _smooth_hem_r)
			fa_r_x = lerpf(fa_r_x, 0.34, _smooth_hem_r)
			head_rot.y -= 0.12 * _smooth_hem_r
		if _smooth_hem_l > 0.005:
			sh_l_rot = sh_l_rot.lerp(Vector3(0.88 + reach_bob, 0.20, 0.08), _smooth_hem_l)
			fa_l_x = lerpf(fa_l_x, 0.34, _smooth_hem_l)
			head_rot.y += 0.12 * _smooth_hem_l

	# Exposed-pass crouch: deep hiding crouch against stones when idle, hunched crouch-scurry when moving.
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
		torso_rot.x -= lerpf(0.66, 0.52, m) * cr
		head_rot.x += lerpf(0.28, 0.24, m) * cr
		if not supporting_left and not leaning_on_right:
			sh_l_rot.x = sh_l_rot.x * lerpf(1.0, 0.45, cr) + lerpf(0.52, 0.28, m) * cr
			sh_l_rot.z = lerpf(sh_l_rot.z, -0.16, cr * (1.0 - m * 0.5))
			fa_l_x += lerpf(1.18, 0.72, m) * cr
			if not carrying_right_shoulder and not holding_cira_lamp:
				sh_r_rot.x = sh_r_rot.x * lerpf(1.0, 0.45, cr) + lerpf(0.48, 0.28, m) * cr
				sh_r_rot.z = lerpf(sh_r_rot.z, 0.16, cr * (1.0 - m * 0.5))
				fa_r_x += lerpf(1.14, 0.72, m) * cr
		skirt_f_rot.x += lerpf(0.62, 0.36, m) * cr
		skirt_b_rot.x -= lerpf(0.30, 0.16, m) * cr

	var wind_flutter: float = sin(_idle_time * 3.6) * 0.06 + sin(_idle_time * 6.2) * 0.03
	var trail_back: float = -lerpf(0.16, 0.68, r) * m
	# The long sleeve tails (feqiyane) hang from the wrist with gravity: undo the pitch the
	# torso, shoulder and elbow add, so a raised or bent forearm (the çira lamp held out
	# or tucked against the chest) no longer swings the cloth out level with it.
	var hang_l: float = -(pelvis_rot.x + torso_rot.x + sh_l_rot.x + fa_l_x)
	var hang_r: float = -(pelvis_rot.x + torso_rot.x + sh_r_rot.x + fa_r_x)
	var feq_l_x: float = hang_l + trail_back + wind_flutter - maxf(0.0, sin(_gait_phase + PI)) * 0.18 * m
	var feq_r_x: float = hang_r + trail_back - wind_flutter - maxf(0.0, sin(_gait_phase)) * 0.18 * m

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
	if _pelvis != null:
		_pelvis.position.y = pelvis_y
		_pelvis.rotation = pelvis_rot
	if _hip_l != null:
		_hip_l.rotation.x = hip_l_x
	if _knee_l != null:
		_knee_l.rotation.x = knee_l_x
	if _hip_r != null:
		_hip_r.rotation.x = hip_r_x
	if _knee_r != null:
		_knee_r.rotation.x = knee_r_x
	if _skirt_front != null:
		_skirt_front.rotation = skirt_f_rot
	if _skirt_back != null:
		_skirt_back.rotation = skirt_b_rot
	if _torso != null:
		_torso.rotation = torso_rot
	if _head != null:
		_head.rotation = head_rot
	if _shoulder_l != null:
		_shoulder_l.rotation = sh_l_rot
	if _forearm_l != null:
		_forearm_l.rotation.x = fa_l_x
	if _shoulder_r != null:
		_shoulder_r.rotation = sh_r_rot
	if _forearm_r != null:
		_forearm_r.rotation.x = fa_r_x
	if _feqiyane_l != null:
		_feqiyane_l.rotation.x = feq_l_x
		if supporting_left:
			_hang_plumb(_feqiyane_l, wind_flutter)
	if _feqiyane_r != null:
		_feqiyane_r.rotation.x = feq_r_x
		if leaning_on_right:
			_hang_plumb(_feqiyane_r, -wind_flutter)


## With the arm held out sideways (around someone's back or across their shoulders),
## a sleeve tail turned only about x would stick out along the arm: hang it straight
## down from the wrist instead, upright in the body's frame.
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
	var sway: float = sin((t * 6.0) + hold_t * 2.2)

	match action_name:
		"kneel_water":
			# Graceful half-kneel beside the mountain river + gentle water scooping with cupped hands
			var w: float = _smooth_bell(t, 0.28, 0.74)
			var scoop_wave: float = sin(hold_t * 2.3 + maxf(0.0, t - 0.26) * 11.0)
			var dip: float = clampf(0.5 + 0.5 * scoop_wave, 0.0, 1.0)
			return {
				"weight": w,
				"pelvis_dy": -0.34,
				"pelvis_rot": Vector3(0.0, 0.08, 0.0),
				"hip_l_x": 1.12,
				"knee_l_x": -1.24,
				"hip_r_x": 0.16,
				"knee_r_x": -1.58,
				"skirt_f": Vector3(0.56, 0.0, 0.02),
				"skirt_b": Vector3(-0.36, 0.0, 0.0),
				"torso": Vector3(-0.48 - dip * 0.14, 0.04, 0.0),
				"head": Vector3(-0.20 + (1.0 - dip) * 0.14, sin(hold_t * 0.9) * 0.06, 0.0),
				"sh_l": Vector3(lerpf(0.58, 0.96, dip), 0.0, -0.16),
				"fa_l_x": lerpf(1.22, 0.28, dip),
				"sh_r": Vector3(lerpf(0.58, 0.96, dip), 0.0, 0.16),
				"fa_r_x": lerpf(1.22, 0.28, dip),
				"feq_l_x": 0.26,
				"feq_r_x": 0.26,
			}

		"pickup_heavy":
			# Deep two-handed crouch to lift the heavy kelim or bundle of dry beru firewood
			var w: float = _smooth_bell(t, 0.30, 0.72)
			var grasp: float = clampf((t - 0.34) / 0.28, 0.0, 1.0)
			var crouch_depth: float = lerpf(-0.29, -0.14, grasp)
			return {
				"weight": w,
				"pelvis_dy": crouch_depth,
				"pelvis_rot": Vector3(0.0, -0.04, 0.0),
				"hip_l_x": lerpf(0.84, 0.42, grasp),
				"knee_l_x": lerpf(-1.38, -0.72, grasp),
				"hip_r_x": lerpf(0.68, 0.34, grasp),
				"knee_r_x": lerpf(-1.26, -0.62, grasp),
				"skirt_f": Vector3(0.44, 0.0, 0.0),
				"skirt_b": Vector3(-0.28, 0.0, 0.0),
				"torso": Vector3(lerpf(-0.80, -0.34, grasp), 0.0, 0.0),
				"head": Vector3(lerpf(-0.24, 0.08, grasp), 0.0, 0.0),
				"sh_l": Vector3(lerpf(0.82, 0.56, grasp), 0.0, -0.14),
				"fa_l_x": lerpf(0.28, 1.18, grasp),
				"sh_r": Vector3(lerpf(0.82, 0.52, grasp), 0.0, 0.14),
				"fa_r_x": lerpf(0.28, 1.24, grasp),
				"feq_l_x": 0.22,
				"feq_r_x": 0.22,
			}

		"pickup_gentle":
			# Tender single-handed stoop to lift Father's vintage photograph and tuck it to her chest
			var w: float = _smooth_bell(t, 0.28, 0.76)
			var tuck: float = clampf((t - 0.40) / 0.30, 0.0, 1.0)
			return {
				"weight": w,
				"pelvis_dy": lerpf(-0.22, -0.06, tuck),
				"pelvis_rot": Vector3(0.0, 0.12 * (1.0 - tuck), 0.0),
				"hip_l_x": lerpf(0.64, 0.18, tuck),
				"knee_l_x": lerpf(-1.05, -0.32, tuck),
				"hip_r_x": lerpf(0.42, 0.12, tuck),
				"knee_r_x": lerpf(-0.88, -0.24, tuck),
				"skirt_f": Vector3(lerpf(0.34, 0.10, tuck), 0.0, 0.0),
				"skirt_b": Vector3(lerpf(-0.20, -0.05, tuck), 0.0, 0.0),
				"torso": Vector3(lerpf(-0.68, -0.14, tuck), lerpf(-0.14, 0.0, tuck), 0.0),
				"head": Vector3(lerpf(-0.22, -0.12, tuck), 0.0, 0.0),
				"sh_l": Vector3(lerpf(-0.14, 0.12, tuck), 0.0, 0.12),
				"fa_l_x": lerpf(0.22, 0.45, tuck),
				"sh_r": Vector3(lerpf(0.84, 0.36, tuck), 0.0, lerpf(0.08, 0.26, tuck)),
				"fa_r_x": lerpf(0.22, 1.48, tuck),
				"feq_l_x": 0.16,
				"feq_r_x": 0.24,
			}

		"tend_fire":
			# Kneel-crouch beside the fire ring to lay oak branches gently onto Xaltika Sirin's embers
			var w: float = _smooth_bell(t, 0.28, 0.74)
			var warm_phase: float = clampf((t - 0.46) / 0.28, 0.0, 1.0)
			return {
				"weight": w,
				"pelvis_dy": -0.26,
				"pelvis_rot": Vector3(0.0, 0.0, 0.0),
				"hip_l_x": 0.92,
				"knee_l_x": -1.32,
				"hip_r_x": 0.46,
				"knee_r_x": -1.38,
				"skirt_f": Vector3(0.48, 0.0, 0.0),
				"skirt_b": Vector3(-0.30, 0.0, 0.0),
				"torso": Vector3(lerpf(-0.66, -0.40, warm_phase), 0.0, 0.0),
				"head": Vector3(lerpf(-0.18, 0.04, warm_phase), 0.0, 0.0),
				"sh_l": Vector3(lerpf(0.86, 0.56, warm_phase), 0.0, -0.12),
				"fa_l_x": lerpf(0.32, 0.92, warm_phase),
				"sh_r": Vector3(lerpf(0.86, 0.56, warm_phase), 0.0, 0.12),
				"fa_r_x": lerpf(0.32, 0.92, warm_phase),
				"feq_l_x": 0.22,
				"feq_r_x": 0.22,
			}

		"offer_warmth":
			# Warm respectful crouch & two-handed offering of warm nane tiri bread to seated Daye
			var w: float = _smooth_bell(t, 0.26, 0.76)
			return {
				"weight": w,
				"pelvis_dy": -0.22,
				"pelvis_rot": Vector3(0.0, 0.0, 0.0),
				"hip_l_x": 0.78,
				"knee_l_x": -1.12,
				"hip_r_x": 0.44,
				"knee_r_x": -1.16,
				"skirt_f": Vector3(0.42, 0.0, 0.0),
				"skirt_b": Vector3(-0.24, 0.0, 0.0),
				"torso": Vector3(-0.36 + sway * 0.025, 0.0, 0.0),
				"head": Vector3(0.10 + sway * 0.03, 0.0, 0.0),
				"sh_l": Vector3(0.62 + sway * 0.03, 0.0, -0.16),
				"fa_l_x": 0.78,
				"sh_r": Vector3(0.62 + sway * 0.03, 0.0, 0.16),
				"fa_r_x": 0.78,
				"feq_l_x": 0.16,
				"feq_r_x": 0.16,
			}

		"inspect_low":
			# Quiet reflective pause crouching slightly over the family doorstep items
			var w: float = _smooth_bell(t, 0.30, 0.76)
			return {
				"weight": w,
				"pelvis_dy": -0.16,
				"pelvis_rot": Vector3(0.0, 0.06, 0.0),
				"hip_l_x": 0.56,
				"knee_l_x": -0.86,
				"hip_r_x": 0.36,
				"knee_r_x": -0.78,
				"skirt_f": Vector3(0.28, 0.0, 0.0),
				"skirt_b": Vector3(-0.16, 0.0, 0.0),
				"torso": Vector3(-0.42 + sway * 0.02, 0.0, 0.0),
				"head": Vector3(-0.22 + sway * 0.025, sin(hold_t * 0.85) * 0.12, 0.0),
				"sh_l": Vector3(0.24, 0.0, 0.06),
				"fa_l_x": 0.48,
				"sh_r": Vector3(0.32, 0.0, -0.06),
				"fa_r_x": 0.52,
				"feq_l_x": 0.14,
				"feq_r_x": 0.14,
			}

		"kneel_listen":
			# Attentive gentle crouch beside seated Daye during conversation
			var w: float = _smooth_bell(t, 0.28, 0.76)
			return {
				"weight": w,
				"pelvis_dy": -0.24,
				"pelvis_rot": Vector3(0.0, 0.05, 0.0),
				"hip_l_x": 0.84,
				"knee_l_x": -1.16,
				"hip_r_x": 0.42,
				"knee_r_x": -1.24,
				"skirt_f": Vector3(0.44, 0.0, 0.0),
				"skirt_b": Vector3(-0.26, 0.0, 0.0),
				"torso": Vector3(-0.22 + sway * 0.02, 0.0, 0.0),
				"head": Vector3(0.06 + sin(hold_t * 1.4) * 0.04, 0.0, 0.0),
				"sh_l": Vector3(0.22, 0.0, -0.08),
				"fa_l_x": 0.72,
				"sh_r": Vector3(0.26, 0.0, 0.08),
				"fa_r_x": 0.76,
				"feq_l_x": 0.14,
				"feq_r_x": 0.14,
			}

		"sit_beside":
			# Seated quietly on the ground beside Dayê under the shelter, knees tucked beneath her
			# dress, hands resting in her lap as afternoon fades into evening.
			var w: float = _smooth_bell(t, 0.36, 0.68)
			var calm_breath: float = sin(hold_t * 1.35)
			return {
				"weight": w,
				"pelvis_dy": -0.47,
				"pelvis_rot": Vector3(0.04, 0.0, 0.0),
				"hip_l_x": 1.38,
				"knee_l_x": -1.68,
				"hip_r_x": 1.24,
				"knee_r_x": -1.52,
				"skirt_f": Vector3(0.92, 0.0, 0.0),
				"skirt_b": Vector3(-0.34, 0.0, 0.0),
				"torso": Vector3(-0.08 + calm_breath * 0.02, -0.06, 0.04),
				"head": Vector3(0.02 + calm_breath * 0.025, -0.18 + sin(hold_t * 0.42) * 0.07, 0.03),
				"sh_l": Vector3(0.26, 0.12, -0.06),
				"fa_l_x": 0.88,
				"sh_r": Vector3(0.30, -0.14, 0.06),
				"fa_r_x": 0.94,
				"feq_l_x": 0.18,
				"feq_r_x": 0.18,
			}

		"greet_talk":
			# Warm respectful greeting nod and gentle hand-to-heart / open gesture
			var w: float = _smooth_bell(t, 0.26, 0.72)
			return {
				"weight": w,
				"pelvis_dy": -0.02,
				"pelvis_rot": Vector3.ZERO,
				"hip_l_x": 0.04,
				"knee_l_x": -0.08,
				"hip_r_x": 0.02,
				"knee_r_x": -0.06,
				"skirt_f": Vector3(0.04, 0.0, 0.0),
				"skirt_b": Vector3(-0.04, 0.0, 0.0),
				"torso": Vector3(-0.10, 0.0, 0.0),
				"head": Vector3(-0.14 * sin(t * PI), 0.0, 0.0),
				"sh_l": Vector3(0.14, 0.0, 0.06),
				"fa_l_x": 0.38,
				"sh_r": Vector3(0.38, 0.0, 0.18),
				"fa_r_x": 1.08,
				"feq_l_x": 0.05,
				"feq_r_x": 0.10,
			}

		"help_up":
			# Crouch beside someone sitting on the ground at her left, both hands reaching
			# down under their arm, then straighten up slowly, taking their weight.
			var w: float = _smooth_bell(t, 0.26, 0.62)
			var lift: float = clampf((t - 0.45) / 0.35, 0.0, 1.0)
			return {
				"weight": w,
				"pelvis_dy": lerpf(-0.30, -0.10, lift),
				"pelvis_rot": Vector3(0.0, 0.10, 0.0),
				"hip_l_x": lerpf(0.86, 0.30, lift),
				"knee_l_x": lerpf(-1.36, -0.50, lift),
				"hip_r_x": lerpf(0.50, 0.18, lift),
				"knee_r_x": lerpf(-1.26, -0.44, lift),
				"skirt_f": Vector3(lerpf(0.44, 0.16, lift), 0.0, 0.0),
				"skirt_b": Vector3(lerpf(-0.28, -0.10, lift), 0.0, 0.0),
				"torso": Vector3(lerpf(-0.52, -0.18, lift), 0.10, lerpf(0.16, 0.06, lift)),
				"head": Vector3(lerpf(-0.18, 0.0, lift), 0.22, 0.0),
				"sh_l": Vector3(lerpf(0.42, 0.10, lift), 0.20, lerpf(-0.62, -0.90, lift)),
				"fa_l_x": lerpf(0.40, 0.95, lift),
				"sh_r": Vector3(lerpf(0.86, 0.50, lift), 0.0, -0.34),
				"fa_r_x": lerpf(0.42, 0.90, lift),
				"feq_l_x": 0.20,
				"feq_r_x": 0.20,
			}

		"rest_low":
			# Sinks slowly into the crouch rise_supported starts from, the right arm still
			# across Avîn's shoulders; her back heaves while she holds it.
			var w: float = _smooth_bell(t, 0.5, 0.78)
			var heave: float = sin(hold_t * 2.4) * 0.035
			return {
				"weight": w,
				"pelvis_dy": -0.44,
				"pelvis_rot": Vector3.ZERO,
				"hip_l_x": 1.30,
				"knee_l_x": -1.80,
				"hip_r_x": 1.10,
				"knee_r_x": -1.70,
				"skirt_f": Vector3(0.62, 0.0, 0.0),
				"skirt_b": Vector3(-0.34, 0.0, 0.0),
				"torso": Vector3(-0.62 + heave, 0.0, -0.10),
				"head": Vector3(-0.10 - heave * 1.5, 0.0, 0.0),
				"sh_l": Vector3(0.55, 0.0, 0.0),
				"fa_l_x": 0.50,
				"sh_r": Vector3(0.0, -0.36, 1.30),
				"fa_r_x": 0.55,
				"feq_l_x": -0.6,
				"feq_r_x": -0.6,
			}

		"duck_low":
			# Down on the heels, head in, both arms drawn in against the chest (the çira
			# under the shawl).
			var w: float = _smooth_bell(t, 0.40, 0.80)
			var tremble: float = sin(hold_t * 9.0) * 0.008
			return {
				"weight": w,
				"pelvis_dy": -0.46,
				"pelvis_rot": Vector3.ZERO,
				"hip_l_x": 1.36,
				"knee_l_x": -1.90,
				"hip_r_x": 1.20,
				"knee_r_x": -1.84,
				"skirt_f": Vector3(0.66, 0.0, 0.0),
				"skirt_b": Vector3(-0.36, 0.0, 0.0),
				"torso": Vector3(-0.70 + tremble, 0.0, 0.0),
				"head": Vector3(-0.30, 0.0, 0.0),
				"sh_l": Vector3(0.28, 0.0, -0.22),
				"fa_l_x": 1.38,
				"sh_r": Vector3(0.28, 0.0, 0.22),
				"fa_r_x": 1.38,
				"feq_l_x": -0.8,
				"feq_r_x": -0.8,
			}

		"rise_supported":
			# Getting up off the ground with help: from a deep crouch to standing.
			var u: float = clampf(t, 0.0, 1.0)
			var w: float = 1.0 - u * u * (3.0 - 2.0 * u)
			return {
				"weight": w,
				"pelvis_dy": -0.44,
				"pelvis_rot": Vector3.ZERO,
				"hip_l_x": 1.30,
				"knee_l_x": -1.80,
				"hip_r_x": 1.10,
				"knee_r_x": -1.70,
				"skirt_f": Vector3(0.62, 0.0, 0.0),
				"skirt_b": Vector3(-0.34, 0.0, 0.0),
				"torso": Vector3(-0.62, 0.0, -0.10),
				"head": Vector3(-0.10, 0.0, 0.0),
				"sh_l": Vector3(0.55, 0.0, 0.0),
				"fa_l_x": 0.50,
				"sh_r": Vector3(0.0, -0.36, 1.30),
				"fa_r_x": 0.55,
				"feq_l_x": -0.6,
				"feq_r_x": -0.6,
			}

		"step_up":
			# Stepping up onto a limestone ledge: high right-knee lift, forward lean, then push up.
			var w: float = _smooth_bell(t, 0.35, 0.72)
			var shift: float = clampf((t - 0.30) / 0.45, 0.0, 1.0)
			return {
				"weight": w,
				"pelvis_dy": lerpf(-0.06, 0.06, shift),
				"pelvis_rot": Vector3(0.0, -0.06, 0.04),
				"hip_l_x": lerpf(-0.18, 0.52, shift),
				"knee_l_x": lerpf(-0.22, -0.82, shift),
				"hip_r_x": lerpf(1.08, 0.25, shift),
				"knee_r_x": lerpf(-1.42, -0.28, shift),
				"skirt_f": Vector3(0.45, 0.0, 0.0),
				"skirt_b": Vector3(-0.20, 0.0, 0.0),
				"torso": Vector3(lerpf(-0.28, -0.10, shift), 0.0, 0.0),
				"head": Vector3(-0.14, 0.0, 0.0),
				"sh_l": Vector3(0.32, 0.0, -0.12),
				"fa_l_x": 0.48,
				"sh_r": Vector3(0.18, 0.0, 0.10),
				"fa_r_x": 0.35,
				"feq_l_x": -0.18,
				"feq_r_x": -0.14,
			}

		"pull_up_step":
			# From atop the rock slab: slowly bend knees, extend arm down and wait for Dayê's grip,
			# then brace with visible effort and pull her inch by inch onto the ledge.
			var w: float = _smooth_bell(t, 0.24, 0.86)
			var pull: float = clampf((t - 0.36) / 0.50, 0.0, 1.0)
			pull = pull * pull * (3.0 - 2.0 * pull)
			var strain: float = sin(t * 34.0) * 0.014 * sin(pull * PI)
			return {
				"weight": w,
				"pelvis_dy": lerpf(-0.18, -0.03, pull),
				"pelvis_rot": Vector3(0.0, lerpf(-0.18, 0.10, pull), 0.0),
				"hip_l_x": lerpf(0.50, 0.18, pull),
				"knee_l_x": lerpf(-0.74, -0.24, pull),
				"hip_r_x": lerpf(0.38, 0.12, pull),
				"knee_r_x": lerpf(-0.62, -0.18, pull),
				"skirt_f": Vector3(lerpf(0.36, 0.14, pull), 0.0, 0.0),
				"skirt_b": Vector3(-0.18, 0.0, 0.0),
				"torso": Vector3(lerpf(-0.50, 0.08, pull) + strain, lerpf(-0.16, 0.10, pull), 0.0),
				"head": Vector3(lerpf(-0.26, -0.06, pull), 0.0, 0.0),
				"sh_l": Vector3(lerpf(1.16, 0.36, pull), 0.0, -0.16),
				"fa_l_x": lerpf(0.34, 1.15, pull),
				"sh_r": Vector3(lerpf(0.84, 0.28, pull), 0.0, 0.14),
				"fa_r_x": lerpf(0.32, 0.88, pull),
				"feq_l_x": lerpf(-0.48, 0.15, pull),
				"feq_r_x": lerpf(-0.34, 0.10, pull),
			}

		"climb_step_supported":
			# Dayê climbing arduously onto the rock slab with Avîn's hand: reaches up slowly,
			# lifts her heavy leg onto the stone, hesitates under the weight, then pulls up.
			var w: float = _smooth_bell(t, 0.20, 0.88)
			var climb: float = clampf((t - 0.32) / 0.56, 0.0, 1.0)
			climb = climb * climb * (3.0 - 2.0 * climb)
			var effort: float = sin(t * 30.0) * 0.018 * sin(climb * PI)
			return {
				"weight": w,
				"pelvis_dy": lerpf(-0.22, 0.03, climb),
				"pelvis_rot": Vector3(0.0, 0.06, lerpf(-0.06, 0.03, climb)),
				"hip_l_x": lerpf(0.08, 0.72, climb),
				"knee_l_x": lerpf(-0.18, -1.10, climb),
				"hip_r_x": lerpf(1.22, 0.22, climb),
				"knee_r_x": lerpf(-1.58, -0.26, climb),
				"skirt_f": Vector3(lerpf(0.58, 0.22, climb), 0.0, 0.0),
				"skirt_b": Vector3(-0.26, 0.0, 0.0),
				"torso": Vector3(lerpf(-0.58, -0.18, climb) + effort, 0.0, -0.08),
				"head": Vector3(lerpf(0.14, -0.08, climb), 0.0, 0.0),
				"sh_l": Vector3(0.40, 0.0, -0.20),
				"fa_l_x": 0.68,
				"sh_r": Vector3(lerpf(1.22, 0.52, climb), -0.18, 0.24),
				"fa_r_x": lerpf(0.38, 0.92, climb),
				"feq_l_x": -0.38,
				"feq_r_x": -0.38,
			}

		_:
			return {"weight": 0.0}


func update_npc_idle(delta: float) -> void:
	_idle_time += delta
	var breath: float = sin(_idle_time * 1.75)

	var react_wave: float = 0.0
	if _npc_react_duration > 0.0:
		_npc_react_time += delta
		var rt: float = clampf(_npc_react_time / _npc_react_duration, 0.0, 1.0)
		react_wave = sin(rt * PI)
		if rt >= 1.0:
			_npc_react_duration = 0.0

	if _torso != null:
		match npc_idle_style:
			"daye":
				_torso.rotation.x = breath * 0.022 - react_wave * 0.10
				_torso.rotation.z = sin(_idle_time * 0.6) * 0.015
			"sirin":
				_torso.rotation.x = -0.06 + sin(_idle_time * 1.6) * 0.035 - react_wave * 0.12
				_torso.rotation.y = sin(_idle_time * 0.85) * 0.06
			"rostem":
				_torso.rotation.x = breath * 0.016 - react_wave * 0.07
				_torso.rotation.y = sin(_idle_time * 0.42) * 0.05
			"hesen":
				_torso.rotation.x = -0.04 + sin(_idle_time * 1.15) * 0.032 - react_wave * 0.09
				_torso.rotation.z = sin(_idle_time * 0.72) * 0.028
			_:
				_torso.rotation.x = breath * 0.018

	if npc_idle_style == "sirin":
		if _shoulder_l != null:
			_shoulder_l.rotation.x = sin(_idle_time * 2.1) * 0.08 + react_wave * 0.34
		if _shoulder_r != null:
			_shoulder_r.rotation.x = cos(_idle_time * 2.1) * 0.08 + react_wave * 0.38
		if _forearm_r != null:
			_forearm_r.rotation.x = 0.28 + react_wave * 0.55
	elif npc_idle_style == "daye":
		if _shoulder_r != null:
			_shoulder_r.rotation.x = react_wave * 0.42
		if _forearm_r != null:
			_forearm_r.rotation.x = 0.25 + react_wave * 0.65
	elif npc_idle_style == "rostem":
		if _shoulder_r != null:
			_shoulder_r.rotation.x = react_wave * 0.26
		if _forearm_r != null:
			_forearm_r.rotation.x = 0.22 + react_wave * 0.48
	elif npc_idle_style == "hesen":
		if _shoulder_r != null:
			_shoulder_r.rotation.x = sin(_idle_time * 1.15) * 0.05 + react_wave * 0.36
		if _forearm_r != null:
			_forearm_r.rotation.x = 0.20 + react_wave * 0.56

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
		_head.rotation.x = breath * 0.016 - react_wave * 0.14
