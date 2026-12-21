extends Node3D
class_name IlluminationFlare

## A parachute illumination flare, fired from somewhere far down the valley.
##
## A dull launch thump; a few seconds of nothing while the shell climbs; a small pop and a
## spray of sparks as the shell bursts open; then a glaring yellow-white light flares up
## under a little parachute. It swings on its line, so every shadow below sways with it,
## and sinks slowly on the gusting wind, leaving a thick white smoke trail that winds up
## the sky behind it and hangs there long after. Near the end it sputters, turns
## orange and drops away as an ember; `burnt_out` lets the chapter darken the night a
## little more than before, as eyes used to the glare would see it. Purely atmosphere: it
## sees no one. Place it where the parachute opens; it frees itself when done.
##
## The light is one SpotLight3D aimed down (a single shadow map); in the browser build
## ChapterBase strips its shadow like every other light's.
##
## Built with autostart off, it waits (hidden, nothing running) until launch(): the chapter
## builds its flares while loading and shows them once, lit, with warm_up(), so neither
## building them nor compiling their shaders (and those of everything their light falls
## on) stalls the frame when they are fired. The browser compiles shaders on first use.

signal ignited
signal burnt_out

const THUMP_PATH: String = "res://assets/audio/sfx/flare_thump.wav"
const POP_PATH: String = "res://assets/audio/sfx/flare_pop.wav"
const THUMP_DB: float = -8.0
const POP_DB: float = -15.0

## Off: built and hidden, waiting for launch().
@export var autostart: bool = true
## Seconds from the launch thump to the shell bursting open.
@export var ignite_delay: float = 2.6
## Seconds the flare burns once lit, sputtering included.
@export var burn_time: float = 28.0
## Last seconds of the burn: uneven, dimming, turning orange.
@export var sputter_time: float = 3.5
@export var light_color: Color = Color("#FFE4B0")
@export var dying_color: Color = Color("#FF9A5A")
@export var light_energy: float = 4.2
@export var light_range: float = 60.0
@export var spot_angle: float = 72.0
## How the parachute moves while it burns (m/s): sinking, a little wind.
@export var drift: Vector3 = Vector3(0.3, -0.2, 0.1)
## Line from the parachute to the flare (m) and how far it swings (degrees).
@export var line_length: float = 2.4
## Canopy radius and how many gores (alternating pale and olive panels) it is sewn from.
## Seen from the valley it is barely there: a dim shape in the smoke above the glare.
@export var canopy_radius: float = 0.85
@export var canopy_gores: int = 12
@export var swing_deg: float = 16.0
@export var swing_period: float = 3.4
## Gusts pushing the parachute about (m/s): what winds the smoke trail into curls.
@export var gust: float = 0.75

var _hanger: Node3D = null
var _light: SpotLight3D = null
var _point: Node3D = null
var _core_mat: StandardMaterial3D = null
var _halo_mat: StandardMaterial3D = null
var _haze_mat: StandardMaterial3D = null
var _chute: MeshInstance3D = null
var _chute_mat: StandardMaterial3D = null
var _line_mat: StandardMaterial3D = null
var _smoke: GPUParticles3D = null
var _sparks: GPUParticles3D = null
var _burst: GPUParticles3D = null
var _ember: Node3D = null
var _ember_vel: Vector3 = Vector3.ZERO
var _t: float = 0.0
var _lit: bool = false
var _done: bool = false
var _rng := RandomNumberGenerator.new()
var _swing_phase: float = 0.0
var _ember_mat: StandardMaterial3D = null
var _thump: AudioStream = null
var _pop: AudioStream = null
var _launched: bool = false
var _warm_from: Variant = null


func _ready() -> void:
	# The Compatibility renderer (browser build) falls light off less steeply: at the same
	# energy the limestone below burns out to white there.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		light_energy *= 0.5
	_rng.randomize()
	_swing_phase = _rng.randf_range(0.0, TAU)
	_thump = load(THUMP_PATH) as AudioStream if ResourceLoader.exists(THUMP_PATH) else null
	_pop = load(POP_PATH) as AudioStream if ResourceLoader.exists(POP_PATH) else null
	_hanger = Node3D.new()
	_hanger.name = "Hanger"
	add_child(_hanger)
	_build_chute()
	_build_light()
	_build_point()
	_build_trail()
	_build_burst()
	_build_ember()
	visible = false
	if autostart:
		launch()
	else:
		set_process(false)


