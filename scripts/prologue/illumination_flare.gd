extends Node3D
class_name IlluminationFlare

## A parachute illumination flare over the valley, fired from somewhere far below.
##
## A dull launch thump, a short silence while the round climbs, then a cold pale light
## ignites high above the gorge, flickers, and sinks slowly on the wind, trailing smoke
## and sparks, before it gutters out and the dusk closes in again. Purely atmosphere: it
## sees no one. Place it where it ignites; it frees itself when done.
##
## One shadowed SpotLight3D aimed straight down (a single shadow map, cheaper than an
## omni light); in the browser build ChapterBase strips its shadow like every other
## light's, and the moving light alone carries the effect.

signal ignited
signal burnt_out

const THUMP_PATH: String = "res://assets/audio/sfx/flare_thump.wav"
const THUMP_DB: float = -8.0

## Seconds from the launch thump to ignition.
@export var ignite_delay: float = 1.4
## Seconds the flare burns once lit (including the fade-out at the end).
@export var burn_time: float = 15.0
@export var fade_time: float = 2.8
@export var light_color: Color = Color("#F4F0D8")
@export var light_energy: float = 7.5
## Height of the lit area's reach below the flare.
@export var light_range: float = 70.0
@export var spot_angle: float = 68.0
## How the flare moves while it burns (m/s): mostly sinking, a little wind.
@export var drift: Vector3 = Vector3(0.45, -1.1, 0.15)

var _light: SpotLight3D = null
var _point: Node3D = null
var _smoke: GPUParticles3D = null
var _sparks: GPUParticles3D = null
var _t: float = 0.0
var _lit: bool = false
var _done: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_play_thump()
	_build_light()
	_build_point()
	_build_trail()
	set_process(true)


func _play_thump() -> void:
	if not ResourceLoader.exists(THUMP_PATH):
		return
	var p := AudioStreamPlayer.new()
	p.name = "LaunchThump"
	p.stream = load(THUMP_PATH) as AudioStream
	p.bus = AudioManager.SFX_BUS
	p.volume_db = THUMP_DB
	p.pitch_scale = _rng.randf_range(0.92, 1.04)
	add_child(p)
	p.play()


func _build_light() -> void:
	_light = SpotLight3D.new()
	_light.name = "FlareLight"
	_light.light_color = light_color
	_light.light_energy = 0.0
	_light.spot_range = light_range
	_light.spot_angle = spot_angle
	_light.spot_angle_attenuation = 0.85
	_light.spot_attenuation = 0.6
	_light.shadow_enabled = true
	_light.shadow_bias = 0.08
	_light.light_volumetric_fog_energy = 0.6
	_light.rotation_degrees = Vector3(-90.0, 0.0, 0.0) # straight down
	_light.visible = false
	add_child(_light)
	# ChapterBase fades lights out 40 m from the camera; this one hangs high above
	# the valley and must stay lit from anywhere below it.
	_light.distance_fade_enabled = false


