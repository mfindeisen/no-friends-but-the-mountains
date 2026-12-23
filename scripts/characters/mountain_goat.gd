extends Node3D
class_name MountainGoat

## Ambient Kurdish mountain goat (bizin) grazing along the Zagros limestone goat trail.
## Cycles organically between cropping dry mountain scrub, pausing to chew with subtle
## ear/tail flicks, taking an occasional surefooted step within a tight tether radius,
## and lifting its head warily to watch Avîn and Dayê pass by.

const GOAT_MODEL: PackedScene = preload("res://assets/models/kurdish_mountain_goat.glb")

enum State { GRAZING, CHEWING, ALERT, STEPPING }

## Authentic Kurdish mountain goat coat palettes (coat, belly/muzzle, horn).
const PALETTES: Array[Dictionary] = [
	{"coat": Color("#2E2A29"), "belly": Color("#4C443F"), "horn": Color("#B8A88C")}, # Bizina reş (charcoal black)
	{"coat": Color("#5D493A"), "belly": Color("#C9BDA8"), "horn": Color("#AB9A80")}, # Dark umber & cream
	{"coat": Color("#B6AA94"), "belly": Color("#7A6C5C"), "horn": Color("#8F806C")}, # Shaggy pale dun
	{"coat": Color("#635E58"), "belly": Color("#CFC4B2"), "horn": Color("#A6967E")}, # Weathered grey & buff
]

@export var variant_index: int = 0
@export var body_scale: float = 1.0
@export var coat_seed: int = 1988
@export var tether_radius: float = 0.65

var watch_target: Node3D = null
var ground_at: Callable = Callable()

var _rng := RandomNumberGenerator.new()
var _visual: Node3D = null
var _model: Node3D = null
var _skel: Skeleton3D = null
var _b_body: int = -1
var _b_neck: int = -1
var _b_head: int = -1
var _b_ear_l: int = -1
var _b_ear_r: int = -1
var _b_tail: int = -1
var _b_leg_fl: int = -1
var _b_leg_fr: int = -1
var _b_leg_bl: int = -1
var _b_leg_br: int = -1
var _body_base_pos: Vector3 = Vector3(0.0, 0.56, 0.0)

var _body: Node3D = null
var _neck: Node3D = null
var _head: Node3D = null
var _ear_l: Node3D = null
var _ear_r: Node3D = null
var _tail: Node3D = null
var _leg_fl: Node3D = null
var _leg_fr: Node3D = null
var _leg_bl: Node3D = null
var _leg_br: Node3D = null

var _body_base_y: float = 0.56
var _home_pos: Vector3 = Vector3.ZERO
var _step_target: Vector3 = Vector3.ZERO
var _state: State = State.GRAZING
var _state_timer: float = 4.0
var _alert_cooldown: float = 0.0
var _time: float = 0.0
var _gait_phase: float = 0.0
var _ear_flick_t: float = 0.0
var _next_ear_flick: float = 2.4
var _tail_flick_t: float = 0.0
var _next_tail_flick: float = 3.6

var _smooth_neck_x: float = -1.12
var _smooth_neck_y: float = 0.0
var _smooth_head_x: float = -0.22
var _smooth_head_y: float = 0.0
var _smooth_move: float = 0.0


