extends Node3D
class_name CameraRig

## Elevated 3/4 cinematic camera (FOV ~38 deg) with smooth damped follow
## and optional sweeping upward cinematic pan at the mountain pass.

const OUTLINE_SHADER: Shader = preload("res://assets/shaders/pixel_outline.gdshader")
const OUTLINE_SHADER_MOBILE: Shader = preload("res://assets/shaders/pixel_outline_mobile.gdshader")

@export var target_path: NodePath
@export var follow_offset: Vector3 = Vector3(8.5, 10.5, 11.5)
@export var look_offset: Vector3 = Vector3(0.0, 1.15, -2.0)
@export var follow_damping: float = 4.2
## While a dialogue box covers the bottom of the screen, the view slides this many
## metres towards the camera so the speakers sit in the visible upper part.
@export var dialogue_shift: float = 3.2
## Fraction to pull the camera closer during dialogue (0.26 = 26% closer).
@export var dialogue_zoom: float = 0.26

@onready var camera: Camera3D = $Camera3D

var _target: Node3D = null
var _cinematic_pan: bool = false
var _custom_pan: bool = false
var _custom_pan_pos: Vector3 = Vector3.ZERO
var _custom_pan_look: Vector3 = Vector3.ZERO
var _custom_pan_damp: float = 1.2
var _pan_offset_target: Vector3 = Vector3(6.5, 13.8, 15.5)
var _pan_look_target: Vector3 = Vector3(0.0, 6.2, -16.0)
var _current_look: Vector3 = Vector3.ZERO
var _dialogue_t: float = 0.0
var _shake: float = 0.0
var _shake_decay: float = 0.0
var _shake_t: float = 0.0
var _outline_mat: ShaderMaterial = null
## Glance: the view tilts up (never sideways, so the controls keep their directions) toward
## something high in the sky, e.g. a flare, for a few seconds, without taking control away.
var _glance_point: Callable = Callable()
var _glance_left: float = 0.0
var _glance_w: float = 0.0
## Most the view may tilt up during a glance: Avîn stays at the bottom of the frame.
const GLANCE_MAX_TILT_DEG: float = 15.0
## See _update_view_zoom: 1 = the art pixel keeps its world size exactly, 0 = never.
const VIEW_ZOOM_EXP: float = 0.7
## The point the camera looks at this frame, and the rows the outline was given.
var _view_look: Vector3 = Vector3.ZERO
var _outline_rows: float = -1.0

## Conversation shot: while a dialogue runs, the camera comes down and in to the people
## talking, so hands and faces read (the story lives in gestures the follow view is too
## far away to show). Set per dialogue node by frame_conversation().
@export var conversation_shots: bool = true
## Characters this close to Avîn (metres, on the ground plane) join the shot; those who
## speak in the node join from farther away.
const CONV_RADIUS: float = 3.6
const CONV_SPEAKER_RADIUS: float = 9.0
const CONV_MAX_PEOPLE: int = 7
## Camera pitch below the horizon and distance from the group's heads.
const CONV_PITCH_DEG: float = 23.0
const CONV_MIN_DIST: float = 5.0
const CONV_MAX_DIST: float = 9.5
## Over-the-shoulder angle: how far the camera turns away from straight behind Avîn.
const CONV_SHOULDER_DEG: float = 42.0
## Heads sit this far above the centre of the frame: the dialogue box covers the bottom.
const CONV_FRAME_LIFT_DEG: float = 5.5
const CONV_DAMPING: float = 2.2
const CONV_IN_TIME: float = 1.3
const CONV_OUT_TIME: float = 1.5
## Name fragments of the chapters' character nodes -> dialogue speaker.
const SPEAKER_KEYS: Dictionary = {
	"daye": "Dayê", "sirin": "Xaltîka Şîrîn", "rostem": "Mam Rostem", "hesen": "Bapîr Hesen",
	"hevi": "Hêvî", "azad": "Azad", "gule": "Dapîr Gulê", "grandmother": "Dapîr Gulê",
}
var _conv_active: bool = false
## This dialogue keeps the follow view as it is (hold_wide): no shot, no dialogue zoom.
var _hold_wide: bool = false
## Target shot (camera position and look point) and the smoothed one actually used.
var _conv_pos: Vector3 = Vector3.ZERO
var _conv_look: Vector3 = Vector3.ZERO
var _cs_look: Vector3 = Vector3.ZERO
var _cs_off: Vector3 = Vector3.ZERO
## 0 = follow view, 1 = conversation shot.
var _conv_w: float = 0.0
## Where the follow view would be (kept up to date during a conversation shot).
var _follow_pos: Vector3 = Vector3.ZERO
## Rig position this script set last frame: a different one was moved from outside (tools
## teleporting the view along with Avîn) and becomes the follow view's new start.
var _last_set_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	_build_outline_pass()
	GameState.pixel_style_changed.connect(_on_pixel_style_changed)
	_on_pixel_style_changed(GameState.pixel_style_mode)
	if target_path != NodePath():
		_target = get_node_or_null(target_path) as Node3D
	if _target != null:
		global_position = _target.global_position + follow_offset
		_current_look = _target.global_position + look_offset
		camera.look_at(_current_look, Vector3.UP)
	_follow_pos = global_position
	_last_set_pos = global_position
	_last_set_pos = global_position


