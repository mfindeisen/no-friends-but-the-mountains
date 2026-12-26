extends RefCounted
class_name HumanoidActionPoses

## Pure pose tables for HumanoidAnimator contextual actions (kneeling, picking up,
## offering warmth, helping someone up, ducking, climbing a rock step).


static func smooth_bell(t: float, rise_end: float = 0.30, fall_start: float = 0.72) -> float:
	if t < rise_end:
		var u: float = clampf(t / maxf(rise_end, 0.01), 0.0, 1.0)
		return u * u * (3.0 - 2.0 * u)
	elif t <= fall_start:
		return 1.0
	else:
		var u: float = clampf((1.0 - t) / maxf(1.0 - fall_start, 0.01), 0.0, 1.0)
		return u * u * (3.0 - 2.0 * u)


static func sample(action_name: String, t: float, hold_t: float) -> Dictionary:
	var sway: float = sin((t * 6.0) + hold_t * 2.2)

	match action_name:
		"kneel_water":
			# Graceful half-kneel beside the mountain river + gentle water scooping with cupped hands
			var w: float = smooth_bell(t, 0.28, 0.74)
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
			var w: float = smooth_bell(t, 0.30, 0.72)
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
			var w: float = smooth_bell(t, 0.28, 0.76)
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
			var w: float = smooth_bell(t, 0.28, 0.74)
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
			var w: float = smooth_bell(t, 0.26, 0.76)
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
			var w: float = smooth_bell(t, 0.30, 0.76)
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
			var w: float = smooth_bell(t, 0.28, 0.76)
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
			var w: float = smooth_bell(t, 0.36, 0.68)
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
			var w: float = smooth_bell(t, 0.26, 0.72)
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

		"wave_over":
			# Half up from the crouch, right arm raised, waving the others across
			var w: float = smooth_bell(t, 0.18, 0.80)
			var beat: float = sin(t * TAU * 3.0)
			return {
				"weight": w,
				"pelvis_dy": -0.03,
				"pelvis_rot": Vector3.ZERO,
				"hip_l_x": 0.10,
				"knee_l_x": -0.16,
				"hip_r_x": 0.02,
				"knee_r_x": -0.10,
				"skirt_f": Vector3(0.05, 0.0, 0.0),
				"skirt_b": Vector3(-0.05, 0.0, 0.0),
				"torso": Vector3(-0.06, 0.0, 0.0),
				"head": Vector3(0.04, 0.0, 0.0),
				"sh_l": Vector3(0.22, 0.0, 0.04),
				"fa_l_x": 0.55,
				"sh_r": Vector3(2.35 + beat * 0.16, 0.0, 0.30),
				"fa_r_x": 0.62 + beat * 0.42,
				"feq_l_x": 0.05,
				"feq_r_x": 0.30,
			}

		"help_up":
			# Crouch beside someone sitting on the ground at her left, both hands reaching
			# down under their arm, then straighten up slowly, taking their weight.
			var w: float = smooth_bell(t, 0.26, 0.62)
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
			var w: float = smooth_bell(t, 0.5, 0.78)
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
			var w: float = smooth_bell(t, 0.40, 0.80)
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
			var w: float = smooth_bell(t, 0.35, 0.72)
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
			var w: float = smooth_bell(t, 0.24, 0.86)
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
			var w: float = smooth_bell(t, 0.20, 0.88)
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