func _ready() -> void:
	_rng.seed = coat_seed
	_home_pos = global_position
	_time = _rng.randf_range(0.0, 40.0)
	_state = State.GRAZING if (_rng.randf() < 0.72) else State.CHEWING
	_state_timer = _rng.randf_range(2.8, 7.5)
	_next_ear_flick = _rng.randf_range(1.4, 4.2)
	_next_tail_flick = _rng.randf_range(2.2, 6.0)
	if _state == State.CHEWING:
		_smooth_neck_x = -0.14
		_smooth_head_x = 0.05

	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	_model = GOAT_MODEL.instantiate() as Node3D
	_model.scale = Vector3.ONE * body_scale
	_model.add_to_group("characters")
	_model.add_to_group("animals")
	_visual.add_child(_model)

	_apply_coat_palette(_model, PALETTES[absi(variant_index) % PALETTES.size()])
	WorldStyle.stylize_character(_model)

	var shadow: MeshInstance3D = OrganicFX.make_contact_shadow()
	shadow.scale = Vector3(1.15 * body_scale, 1.0, 1.55 * body_scale)
	_visual.add_child(shadow)

	_skel = VillagerLook.find_skeleton(_model)
	if _skel != null:
		_b_body = _skel.find_bone("Body")
		_b_neck = _skel.find_bone("NeckPivot")
		_b_head = _skel.find_bone("HeadPivot")
		_b_ear_l = _skel.find_bone("EarL")
		_b_ear_r = _skel.find_bone("EarR")
		_b_tail = _skel.find_bone("TailPivot")
		_b_leg_fl = _skel.find_bone("LegFL")
		_b_leg_fr = _skel.find_bone("LegFR")
		_b_leg_bl = _skel.find_bone("LegBL")
		_b_leg_br = _skel.find_bone("LegBR")
		if _b_body >= 0:
			_body_base_pos = _skel.get_bone_rest(_b_body).origin
			_body_base_y = _body_base_pos.y
	else:
		_body = _find_node(_model, "Body")
		_neck = _find_node(_model, "NeckPivot")
		_head = _find_node(_model, "HeadPivot")
		_ear_l = _find_node(_model, "EarL")
		_ear_r = _find_node(_model, "EarR")
		_tail = _find_node(_model, "TailPivot")
		_leg_fl = _find_node(_model, "LegFL")
		_leg_fr = _find_node(_model, "LegFR")
		_leg_bl = _find_node(_model, "LegBL")
		_leg_br = _find_node(_model, "LegBR")
		if _body != null:
			_body_base_pos = _body.position
			_body_base_y = _body.position.y

	_snap_to_ground_and_slope(1.0)


func _set_rot(legacy: Node3D, bi: int, euler: Vector3) -> void:
	if _skel != null and bi >= 0:
		_skel.set_bone_pose_rotation(bi, Basis.from_euler(euler, EULER_ORDER_YXZ).get_rotation_quaternion())
	elif legacy != null:
		legacy.rotation = euler


func _find_node(node: Node, target_name: String) -> Node3D:
	if node is Node3D and node.name == target_name:
		return node as Node3D
	for child in node.get_children():
		var found: Node3D = _find_node(child, target_name)
		if found != null:
			return found
	return null