## Full-screen ink outline (assets/shaders/pixel_outline.gdshader) so the 3D houses
## and figures share the hand-drawn edge of the pixel UI. The quad sits just in
## front of the camera; the shader places it over the whole screen itself.
func _build_outline_pass() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat := ShaderMaterial.new()
	var render_method: String = str(RenderingServer.get_current_rendering_method())
	mat.shader = OUTLINE_SHADER if render_method == "forward_plus" else OUTLINE_SHADER_MOBILE
	_outline_mat = mat
	quad.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "PixelOutlinePass"
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	mi.position = Vector3(0.0, 0.0, -1.0)
	camera.add_child(mi)


func _on_pixel_style_changed(_mode: int) -> void:
	_outline_rows = -1.0
	_update_view_zoom()


## How close the view is compared with the usual follow view, for the pixel grid
## (CozyStyleOverlay.view_zoom): the art pixel should keep about its size in the world.
## Not fully (the exponent): close shots may gain a little detail, they just must not
## turn smooth. Also keeps the ink outline on the same grid.
func _update_view_zoom() -> void:
	var d0: float = (follow_offset - look_offset).length()
	var d: float = global_position.distance_to(_view_look)
	var z: float = 1.0
	if _target != null and d0 > 0.01:
		z = clampf(pow(d / d0, VIEW_ZOOM_EXP), 0.0, 1.0)
	CozyStyleOverlay.view_zoom = z
	var rows: float = CozyStyleOverlay.effective_art_rows(GameState.pixel_style_mode)
	if _outline_mat != null and rows != _outline_rows:
		_outline_rows = rows
		_outline_mat.set_shader_parameter("art_rows", rows)


func _exit_tree() -> void:
	CozyStyleOverlay.view_zoom = 1.0
	if GameState.pixel_style_changed.is_connected(_on_pixel_style_changed):
		GameState.pixel_style_changed.disconnect(_on_pixel_style_changed)


func set_target(node: Node3D) -> void:
	_target = node
	_cinematic_pan = false
	_custom_pan = false
	_conv_active = false
	_conv_w = 0.0
	if _target != null:
		global_position = _target.global_position + follow_offset
		_current_look = _target.global_position + look_offset
		camera.look_at(_current_look, Vector3.UP)
	_follow_pos = global_position
	_last_set_pos = global_position


## A short jolt (something heavy crashing down nearby), `strength` in metres of screen
## offset, dying away over `duration` seconds.
func shake(strength: float, duration: float) -> void:
	_shake = strength
	_shake_decay = strength / maxf(duration, 0.05)


func begin_pass_cinematic_pan() -> void:
	_cinematic_pan = true
	_custom_pan = false


func begin_custom_cinematic_pan(world_pos: Vector3, world_look: Vector3, damping: float = 1.15) -> void:
	_custom_pan = true
	_cinematic_pan = false
	_custom_pan_pos = world_pos
	_custom_pan_look = world_look
	_custom_pan_damp = damping


## Tilts the view up toward `point_fn.call()` (a world position, followed while it moves)
## for `hold` seconds, easing in and out. Does nothing during a cinematic pan.
func glance_up(point_fn: Callable, hold: float) -> void:
	_glance_point = point_fn
	_glance_left = hold


func end_cinematic_pan() -> void:
	_cinematic_pan = false
	_custom_pan = false


