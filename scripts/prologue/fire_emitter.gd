extends Node3D
class_name FireEmitter

## Modular burning roof / hearth emitter with flickering firelight,
## rising warm-grey smoke, and drifting ember sparks.

@export var base_energy: float = 6.5
@export var light_range: float = 16.0
@export var fire_scale: float = 1.0
@export var cast_shadows: bool = false

var _light: OmniLight3D
var _phase: float = 0.0


func _ready() -> void:
	_phase = randf() * TAU
	_build_light()
	_build_flames()
	_build_embers()
	_build_smoke()


func _build_light() -> void:
	_light = OmniLight3D.new()
	_light.name = "FireLight"
	_light.light_color = Color("#E85D22")
	_light.light_energy = base_energy
	_light.omni_range = light_range
	_light.omni_attenuation = 1.4
	_light.shadow_enabled = cast_shadows
	_light.position = Vector3(0.0, 0.9 * fire_scale, 0.0)
	add_child(_light)


func _build_flames() -> void:
	var particles := GPUParticles3D.new()
	particles.name = "FlameParticles"
	particles.amount = int(28 * fire_scale)
	particles.lifetime = 1.15
	particles.preprocess = 1.0
	particles.local_coords = false

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(0.95 * fire_scale, 0.15, 0.95 * fire_scale)
	proc.direction = Vector3(0.15, 1.0, -0.1)
	proc.spread = 18.0
	proc.initial_velocity_min = 1.2 * fire_scale
	proc.initial_velocity_max = 2.6 * fire_scale
	proc.gravity = Vector3(0.4, 0.8, -0.3)
	proc.scale_min = 0.45 * fire_scale
	proc.scale_max = 1.1 * fire_scale

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.78, 1.0])
	grad.colors = PackedColorArray([
		Color("#F2A93B", 0.95),
		Color("#E85D22", 0.85),
		Color("#7A1F1F", 0.45),
		Color("#2A2B2E", 0.0),
	])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	proc.color_ramp = grad_tex
	particles.process_material = proc

	var mesh := SphereMesh.new()
	mesh.radius = 0.28
	mesh.height = 0.56
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mesh.material = mat
	particles.draw_pass_1 = mesh
	add_child(particles)


func _build_embers() -> void:
	var particles := GPUParticles3D.new()
	particles.name = "EmberParticles"
	particles.amount = int(36 * fire_scale)
	particles.lifetime = 3.2
	particles.preprocess = 2.0
	particles.local_coords = false

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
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

	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.55, 0.55, 0.55)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#F2A93B")
	mat.emission_enabled = true
	mat.emission = Color("#E85D22")
	mat.emission_energy_multiplier = 2.5
	mesh.material = mat
	particles.draw_pass_1 = mesh
	add_child(particles)


func _build_smoke() -> void:
	var particles := GPUParticles3D.new()
	particles.name = "SmokeParticles"
	particles.amount = int(22 * fire_scale)
	particles.lifetime = 5.4
	particles.preprocess = 3.0
	particles.local_coords = false
	particles.position = Vector3(0.0, 0.8 * fire_scale, 0.0)

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(1.1 * fire_scale, 0.25, 1.1 * fire_scale)
	proc.direction = Vector3(0.28, 1.0, -0.18)
	proc.spread = 22.0
	proc.initial_velocity_min = 1.1
	proc.initial_velocity_max = 2.1
	proc.gravity = Vector3(0.55, 0.2, -0.3)
	proc.scale_min = 1.1 * fire_scale
	proc.scale_max = 2.8 * fire_scale

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.8, 1.0])
	grad.colors = PackedColorArray([
		Color("#4A3B32", 0.0),
		Color("#2A2B2E", 0.42),
		Color("#22252C", 0.28),
		Color("#161B26", 0.0),
	])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	proc.color_ramp = grad_tex
	particles.process_material = proc

	var mesh := SphereMesh.new()
	mesh.radius = 0.6
	mesh.height = 1.1
	mesh.radial_segments = 8
	mesh.rings = 5
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	mesh.material = mat
	particles.draw_pass_1 = mesh
	add_child(particles)


func _process(delta: float) -> void:
	_phase += delta
	var flicker: float = 0.82 + 0.14 * sin(_phase * 7.3) + 0.09 * sin(_phase * 15.7 + 1.1) + 0.06 * cos(_phase * 23.1)
	_light.light_energy = base_energy * flicker