func _apply_coat_palette(node: Node, pal: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for i in mi.mesh.get_surface_count():
				var base_mat := mi.mesh.surface_get_material(i)
				if base_mat != null and base_mat.resource_name == "Mat_CastAtlas":
					var img := Image.create_empty(32, 1, false, Image.FORMAT_RGBA8)
					img.fill(Color(0.0, 0.0, 0.0, 0.0))
					var c0: Color = pal["coat"]
					var c1: Color = pal["belly"]
					var c2: Color = pal["horn"]
					img.set_pixel(0, 0, Color(c0.r, c0.g, c0.b, 1.0))
					img.set_pixel(1, 0, Color(c1.r, c1.g, c1.b, 1.0))
					img.set_pixel(2, 0, Color(c2.r, c2.g, c2.b, 1.0))
					var sm := WorldStyle.get_character_atlas_material().duplicate() as ShaderMaterial
					sm.set_shader_parameter("palette_tex", ImageTexture.create_from_image(img))
					sm.set_shader_parameter("use_palette", true)
					mi.set_surface_override_material(i, sm)
					continue
				var src := mi.get_active_material(i) as StandardMaterial3D
				if src == null:
					continue
				var col: Variant = null
				if src.resource_name.begins_with("Mat_GoatCoat"):
					col = pal["coat"]
				elif src.resource_name.begins_with("Mat_GoatBelly"):
					col = pal["belly"]
				elif src.resource_name.begins_with("Mat_GoatHorn"):
					col = pal["horn"]
				if col != null:
					var dup := src.duplicate() as StandardMaterial3D
					dup.albedo_color = col as Color
					mi.set_surface_override_material(i, dup)
	for child in node.get_children():
		_apply_coat_palette(child, pal)


func _sample_ground_y(wx: float, wz: float) -> float:
	if ground_at.is_valid():
		return float(ground_at.call(wx, wz))
	return global_position.y


func _snap_to_ground_and_slope(blend: float) -> void:
	var gx: float = global_position.x
	var gz: float = global_position.z
	global_position.y = _sample_ground_y(gx, gz)
	if _visual == null:
		return
	var fwd: Vector3 = -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		return
	fwd = fwd.normalized()
	var y_front: float = _sample_ground_y(gx + fwd.x * 0.38, gz + fwd.z * 0.38)
	var y_back: float = _sample_ground_y(gx - fwd.x * 0.38, gz - fwd.z * 0.38)
	var pitch: float = clampf(atan2(y_front - y_back, 0.76), -0.42, 0.42)
	_visual.rotation.x = lerpf(_visual.rotation.x, pitch, blend)


func _process(delta: float) -> void:
	_time += delta
	_state_timer -= delta
	_alert_cooldown = maxf(0.0, _alert_cooldown - delta)

	# Check whether Avîn & Dayê are passing nearby -> lift head warily to watch them.
	var target_dist: float = 999.0
	var target_local_yaw: float = 0.0
	if watch_target != null and is_instance_valid(watch_target):
		var to_t: Vector3 = watch_target.global_position - global_position
		target_dist = Vector2(to_t.x, to_t.z).length()
		var local_dir: Vector3 = global_transform.basis.inverse() * to_t
		target_local_yaw = clampf(atan2(-local_dir.x, -local_dir.z), -0.85, 0.85)

	if _state != State.ALERT and _alert_cooldown <= 0.0 and target_dist < 6.4:
		_state = State.ALERT
		_state_timer = _rng.randf_range(3.6, 5.4)
	elif _state == State.ALERT and (_state_timer <= 0.0 or target_dist > 8.6):
		_state = State.GRAZING
		_state_timer = _rng.randf_range(4.5, 8.5)
		_alert_cooldown = 7.5
	elif _state != State.ALERT and _state_timer <= 0.0:
		_advance_idle_state()

	var speed: float = 0.0
	if _state == State.STEPPING:
		var to_s: Vector3 = _step_target - global_position
		var flat := Vector2(to_s.x, to_s.z)
		var dist: float = flat.length()
		if dist < 0.06:
			_state = State.GRAZING
			_state_timer = _rng.randf_range(5.0, 9.5)
		else:
			var want_yaw: float = atan2(-to_s.x, -to_s.z)
			rotation.y = lerp_angle(rotation.y, want_yaw, clampf(delta * 3.2, 0.0, 1.0))
			speed = 0.44 * body_scale
			var step_len: float = minf(speed * delta, dist)
			global_position.x += (to_s.x / dist) * step_len
			global_position.z += (to_s.z / dist) * step_len
			_snap_to_ground_and_slope(clampf(delta * 6.0, 0.0, 1.0))

	_smooth_move = lerpf(_smooth_move, clampf(speed / 0.45, 0.0, 1.0), clampf(delta * 7.0, 0.0, 1.0))
	if _smooth_move > 0.04:
		_gait_phase += delta * 6.2 * _smooth_move

	# Compute target neck & head posture for the active behavior state.
	var want_neck_x: float = -1.16
	var want_neck_y: float = 0.0
	var want_head_x: float = -0.22
	var want_head_y: float = 0.0

	match _state:
		State.GRAZING:
			# Head down cropping dry mountain thyme & grass tufts with gentle tug/nibble motion
			var nibble: float = sin(_time * 6.8) * 0.055 + sin(_time * 11.4) * 0.022
			var sweep: float = sin(_time * 1.15) * 0.18
			want_neck_x = -1.18 + nibble * 0.45
			want_neck_y = sweep * 0.55
			want_head_x = -0.24 + nibble
			want_head_y = sweep * 0.45
		State.CHEWING:
			# Head lifted softly, chewing slowly and looking around the rocky ledge
			var chew: float = sin(_time * 4.4) * 0.045
			want_neck_x = -0.18 + sin(_time * 0.9) * 0.04
			want_neck_y = sin(_time * 0.55) * 0.28
			want_head_x = 0.04 + chew
			want_head_y = sin(_time * 0.72 + 1.0) * 0.16
		State.ALERT:
			# Upright attentive stance watching Avîn and Dayê pass by
			want_neck_x = 0.08 + sin(_time * 1.8) * 0.015
			want_neck_y = target_local_yaw * 0.58
			want_head_x = -0.05
			want_head_y = target_local_yaw * 0.42
		State.STEPPING:
			# Head mid-low scanning for the next tuft of scrub while stepping
			want_neck_x = -0.58 + sin(_gait_phase * 2.0) * 0.04
			want_neck_y = 0.0
			want_head_x = -0.10
			want_head_y = 0.0

	var neck_rate: float = clampf(delta * (5.2 if _state == State.ALERT else 2.8), 0.0, 1.0)
	_smooth_neck_x = lerpf(_smooth_neck_x, want_neck_x, neck_rate)
	_smooth_neck_y = lerpf(_smooth_neck_y, want_neck_y, neck_rate)
	_smooth_head_x = lerpf(_smooth_head_x, want_head_x, neck_rate)
	_smooth_head_y = lerpf(_smooth_head_y, want_head_y, neck_rate)

	_set_rot(_neck, _b_neck, Vector3(_smooth_neck_x, _smooth_neck_y, 0.0))
	_set_rot(_head, _b_head, Vector3(_smooth_head_x, _smooth_head_y, 0.0))

	# Subtle breathing & slight forward weight shift while grazing low
	var graze_drop: float = clampf(-_smooth_neck_x / 1.2, 0.0, 1.0) * 0.028
	var breath: float = sin(_time * 2.2) * 0.008
	var body_y: float = _body_base_y - graze_drop + breath + absf(sin(_gait_phase)) * 0.016 * _smooth_move
	var body_rot := Vector3(-graze_drop * 1.4, 0.0, sin(_gait_phase) * 0.03 * _smooth_move)
	if _skel != null and _b_body >= 0:
		_skel.set_bone_pose_position(_b_body, Vector3(_body_base_pos.x, body_y, _body_base_pos.z))
		_set_rot(null, _b_body, body_rot)
	elif _body != null:
		_body.position.y = body_y
		_body.rotation = body_rot

	# Diagonal quadrupedal step cycle + subtle braced grazing stance
	var stride: float = 0.34 * _smooth_move
	var brace: float = clampf(-_smooth_neck_x / 1.2, 0.0, 1.0) * (1.0 - _smooth_move) * 0.06
	_set_rot(_leg_fl, _b_leg_fl, Vector3(sin(_gait_phase) * stride + brace, 0.0, 0.0))
	_set_rot(_leg_fr, _b_leg_fr, Vector3(sin(_gait_phase + PI) * stride - brace * 0.65, 0.0, 0.0))
	_set_rot(_leg_bl, _b_leg_bl, Vector3(sin(_gait_phase + PI) * stride, 0.0, 0.0))
	_set_rot(_leg_br, _b_leg_br, Vector3(sin(_gait_phase) * stride, 0.0, 0.0))

	# Periodic ear flicks & alert ear perk
	_next_ear_flick -= delta
	if _next_ear_flick <= 0.0:
		_ear_flick_t = 0.28
		_next_ear_flick = _rng.randf_range(2.2, 5.8)
	var flick: float = 0.0
	if _ear_flick_t > 0.0:
		_ear_flick_t = maxf(0.0, _ear_flick_t - delta)
		flick = sin((_ear_flick_t / 0.28) * PI * 2.0) * 0.28
	var ear_perk: float = 0.22 if _state == State.ALERT else 0.0
	_set_rot(_ear_l, _b_ear_l, Vector3(ear_perk * 0.5, ear_perk, flick))
	_set_rot(_ear_r, _b_ear_r, Vector3(ear_perk * 0.5, -ear_perk, -flick * 0.6))

	# Short upturned tail twitch
	_next_tail_flick -= delta
	if _next_tail_flick <= 0.0:
		_tail_flick_t = 0.36
		_next_tail_flick = _rng.randf_range(3.0, 7.5)
	var tail_wag: float = 0.0
	if _tail_flick_t > 0.0:
		_tail_flick_t = maxf(0.0, _tail_flick_t - delta)
		tail_wag = sin((_tail_flick_t / 0.36) * PI * 3.0) * 0.32
	_set_rot(_tail, _b_tail, Vector3(0.08 if _state == State.ALERT else 0.0, tail_wag, 0.0))


func _advance_idle_state() -> void:
	match _state:
		State.GRAZING:
			var roll: float = _rng.randf()
			if roll < 0.62:
				_state = State.CHEWING
				_state_timer = _rng.randf_range(2.4, 4.6)
			else:
				_pick_nearby_step()
		State.CHEWING:
			if _rng.randf() < 0.78:
				_state = State.GRAZING
				_state_timer = _rng.randf_range(5.2, 9.8)
			else:
				_pick_nearby_step()
		State.STEPPING:
			_state = State.GRAZING
			_state_timer = _rng.randf_range(5.0, 9.0)


func _pick_nearby_step() -> void:
	var ang: float = _rng.randf_range(0.0, TAU)
	var rad: float = _rng.randf_range(0.25, tether_radius)
	_step_target = Vector3(_home_pos.x + cos(ang) * rad, _home_pos.y, _home_pos.z + sin(ang) * rad)
	_state = State.STEPPING
	_state_timer = 3.2