## Frames the conversation that just started: Avîn, the characters standing or sitting
## near her and, a little farther out, whoever speaks in this node (`speakers`, display
## names as in the dialogue files). Called at the start of every dialogue node; the shot
## holds until the dialogue closes. Does nothing during a cinematic pan or with
## conversation shots off.
func frame_conversation(speakers: PackedStringArray = PackedStringArray()) -> void:
	if not conversation_shots or _target == null or _cinematic_pan or _custom_pan:
		_conv_active = false
		return
	var me: Vector3 = _target.global_position
	var near: Array = []
	var pool: Array = get_tree().get_nodes_in_group("characters")
	pool.append_array(get_tree().get_nodes_in_group("people"))
	for n in pool:
		var c := n as Node3D
		if c == null or not c.is_visible_in_tree() or c.is_in_group("animals"):
			continue
		if c == _target or _target.is_ancestor_of(c):
			continue
		var p: Vector3 = c.global_position
		if absf(p.y - me.y) > 3.0:
			continue
		var flat: float = Vector2(p.x - me.x, p.z - me.z).length()
		var speaks: bool = speakers.has(_speaker_of(c))
		if flat <= CONV_RADIUS or (speaks and flat <= CONV_SPEAKER_RADIUS):
			# Speakers come first: they decide which way the shot looks.
			near.append([flat - (100.0 if speaks else 0.0), c])
	near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var heads: Array[Vector3] = [_head_of(_target)]
	for i in mini(near.size(), CONV_MAX_PEOPLE - 1):
		heads.append(_head_of(near[i][1] as Node3D))
	var was_active: bool = _conv_active
	_compute_conversation_shot(heads)
	if not was_active or _conv_w <= 0.0:
		_cs_look = _conv_look
		_cs_off = _conv_pos - _conv_look


## The current dialogue keeps the follow view unchanged until it closes.
func hold_wide() -> void:
	_hold_wide = true
	_conv_active = false


## Which speaker a character model belongs to, from its own or its parents' node names
## (each chapter names its people: "Daye", "XaltikaSirin", "MamRostemWalking", ...).
static func _speaker_of(c: Node) -> String:
	var n: Node = c
	for _i in 5:
		if n == null:
			break
		var key: String = String(n.name).to_lower()
		for k in SPEAKER_KEYS:
			if key.contains(k):
				return SPEAKER_KEYS[k]
		n = n.get_parent()
	return ""


func _head_of(n: Node3D) -> Vector3:
	return n.global_position + Vector3(0.0, 1.2, 0.0)


func _compute_conversation_shot(heads: Array[Vector3]) -> void:
	var center := Vector3.ZERO
	for h in heads:
		center += h
	center /= float(heads.size())
	var spread: float = 0.0
	for h in heads:
		spread = maxf(spread, Vector2(h.x - center.x, h.z - center.z).length())
	var base_az: float = atan2(follow_offset.z, follow_offset.x)
	var az: float = base_az
	var pitch: float = deg_to_rad(CONV_PITCH_DEG)
	var dist: float = clampf(4.3 + spread * 1.7, CONV_MIN_DIST, CONV_MAX_DIST)
	if heads.size() >= 2:
		# Over Avîn's shoulder onto the others, from a three-quarter angle so she doesn't
		# hide them: behind her as seen from the group, turned to whichever side lies
		# nearer the usual view.
		var others := Vector3.ZERO
		for i in range(1, heads.size()):
			others += heads[i]
		others /= float(heads.size() - 1)
		var back := Vector2(heads[0].x - others.x, heads[0].z - others.z)
		if back.length() > 0.3:
			var behind: float = atan2(back.y, back.x)
			var turn: float = deg_to_rad(CONV_SHOULDER_DEG if heads.size() == 2 else CONV_SHOULDER_DEG * 0.6)
			var a1: float = behind + turn
			var a2: float = behind - turn
			az = a1 if absf(wrapf(a1 - base_az, -PI, PI)) <= absf(wrapf(a2 - base_az, -PI, PI)) else a2
			# Look between Avîn and the others, nearer the others (they face the camera).
			center = heads[0].lerp(others, 0.62)
	else:
		# Avîn alone: the usual direction, just nearer and lower.
		pitch = deg_to_rad(CONV_PITCH_DEG + 6.0)
		dist = CONV_MIN_DIST + 1.2

	# First clear view among a few swings around the chosen side; else come in closer.
	var best_pos := Vector3.ZERO
	var best_blocked: int = 1 << 20
	for scale_d in [1.0, 0.8, 0.62]:
		for swing_deg in [0.0, 18.0, -18.0, 36.0, -36.0, 60.0, -60.0, 90.0, -90.0]:
			var a: float = az + deg_to_rad(swing_deg)
			var dir := Vector3(cos(a) * cos(pitch), sin(pitch), sin(a) * cos(pitch))
			var cam: Vector3 = center + dir * dist * float(scale_d)
			var blocked: int = _blocked_heads(heads, cam)
			if blocked < best_blocked:
				best_blocked = blocked
				best_pos = cam
			if blocked == 0:
				break
		if best_blocked == 0:
			break
	_conv_pos = best_pos
	# Aim a little below the heads so they sit in the upper part of the frame.
	var lift: float = (center - _conv_pos).length() * tan(deg_to_rad(CONV_FRAME_LIFT_DEG))
	_conv_look = center - Vector3(0.0, lift, 0.0)
	_conv_active = true