## Fires the flare: the launch thump now, the shell bursting open ignite_delay later.
func launch() -> void:
	if _launched:
		return
	if _warm_from != null:
		warm_up(false)
	_launched = true
	_t = 0.0
	# Built during loading, ChapterBase gave the light the usual distance fade; this one
	# must stay lit from anywhere below it.
	_light.distance_fade_enabled = false
	_play(_thump, THUMP_DB)
	set_process(true)


## Shows the flare as if burning (light, glare, chute, all its particles) where the
## current camera looks, or puts it back hidden (on=false). For the chapter's shader
## warm-up while the loading veil is still up; only before launch().
func warm_up(on: bool) -> void:
	if _launched or _hanger == null:
		return
	if on:
		var cam: Camera3D = get_viewport().get_camera_3d()
		_warm_from = global_position
		if cam != null:
			var fwd: Vector3 = -cam.global_transform.basis.z
			global_position = cam.global_position + fwd * 12.0 + Vector3(0.0, 3.0, 0.0)
		visible = true
		_light.light_energy = light_energy
		_ember.visible = true
		for p in [_smoke, _sparks, _burst]:
			(p as GPUParticles3D).global_position = global_position
			(p as GPUParticles3D).emitting = true
	else:
		visible = false
		_light.light_energy = 0.0
		_ember.visible = false
		for p in [_smoke, _sparks, _burst]:
			ParticleTwins.restart(p as GPUParticles3D) # drops the warm-up particles
			(p as GPUParticles3D).emitting = false
		if _warm_from != null:
			global_position = _warm_from
		_warm_from = null


## The flare itself: the hot point at the end of the line, swinging under the chute.
func flare_position() -> Vector3:
	return _point.global_position if _point != null else global_position


func is_burning() -> bool:
	return _lit and not _done


func _play(stream: AudioStream, db: float) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = AudioManager.SFX_BUS
	p.volume_db = db
	p.pitch_scale = _rng.randf_range(0.93, 1.04)
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _build_chute() -> void:
	# A cargo-type flare parachute: a shallow dome of alternating pale and olive gores with
	# a scalloped skirt, its shroud lines running down to the flare. It hangs at the
	# hanger's pivot, so it rocks while the flare swings beneath it, and is lit from below
	# by the flare's glare (brighter toward the skirt, where the light reaches inside).
	_chute = MeshInstance3D.new()
	_chute.name = "Parachute"
	var n: int = canopy_gores
	var r: float = canopy_radius
	var h: float = r * 0.55
	var pale := Color("#E4E0D0")
	var olive := Color("#9C9A78")
	# Profile from the apex out to the skirt: (radius fraction, height fraction, shade).
	var prof: Array[Vector3] = [Vector3(0.0, 1.0, 0.55), Vector3(0.42, 0.88, 0.7), Vector3(0.76, 0.55, 0.85), Vector3(1.0, 0.0, 1.0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n):
		var a0: float = TAU * float(i) / float(n)
		var a1: float = TAU * float(i + 1) / float(n)
		var am: float = (a0 + a1) * 0.5
		var tone: Color = pale if i % 2 == 0 else olive
		for k in range(prof.size() - 1):
			var p0: Vector3 = prof[k]
			var p1: Vector3 = prof[k + 1]
			# Between two lines each gore bellies out a little and its skirt edge lifts:
			# the scallops that make it read as a parachute.
			var belly0: float = 1.0 + 0.06 * p0.x
			var belly1: float = 1.0 + 0.06 * p1.x
			var lift1: float = 0.16 * r if k + 1 == prof.size() - 1 else 0.0
			var q00 := Vector3(cos(a0) * r * p0.x, h * p0.y, sin(a0) * r * p0.x)
			var q01 := Vector3(cos(a1) * r * p0.x, h * p0.y, sin(a1) * r * p0.x)
			var q0m := Vector3(cos(am) * r * p0.x * belly0, h * p0.y, sin(am) * r * p0.x * belly0)
			var q10 := Vector3(cos(a0) * r * p1.x, h * p1.y, sin(a0) * r * p1.x)
			var q11 := Vector3(cos(a1) * r * p1.x, h * p1.y, sin(a1) * r * p1.x)
			var q1m := Vector3(cos(am) * r * p1.x * belly1, h * p1.y + lift1, sin(am) * r * p1.x * belly1)
			var c0: Color = tone * p0.z
			var c1: Color = tone * p1.z
			for tri in [[q00, q0m, q10, c0, c0, c1], [q0m, q1m, q10, c0, c1, c1], [q0m, q01, q11, c0, c0, c1], [q0m, q11, q1m, c0, c1, c1]]:
				for j in range(3):
					st.set_color(tri[3 + j])
					st.add_vertex(tri[j])
	var mesh: ArrayMesh = st.commit()
	_chute_mat = StandardMaterial3D.new()
	_chute_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_chute_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_chute_mat.vertex_color_use_as_albedo = true
	_chute_mat.albedo_color = Color(0.0, 0.0, 0.0)
	mesh.surface_set_material(0, _chute_mat)
	# Shroud lines: thin strips from each seam at the skirt down to the flare.
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0.0, -line_length + 0.15, 0.0)
	for i in range(n):
		var a: float = TAU * float(i) / float(n)
		var top := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var side: Vector3 = (top - tip).cross(Vector3.UP).normalized() * 0.018
		for v in [top - side, top + side, tip + side, top - side, tip + side, tip - side]:
			lines.add_vertex(v)
	lines.commit(mesh)
	_line_mat = StandardMaterial3D.new()
	_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line_mat.albedo_color = Color(0.0, 0.0, 0.0)
	mesh.surface_set_material(1, _line_mat)
	_chute.mesh = mesh
	_chute.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hanger.add_child(_chute)


