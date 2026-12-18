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


func _on_pixel_style_changed(mode: int) -> void:
	if _outline_mat != null:
		_outline_mat.set_shader_parameter("art_rows", CozyStyleOverlay.get_art_rows(mode))


func _exit_tree() -> void:
	if GameState.pixel_style_changed.is_connected(_on_pixel_style_changed):
		GameState.pixel_style_changed.disconnect(_on_pixel_style_changed)


func set_target(node: Node3D) -> void:
	_target = node
	_cinematic_pan = false
	_custom_pan = false
	if _target != null:
		global_position = _target.global_position + follow_offset
		_current_look = _target.global_position + look_offset
		camera.look_at(_current_look, Vector3.UP)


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
		return
	if _target == null:
		return
	var offset: Vector3 = _pan_offset_target if _cinematic_pan else follow_offset
	var look_off: Vector3 = _pan_look_target if _cinematic_pan else look_offset
	var damp: float = 1.15 if _cinematic_pan else follow_damping

	var want_shift: float = 1.0 if (GameState.is_dialogue_active and not _cinematic_pan) else 0.0
	_dialogue_t = move_toward(_dialogue_t, want_shift, delta * 1.6)
	var smooth_d: float = smoothstep(0.0, 1.0, _dialogue_t)
	var zoom_scale: float = lerpf(1.0, 1.0 - dialogue_zoom, smooth_d)
	var eff_offset: Vector3 = offset * zoom_scale
	var eff_look: Vector3 = look_off + Vector3(0.0, 0.14 * smooth_d, 0.0)
	var shift: Vector3 = Vector3(offset.x, 0.0, offset.z).normalized() * dialogue_shift * smooth_d * 0.65

	var desired_pos: Vector3 = _target.global_position + eff_offset + shift
	var desired_look: Vector3 = _target.global_position + eff_look + shift
	global_position = global_position.lerp(desired_pos, 1.0 - exp(-damp * delta))
	_current_look = _current_look.lerp(desired_look, 1.0 - exp(-damp * 1.4 * delta))
	camera.look_at(_apply_glance(delta), Vector3.UP)
	if _shake > 0.0:
		_shake = maxf(_shake - _shake_decay * delta, 0.0)
		_shake_t += delta
		camera.h_offset = sin(_shake_t * 53.0) * _shake
		camera.v_offset = cos(_shake_t * 41.0) * _shake * 0.7