## How many heads the set (ground, rocks, walls) hides from a camera at `cam`.
func _blocked_heads(heads: Array[Vector3], cam: Vector3) -> int:
	if not is_inside_tree():
		return 0
	var space := get_world_3d().direct_space_state
	# People's own blockers (escorted grandmother, children) don't hide anyone.
	var skip: Array[RID] = []
	for b in get_tree().get_nodes_in_group(NavGrid.DYNAMIC_GROUP):
		if b is CollisionObject3D:
			skip.append((b as CollisionObject3D).get_rid())
	var n: int = 0
	for i in heads.size():
		var h: Vector3 = heads[i]
		var q := PhysicsRayQueryParameters3D.create(h, cam, CollisionLayers.GROUND | CollisionLayers.OBSTACLE, skip)
		q.hit_back_faces = false
		if not space.intersect_ray(q).is_empty():
			n += 1
		elif i > 0 and _avin_hides(cam, h):
			n += 1
	return n


## Whether Avîn's own body stands in the line from `cam` to the head at `h` (over the
## shoulder, she must not cover the one she talks to).
func _avin_hides(cam: Vector3, h: Vector3) -> bool:
	var feet: Vector3 = _target.global_position
	var seg: Vector3 = h - cam
	var len2: float = seg.length_squared()
	if len2 < 0.01:
		return false
	for y in [0.55, 0.95, 1.3]:
		var p: Vector3 = feet + Vector3(0.0, float(y), 0.0)
		var t: float = (p - cam).dot(seg) / len2
		if t <= 0.02 or t >= 0.97:
			continue
		if (cam + seg * t).distance_to(p) < 0.3:
			return true
	return false


## The look point, tilted up toward the glance target in the camera's own vertical plane.
func _apply_glance(delta: float) -> Vector3:
	_glance_left = maxf(_glance_left - delta, 0.0)
	var active: bool = _glance_left > 0.0 and _glance_point.is_valid() and not GameState.is_dialogue_active
	_glance_w = move_toward(_glance_w, 1.0 if active else 0.0, delta / (1.6 if active else 2.2))
	if _glance_w <= 0.0 or not _glance_point.is_valid():
		return _current_look
	var to_look: Vector3 = _current_look - global_position
	var flat := Vector3(to_look.x, 0.0, to_look.z)
	var flat_len: float = flat.length()
	if flat_len < 0.01:
		return _current_look
	var fwd: Vector3 = flat / flat_len
	var base_pitch: float = atan2(to_look.y, flat_len)
	var p: Vector3 = _glance_point.call()
	var to_p: Vector3 = p - global_position
	var along: float = maxf(to_p.dot(fwd), 1.0)
	# Most of the way toward the target's height, no more than the cap above the normal view.
	var want: float = lerpf(base_pitch, atan2(to_p.y, along), 0.6)
	want = clampf(want, base_pitch, base_pitch + deg_to_rad(GLANCE_MAX_TILT_DEG))
	var k: float = _glance_w * _glance_w * (3.0 - 2.0 * _glance_w)
	var pitch: float = lerpf(base_pitch, want, k)
	var dist: float = to_look.length()
	return global_position + fwd * cos(pitch) * dist + Vector3.UP * sin(pitch) * dist