func _build_light() -> void:
	_light = SpotLight3D.new()
	_light.name = "FlareLight"
	_light.light_color = light_color
	_light.light_energy = 0.0
	_light.spot_range = light_range
	_light.spot_angle = spot_angle
	_light.spot_angle_attenuation = 0.8
	_light.spot_attenuation = 0.55
	_light.shadow_enabled = true
	_light.shadow_bias = 0.08
	# Volumetric fog lit by a moving spot breaks into visible froxel blocks; the halo
	# carries the glare in the haze instead.
	_light.light_volumetric_fog_energy = 0.0
	_light.rotation_degrees = Vector3(-90.0, 0.0, 0.0) # straight down (swings with the line)
	_light.position = Vector3(0.0, -line_length - 0.3, 0.0)
	_hanger.add_child(_light)
	# ChapterBase fades lights out 40 m from the camera; this one must stay lit from
	# anywhere below it.
	_light.distance_fade_enabled = false


func _build_point() -> void:
	_point = Node3D.new()
	_point.name = "FlarePoint"
	_point.position = Vector3(0.0, -line_length, 0.0)
	_hanger.add_child(_point)
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.17
	sphere.height = 0.34
	sphere.radial_segments = 8
	sphere.rings = 4
	core.mesh = sphere
	_core_mat = StandardMaterial3D.new()
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.albedo_color = Color(1.0, 1.0, 0.97)
	core.material_override = _core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_point.add_child(core)
	# A soft glare around it, so it reads as a blinding light in the haze, not a dot.
	var halo := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(4.2, 4.2)
	halo.mesh = quad
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo_mat.albedo_texture = _radial_texture(64)
	_halo_mat.albedo_color = Color(light_color, 0.9)
	halo.material_override = _halo_mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_point.add_child(halo)
	# And a wide, faint glow in the haze around it, as the night air scatters the glare.
	var haze := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(11.0, 11.0)
	haze.mesh = hq
	_haze_mat = _halo_mat.duplicate() as StandardMaterial3D
	_haze_mat.albedo_color = Color(light_color, 0.2)
	haze.material_override = _haze_mat
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_point.add_child(haze)


## What is left of the flare once it gutters out: a falling ember (shown by _burn_out).
func _build_ember() -> void:
	var ember := MeshInstance3D.new()
	ember.name = "Ember"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.45)
	ember.mesh = quad
	_ember_mat = StandardMaterial3D.new()
	_ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ember_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ember_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ember_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_ember_mat.albedo_texture = _radial_texture(32)
	_ember_mat.albedo_color = dying_color
	ember.material_override = _ember_mat
	ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ember.visible = false
	add_child(ember)
	_ember = ember


