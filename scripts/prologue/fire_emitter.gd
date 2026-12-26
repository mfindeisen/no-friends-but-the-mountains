extends Node3D
class_name FireEmitter

## Modular burning roof / hearth emitter with flickering firelight, pixel-art
## flame tongues that taper as they rise, a glowing ember bed underneath, a
## fire-lit smoke column, drifting voxel ember sparks and occasional spark bursts
## when a beam gives way.

const EMBER_BED_SHADER: Shader = preload("res://assets/shaders/pixel_ember_bed.gdshader")

## Shared immutable textures/meshes/curves across every fire emitter (avoids regenerating
## dozens of identical seamless cellular noise textures and particle ramps per chapter).
static var _window_noise_tex: NoiseTexture2D = null
static var _ember_noise_tex: NoiseTexture2D = null
static var _burst_grad_tex: GradientTexture1D = null
static var _burst_mesh: BoxMesh = null
static var _flame_taper_curve: CurveTexture = null
static var _flame_grad_tex: GradientTexture1D = null
static var _ember_mesh: BoxMesh = null
static var _smoke_billow_curve: CurveTexture = null
static var _smoke_grad_tex: GradientTexture1D = null

@export var base_energy: float = 6.5
@export var light_range: float = 16.0
@export var fire_scale: float = 1.0
@export var cast_shadows: bool = false
## When true, builds a vertical glowing window-interior backing and jets flames/smoke
## outward along `outward_dir` before curling upward along the facade.
@export var window_mode: bool = false
@export var outward_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
@export var window_size: Vector2 = Vector2(0.62, 0.74)

var _light: OmniLight3D
var _phase: float = 0.0
var _flicker_noise := FastNoiseLite.new()
var _burst: GPUParticles3D
var _burst_timer: float = 0.0
## Brief flare of the light after a spark burst or roof collapse.
var _flare: float = 0.0
var _flame_particles: GPUParticles3D
var _smoke_particles: GPUParticles3D


## Its crackle, heard around it: AudioManager's fire loop as a spatial source.
func add_sound(unit_db: float = -4.0, max_distance: float = 24.0) -> void:
	if not has_node("Sound_fire"):
		add_child(AudioManager.make_spatial_loop("fire", unit_db, max_distance))


func _ready() -> void:
	_phase = randf() * 100.0
	_flicker_noise.seed = randi()
	_flicker_noise.frequency = 2.2
	_flicker_noise.fractal_octaves = 2
	_burst_timer = randf_range(2.0, 7.0)
	_build_light()
	if window_mode:
		_build_window_glow()
	else:
		_build_ember_bed()
	_build_flames()
	_build_embers()
	_build_burst()
	_build_smoke()


## Fires an immediate spark burst & bright light flare (e.g. when a burning roof caves in).
func trigger_collapse_flare(boost: float = 1.75) -> void:
	_flare = maxf(_flare, boost)
	if _burst != null:
		ParticleTwins.restart(_burst)


## Burned down: no more flames, only the glowing bed, a few sparks and a low, steady light.
func sink_to_embers(energy: float) -> void:
	base_energy = energy
	_burst_timer = INF
	_flame_particles.emitting = false
	_smoke_particles.amount_ratio = 0.35