func _process(delta: float) -> void:
	if _custom_pan:
		global_position = global_position.lerp(_custom_pan_pos, 1.0 - exp(-_custom_pan_damp * delta))
		_current_look = _current_look.lerp(_custom_pan_look, 1.0 - exp(-_custom_pan_damp * 1.35 * delta))
		camera.look_at(_current_look, Vector3.UP)
		_follow_pos = global_position
		_last_set_pos = global_position
		_conv_w = 0.0
		_view_look = _current_look
		_update_view_zoom()
		return
	if _target == null:
		return
	if global_position.distance_squared_to(_last_set_pos) > 0.0001:
		_follow_pos = global_position
	if not GameState.is_dialogue_active:
		_conv_active = false
		_hold_wide = false
	var in_conv: bool = _conv_active and not _cinematic_pan
	var offset: Vector3 = _pan_offset_target if _cinematic_pan else follow_offset
	var look_off: Vector3 = _pan_look_target if _cinematic_pan else look_offset
	var damp: float = 1.15 if _cinematic_pan else follow_damping

	# The older dialogue framing (closer, shifted) only when there is no conversation shot.
	var want_shift: float = 1.0 if (GameState.is_dialogue_active and not _cinematic_pan and not in_conv and not _hold_wide and _conv_w <= 0.0) else 0.0
	_dialogue_t = move_toward(_dialogue_t, want_shift, delta * 1.6)
	var smooth_d: float = smoothstep(0.0, 1.0, _dialogue_t)
	var zoom_scale: float = lerpf(1.0, 1.0 - dialogue_zoom, smooth_d)
	var eff_offset: Vector3 = offset * zoom_scale
	var eff_look: Vector3 = look_off + Vector3(0.0, 0.14 * smooth_d, 0.0)
	var shift: Vector3 = Vector3(offset.x, 0.0, offset.z).normalized() * dialogue_shift * smooth_d * 0.65

	var desired_pos: Vector3 = _target.global_position + eff_offset + shift
	var desired_look: Vector3 = _target.global_position + eff_look + shift
	_follow_pos = _follow_pos.lerp(desired_pos, 1.0 - exp(-damp * delta))
	_current_look = _current_look.lerp(desired_look, 1.0 - exp(-damp * 1.4 * delta))

	# Conversation shot: blend in and out by orbiting around the look point (a straight
	# move from the high follow view would sweep through the people), and glide between
	# the shots of consecutive nodes the same way.
	_conv_w = move_toward(_conv_w, 1.0 if in_conv else 0.0, delta / (CONV_IN_TIME if in_conv else CONV_OUT_TIME))
	if _conv_w <= 0.0:
		global_position = _follow_pos
		camera.look_at(_apply_glance(delta), Vector3.UP)
		_view_look = _current_look
	else:
		if in_conv:
			var g: float = 1.0 - exp(-CONV_DAMPING * delta)
			_cs_look = _cs_look.lerp(_conv_look, g)
			_cs_off = _orbit_lerp(_cs_off, _conv_pos - _conv_look, g)
		var k: float = smoothstep(0.0, 1.0, _conv_w)
		var pivot: Vector3 = _current_look.lerp(_cs_look, k)
		global_position = pivot + _orbit_lerp(_follow_pos - _current_look, _cs_off, k)
		camera.look_at(pivot, Vector3.UP)
		_view_look = pivot
	_last_set_pos = global_position
	_update_view_zoom()
	if _shake > 0.0:
		_shake = maxf(_shake - _shake_decay * delta, 0.0)
		_shake_t += delta
		camera.h_offset = sin(_shake_t * 53.0) * _shake
		camera.v_offset = cos(_shake_t * 41.0) * _shake * 0.7


## Interpolates two camera offsets (from the look point) by azimuth, pitch and length, so
## the camera swings around the subject instead of cutting across it.
static func _orbit_lerp(a: Vector3, b: Vector3, t: float) -> Vector3:
	var la: float = a.length()
	var lb: float = b.length()
	if la < 0.001 or lb < 0.001:
		return a.lerp(b, t)
	var az: float = lerp_angle(atan2(a.z, a.x), atan2(b.z, b.x), t)
	var pa: float = asin(clampf(a.y / la, -1.0, 1.0))
	var pb: float = asin(clampf(b.y / lb, -1.0, 1.0))
	var p: float = lerpf(pa, pb, t)
	var l: float = lerpf(la, lb, t)
	return Vector3(cos(az) * cos(p), sin(p), sin(az) * cos(p)) * l