func _radial_texture(size: int) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.25, Color(1, 1, 1, 0.45))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = size
	tex.height = size
	return tex


func _particles(pname: String, amount: int, lifetime: float, aabb: AABB) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = pname
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = aabb
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _ramp(from: Color, to: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, to)
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex


func _build_trail() -> void:
	# The thick smoke trail left hanging where the flare has been: it barely moves, so as
	# the flare sinks and the gusts push it about, the trail winds up the sky behind it.
	# Bright near the flare, where its own glare lights it, greyer further up.
	_smoke = _particles("SmokeTrail", 150, 20.0, AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80)))
	var smat := ParticleProcessMaterial.new()
	smat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	smat.emission_sphere_radius = 0.12
	smat.direction = Vector3(0, 1, 0)
	smat.spread = 30.0
	smat.initial_velocity_min = 0.03
	smat.initial_velocity_max = 0.12
	smat.gravity = Vector3(0.05, 0.04, 0.02)
	smat.damping_min = 0.05
	smat.damping_max = 0.1
	smat.scale_min = 0.8
	smat.scale_max = 1.15
	var scurve := CurveTexture.new()
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(0.15, 0.8))
	sc.add_point(Vector2(1.0, 2.1))
	scurve.curve = sc
	smat.scale_curve = scurve
	var sg := Gradient.new()
	sg.offsets = PackedFloat32Array([0.0, 0.08, 0.5, 1.0])
	sg.colors = PackedColorArray([Color(1.0, 0.95, 0.82, 0.95), Color(0.9, 0.88, 0.82, 0.8), Color(0.62, 0.62, 0.62, 0.55), Color(0.4, 0.41, 0.44, 0.0)])
	var sgt := GradientTexture1D.new()
	sgt.gradient = sg
	smat.color_ramp = sgt
	_smoke.process_material = smat
	_smoke.draw_pass_1 = _soft_quad(1.0, false)
	add_child(_smoke)

	# Burning flecks dropping off the flare.
	_sparks = _particles("Sparks", 14, 1.5, AABB(Vector3(-10, -20, -10), Vector3(20, 24, 20)))
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0, -1, 0)
	pmat.spread = 40.0
	pmat.initial_velocity_min = 0.4
	pmat.initial_velocity_max = 1.3
	pmat.gravity = Vector3(0.0, -3.5, 0.0)
	pmat.scale_min = 0.5
	pmat.scale_max = 1.0
	pmat.color_ramp = _ramp(Color(1.0, 0.97, 0.88, 1.0), Color(1.0, 0.6, 0.28, 0.0))
	_sparks.process_material = pmat
	_sparks.draw_pass_1 = _soft_quad(0.14, true)
	add_child(_sparks)


func _build_burst() -> void:
	# The shell bursting open: one spray of sparks in all directions, falling away.
	_burst = _particles("ShellBurst", 28, 1.6, AABB(Vector3(-12, -16, -12), Vector3(24, 24, 24)))
	_burst.one_shot = true
	_burst.explosiveness = 0.95
	var bmat := ParticleProcessMaterial.new()
	bmat.direction = Vector3(0, 0.3, 0)
	bmat.spread = 180.0
	bmat.initial_velocity_min = 3.0
	bmat.initial_velocity_max = 6.5
	bmat.gravity = Vector3(0.0, -5.0, 0.0)
	bmat.damping_min = 1.5
	bmat.damping_max = 3.0
	bmat.scale_min = 0.6
	bmat.scale_max = 1.2
	bmat.color_ramp = _ramp(Color(1.0, 0.95, 0.8, 1.0), Color(1.0, 0.5, 0.2, 0.0))
	_burst.process_material = bmat
	_burst.draw_pass_1 = _soft_quad(0.2, true)
	add_child(_burst)


func _soft_quad(size: float, additive: bool) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _radial_texture(32)
	quad.material = mat
	return quad