## Pulsing fire-lit interior pane tucked inside a recessed window opening.
func _build_window_glow() -> void:
	if _window_noise_tex == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.frequency = 0.045
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		var tex := NoiseTexture2D.new()
		tex.width = 64
		tex.height = 64
		tex.seamless = true
		tex.normalize = true
		tex.noise = noise
		_window_noise_tex = tex
	var mat := ShaderMaterial.new()
	mat.shader = EMBER_BED_SHADER
	mat.set_shader_parameter("noise_tex", _window_noise_tex)
	mat.set_shader_parameter("seed", randf())
	mat.set_shader_parameter("pixels", 18.0)
	mat.set_shader_parameter("char_color", Color(0.26, 0.08, 0.03))
	mat.set_shader_parameter("glow_low", Color(0.92, 0.28, 0.06))
	mat.set_shader_parameter("glow_high", Color(1.0, 0.72, 0.24))
	mat.set_shader_parameter("energy", 2.6)
	var quad := QuadMesh.new()
	quad.size = window_size
	quad.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "WindowGlow"
	mi.mesh = quad
	var out: Vector3 = outward_dir.normalized()
	mi.position = out * 0.03
	# Orient the quad's +Z normal to face `outward_dir`.
	if absf(out.dot(Vector3.UP)) < 0.99:
		mi.look_at_from_position(mi.position, mi.position - out, Vector3.UP)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Charcoal bed with pulsing cracks under the flames, so the fire sits on something
## that is burning instead of floating over the roof.
func _build_ember_bed() -> void:
	if _ember_noise_tex == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.frequency = 0.03
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		var tex := NoiseTexture2D.new()
		tex.width = 128
		tex.height = 128
		tex.seamless = true
		tex.normalize = true
		tex.noise = noise
		_ember_noise_tex = tex
	var mat := ShaderMaterial.new()
	mat.shader = EMBER_BED_SHADER
	mat.set_shader_parameter("noise_tex", _ember_noise_tex)
	mat.set_shader_parameter("seed", randf())
	mat.set_shader_parameter("pixels", 22.0 * fire_scale + 6.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 2.6) * fire_scale
	quad.orientation = PlaneMesh.FACE_Y
	quad.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "EmberBed"
	mi.mesh = quad
	mi.position = Vector3(0.0, 0.03, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## One-shot spray of sparks, fired at random intervals from _process.
func _build_burst() -> void:
	_burst = GPUParticles3D.new()
	_burst.name = "SparkBurst"
	_burst.amount = int(40 * fire_scale)
	_burst.lifetime = 1.6
	_burst.one_shot = true
	_burst.explosiveness = 0.92
	_burst.emitting = false
	_burst.local_coords = false
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.5 * fire_scale
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 55.0
	proc.initial_velocity_min = 3.0
	proc.initial_velocity_max = 6.5
	proc.gravity = Vector3(0.4, -2.2, -0.2)
	proc.damping_min = 0.8
	proc.damping_max = 1.6
	proc.scale_min = 0.05
	proc.scale_max = 0.11
	if _burst_grad_tex == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
		grad.colors = PackedColorArray([Color(1.0, 0.92, 0.6), Color(1.0, 0.55, 0.2), Color(0.6, 0.15, 0.05, 0.0)])
		_burst_grad_tex = GradientTexture1D.new()
		_burst_grad_tex.gradient = grad
	proc.color_ramp = _burst_grad_tex
	_burst.process_material = proc
	if _burst_mesh == null:
		_burst_mesh = BoxMesh.new()
		_burst_mesh.size = Vector3(0.55, 0.55, 0.55)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.emission_enabled = true
		mat.emission = Color("#F2A93B")
		mat.emission_energy_multiplier = 3.0
		_burst_mesh.material = mat
	_burst.draw_pass_1 = _burst_mesh
	_burst.position = Vector3(0.0, 0.5 * fire_scale, 0.0)
	add_child(_burst)


func _build_light() -> void:
	_light = OmniLight3D.new()
	_light.name = "FireLight"
	_light.light_color = Color("#E85D22")
	_light.light_energy = base_energy
	_light.omni_range = light_range
	_light.omni_attenuation = 1.4
	_light.shadow_enabled = cast_shadows
	if window_mode:
		_light.position = outward_dir.normalized() * 0.55 + Vector3(0.0, 0.12, 0.0)
	else:
		_light.position = Vector3(0.0, 0.9 * fire_scale, 0.0)
	add_child(_light)


func _build_flames() -> void:
	var particles := GPUParticles3D.new()
	particles.name = "FlameParticles"
	particles.amount = maxi(8, int((16 if window_mode else 34) * fire_scale))
	particles.lifetime = 0.78 if window_mode else 1.15
	particles.preprocess = 1.0
	particles.local_coords = window_mode

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	if window_mode:
		var out: Vector3 = outward_dir.normalized()
		proc.emission_box_extents = Vector3(window_size.x * 0.34, window_size.y * 0.22, window_size.x * 0.34)
		proc.direction = (out * 0.68 + Vector3(0.0, 0.78, 0.0)).normalized()
		proc.spread = 22.0
		proc.initial_velocity_min = 0.9 * fire_scale
		proc.initial_velocity_max = 1.8 * fire_scale
		proc.gravity = Vector3(0.0, 2.2, 0.0) - out * 0.35
		particles.position = out * 0.10 + Vector3(0.0, 0.05, 0.0)
	else:
		# A tight, overlapping blaze breaking through the roof, not a field of separate
		# little tongues (spread wide over a flat roof they read as rows of candles).
		proc.emission_box_extents = Vector3(0.55 * fire_scale, 0.15, 0.55 * fire_scale)
		proc.direction = Vector3(0.15, 1.0, -0.1)
		proc.spread = 18.0
		proc.initial_velocity_min = 1.2 * fire_scale
		proc.initial_velocity_max = 2.6 * fire_scale
		proc.gravity = Vector3(0.4, 0.8, -0.3)
	proc.scale_min = 0.55 if window_mode else 0.75
	proc.scale_max = 1.0 if window_mode else 1.25
	if _flame_taper_curve == null:
		_flame_taper_curve = OrganicFX.taper_curve(0.18)
	proc.scale_curve = _flame_taper_curve

	# The sprite sheet carries the fire palette; the ramp only cools and dissolves it.
	if _flame_grad_tex == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.45, 0.8, 1.0])
		grad.colors = PackedColorArray([
			Color(1.0, 1.0, 1.0, 1.0),
			Color(1.0, 0.86, 0.72, 0.95),
			Color(0.78, 0.42, 0.32, 0.55),
			Color(0.45, 0.18, 0.16, 0.0),
		])
		_flame_grad_tex = GradientTexture1D.new()
		_flame_grad_tex.gradient = grad
	proc.color_ramp = _flame_grad_tex
	particles.process_material = proc

	# Pixel-art flame tongues (16x16 sheet, nearest filtered, dithered fade).
	particles.draw_pass_1 = OrganicFX.pixel_flame_mesh((0.85 if window_mode else 1.5) * fire_scale)
	add_child(particles)
	_flame_particles = particles