func _build_point() -> void:
	_point = Node3D.new()
	_point.name = "FlarePoint"
	_point.visible = false
	add_child(_point)
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	sphere.radial_segments = 8
	sphere.rings = 4
	core.mesh = sphere
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.98, 0.9)
	core.material_override = core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_point.add_child(core)
	# A soft halo around it, so it reads as a light in the haze and not a dot.
	var halo := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.2, 3.2)
	halo.mesh = quad
	var grad := Gradient.new()
	grad.set_color(0, Color(light_color, 0.85))
	grad.set_color(1, Color(light_color, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64
	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo_mat.albedo_texture = tex
	halo_mat.no_depth_test = false
	halo.material_override = halo_mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_point.add_child(halo)


func _build_trail() -> void:
	# Smoke left hanging where the flare has been (world space), lit pale from below.
	_smoke = GPUParticles3D.new()
	_smoke.name = "SmokeTrail"
	_smoke.amount = 36
	_smoke.lifetime = 5.0
	_smoke.local_coords = false
	_smoke.emitting = false
	_smoke.visibility_aabb = AABB(Vector3(-20, -30, -20), Vector3(40, 50, 40))
	var smat := ParticleProcessMaterial.new()
	smat.direction = Vector3(0, 1, 0)
	smat.spread = 25.0
	smat.initial_velocity_min = 0.1
	smat.initial_velocity_max = 0.35
	smat.gravity = Vector3(0.12, 0.08, 0.0)
	smat.scale_min = 0.7
	smat.scale_max = 1.2
	var scurve := CurveTexture.new()
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(1.0, 1.6))
	scurve.curve = sc
	smat.scale_curve = scurve
	var sgrad := Gradient.new()
	sgrad.set_color(0, Color(0.78, 0.77, 0.72, 0.42))
	sgrad.set_color(1, Color(0.42, 0.43, 0.46, 0.0))
	var sramp := GradientTexture1D.new()
	sramp.gradient = sgrad
	smat.color_ramp = sramp
	_smoke.process_material = smat
	_smoke.draw_pass_1 = _soft_quad(1.1, false)
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_smoke)

	# A few burning flecks dropping off it.
	_sparks = GPUParticles3D.new()
	_sparks.name = "Sparks"
	_sparks.amount = 14
	_sparks.lifetime = 1.4
	_sparks.local_coords = false
	_sparks.emitting = false
	_sparks.visibility_aabb = AABB(Vector3(-10, -20, -10), Vector3(20, 24, 20))
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0, -1, 0)
	pmat.spread = 40.0
	pmat.initial_velocity_min = 0.4
	pmat.initial_velocity_max = 1.4
	pmat.gravity = Vector3(0.0, -3.5, 0.0)
	pmat.scale_min = 0.5
	pmat.scale_max = 1.0
	var pgrad := Gradient.new()
	pgrad.set_color(0, Color(1.0, 0.96, 0.82, 1.0))
	pgrad.set_color(1, Color(1.0, 0.62, 0.28, 0.0))
	var pramp := GradientTexture1D.new()
	pramp.gradient = pgrad
	pmat.color_ramp = pramp
	_sparks.process_material = pmat
	_sparks.draw_pass_1 = _soft_quad(0.14, true)
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sparks)


func _soft_quad(size: float, additive: bool) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 32
	tex.height = 32
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	quad.material = mat
	return quad


func _process(delta: float) -> void:
	_t += delta
	if not _lit:
		if _t >= ignite_delay:
			_lit = true
			_t = 0.0
			_light.visible = true
			_point.visible = true
			_smoke.emitting = true
			_sparks.emitting = true
			ignited.emit()
		return
	if _done:
		return
	# Sinking under its little parachute, swaying a touch on the wind.
	var sway := Vector3(sin(_t * 0.9) * 0.35, 0.0, cos(_t * 0.7) * 0.2)
	position += (drift + sway) * delta
	# Flares up on ignition, burns with an uneven magnesium flicker, gutters out at the end.
	var ramp: float = clampf(_t / 0.5, 0.0, 1.0)
	var flare_up: float = 1.0 + 0.6 * exp(-_t * 2.2)
	var fade: float = clampf((burn_time - _t) / fade_time, 0.0, 1.0)
	var flicker: float = 0.9 + sin(_t * 23.0) * 0.05 + sin(_t * 7.3 + 1.1) * 0.05 + _rng.randf_range(-0.04, 0.04)
	var k: float = ramp * flare_up * fade * fade * flicker
	_light.light_energy = light_energy * k
	_point.scale = Vector3.ONE * maxf(0.05, sqrt(maxf(k, 0.0)))
	if fade < 0.6:
		_sparks.emitting = false
	if _t >= burn_time:
		_done = true
		_light.visible = false
		_point.visible = false
		_smoke.emitting = false
		burnt_out.emit()
		get_tree().create_timer(_smoke.lifetime + 0.5).timeout.connect(queue_free)