func _process(delta: float) -> void:
	_t += delta
	if not _lit:
		if _t >= ignite_delay:
			_ignite()
		return
	if _done and _ember != null:
		_update_ember(delta)
	if _done:
		return

	# Sinking under the chute, pushed about by gusts, swinging on its line.
	var g := Vector3(sin(_t * 0.43 + _swing_phase) + 0.5 * sin(_t * 1.07), 0.0, cos(_t * 0.31 + _swing_phase * 0.7)) * gust
	position += (drift + g) * delta
	var w: float = TAU / swing_period
	var swing: float = deg_to_rad(swing_deg) * (0.75 + 0.25 * sin(_t * 0.31))
	_hanger.rotation = Vector3(sin(_t * w * 0.71 + _swing_phase) * swing * 0.45, 0.0, sin(_t * w + _swing_phase) * swing)

	# The trail is emitted where the flare is (world-space particles, so it stays behind).
	_smoke.global_position = _point.global_position
	_sparks.global_position = _point.global_position

	var ramp: float = clampf(_t / 0.4, 0.0, 1.0)
	var flare_up: float = 1.0 + 0.5 * exp(-_t * 1.8)
	var flicker: float = 0.92 + sin(_t * 23.0) * 0.04 + sin(_t * 7.3 + 1.1) * 0.04 + _rng.randf_range(-0.03, 0.03)
	var left: float = burn_time - _t
	var dying: float = clampf(1.0 - left / sputter_time, 0.0, 1.0)
	var k: float = ramp * flare_up * flicker
	if dying > 0.0:
		# Sputtering: uneven dropouts, dimmer and warmer toward the end.
		var drop: float = 0.35 + 0.65 * _rng.randf() if _rng.randf() < 0.35 + dying * 0.4 else 1.0
		k *= lerpf(1.0, 0.25, dying) * drop
	var col: Color = light_color.lerp(dying_color, dying)
	_light.light_energy = light_energy * k
	_light.light_color = col
	_core_mat.albedo_color = Color(1.0, 1.0, 0.95).lerp(dying_color, dying) * 2.2
	# Over-bright (HDR) so the glare blooms like a flare, not a lamp.
	var hot: Color = col * 1.8
	_halo_mat.albedo_color = Color(hot.r, hot.g, hot.b, 0.9 * clampf(k, 0.0, 1.2))
	_haze_mat.albedo_color = Color(col.r, col.g, col.b, 0.22 * clampf(k, 0.0, 1.2))
	_point.scale = Vector3.ONE * clampf(sqrt(maxf(k, 0.0)), 0.3, 1.25)
	# The canopy catches the glare from below: bright while the flare burns hard, warmer
	# and dimmer as it dies; it never goes fully black against the night sky.
	var lit: float = 0.05 + 0.3 * clampf(k, 0.0, 1.0)
	var glow: Color = Color(1.0, 1.0, 1.0).lerp(dying_color, dying * 0.7)
	_chute_mat.albedo_color = glow * lit
	_line_mat.albedo_color = glow * (lit * 0.45)
	if dying > 0.4:
		_sparks.emitting = false
	if _t >= burn_time:
		_burn_out()


func _ignite() -> void:
	_lit = true
	_t = 0.0
	visible = true
	_play(_pop, POP_DB)
	_burst.emitting = true
	_smoke.emitting = true
	_sparks.emitting = true
	ignited.emit()


## The flare gutters out; what is left of it drops away as a falling ember.
func _burn_out() -> void:
	_done = true
	_light.visible = false
	_smoke.emitting = false
	_sparks.emitting = false
	_chute.visible = false
	var start: Vector3 = _point.global_position
	_point.visible = false
	_ember.visible = true
	_ember.global_position = start
	_ember_vel = Vector3(drift.x, -0.5, drift.z)
	_t = 0.0
	burnt_out.emit()
	# The trail keeps hanging in the sky after the flare is gone, then thins away.
	get_tree().create_timer(_smoke.lifetime + 0.5).timeout.connect(queue_free)


func _update_ember(delta: float) -> void:
	_ember_vel.y -= 4.5 * delta
	_ember.global_position += _ember_vel * delta
	var a: float = clampf(1.0 - _t / 2.2, 0.0, 1.0)
	_ember_mat.albedo_color = Color(dying_color, a * (0.7 + 0.3 * _rng.randf()))
	if a <= 0.0:
		_ember.queue_free()
		_ember = null