func _build_embers() -> void:
	var particles := GPUParticles3D.new()
	particles.name = "EmberParticles"
	particles.amount = maxi(6, int((14 if window_mode else 36) * fire_scale))
	particles.lifetime = 2.4 if window_mode else 3.2
	particles.preprocess = 2.0
	particles.local_coords = window_mode

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	if window_mode:
		var out: Vector3 = outward_dir.normalized()
		proc.emission_box_extents = Vector3(0.32, 0.28, 0.32)
		proc.direction = (out * 0.65 + Vector3(0.0, 0.85, 0.0)).normalized()
		proc.spread = 36.0
		proc.initial_velocity_min = 0.9
		proc.initial_velocity_max = 2.1
		proc.gravity = Vector3(0.0, 0.65, 0.0)
		particles.position = out * 0.14
	else:
		proc.emission_box_extents = Vector3(1.4 * fire_scale, 0.3, 1.4 * fire_scale)
		proc.direction = Vector3(0.35, 1.0, -0.25)
		proc.spread = 32.0
		proc.initial_velocity_min = 1.4
		proc.initial_velocity_max = 3.2
		proc.gravity = Vector3(0.65, 0.35, -0.4)
	proc.scale_min = 0.06
	proc.scale_max = 0.14
	proc.color = Color("#F2A93B")
	particles.process_material = proc

	if _ember_mesh == null:
		_ember_mesh = BoxMesh.new()
		_ember_mesh.size = Vector3(0.55, 0.55, 0.55)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("#F2A93B")
		mat.emission_enabled = true
		mat.emission = Color("#E85D22")
		mat.emission_energy_multiplier = 2.5
		_ember_mesh.material = mat
	particles.draw_pass_1 = _ember_mesh
	add_child(particles)


func _build_smoke() -> void:
	var particles := GPUParticles3D.new()
	particles.name = "SmokeParticles"
	particles.amount = maxi(8, int((16 if window_mode else 34) * fire_scale))
	particles.lifetime = 4.2 if window_mode else 7.0
	particles.preprocess = 3.0
	particles.local_coords = window_mode
	if window_mode:
		var out: Vector3 = outward_dir.normalized()
		particles.position = out * 0.18 + Vector3(0.0, window_size.y * 0.38, 0.0)
	else:
		particles.position = Vector3(0.0, 0.8 * fire_scale, 0.0)

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	if window_mode:
		var out: Vector3 = outward_dir.normalized()
		proc.emission_box_extents = Vector3(0.28, 0.12, 0.28)
		proc.direction = (out * 0.55 + Vector3(0.0, 1.0, 0.0)).normalized()
		proc.spread = 24.0
		proc.initial_velocity_min = 0.75
		proc.initial_velocity_max = 1.45
		proc.gravity = Vector3(0.0, 0.55, 0.0)
	else:
		proc.emission_box_extents = Vector3(1.1 * fire_scale, 0.25, 1.1 * fire_scale)
		proc.direction = Vector3(0.28, 1.0, -0.18)
		proc.spread = 22.0
		proc.initial_velocity_min = 1.1
		proc.initial_velocity_max = 2.1
		proc.gravity = Vector3(0.55, 0.2, -0.3)
	# Puffs stay modest: the camera looks down on the fires, so big puffs rising
	# towards it would cover the alley.
	proc.scale_min = (0.38 if window_mode else 0.5) * fire_scale
	proc.scale_max = (0.78 if window_mode else 1.05) * fire_scale
	if _smoke_billow_curve == null:
		_smoke_billow_curve = OrganicFX.billow_curve()
	proc.scale_curve = _smoke_billow_curve

	if _smoke_grad_tex == null:
		var grad := Gradient.new()
		# Underside lit orange by the flames, cooling to soot grey as it climbs.
		grad.offsets = PackedFloat32Array([0.0, 0.12, 0.3, 0.75, 1.0])
		grad.colors = PackedColorArray([
			Color("#B0562C", 0.0),
			Color("#8A4A30", 0.85),
			Color("#4E4240", 0.8),
			Color("#30313A", 0.55),
			Color("#1C2029", 0.0),
		])
		_smoke_grad_tex = GradientTexture1D.new()
		_smoke_grad_tex.gradient = grad
	proc.color_ramp = _smoke_grad_tex
	particles.process_material = proc

	# Pixel-art smoke puffs (four 16x16 variants) that erode from the rim as they thin.
	particles.draw_pass_1 = OrganicFX.soft_puff_mesh(1.25 if window_mode else 1.8)
	add_child(particles)
	_smoke_particles = particles


func _process(delta: float) -> void:
	_phase += delta
	# Irregular flicker (noise, not a sum of sines) plus a flare after each burst.
	var flicker: float = 0.84 + 0.22 * _flicker_noise.get_noise_1d(_phase * 10.0)
	_flare = maxf(0.0, _flare - delta * 1.8)
	_light.light_energy = base_energy * (flicker + _flare * 0.5)
	_burst_timer -= delta
	if _burst_timer <= 0.0:
		_burst_timer = randf_range(3.5, 9.0)
		ParticleTwins.restart(_burst)
		_flare = 1.0
