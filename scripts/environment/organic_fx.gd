extends RefCounted
class_name OrganicFX

## Shared helpers that keep procedural set dressing from looking machine-made and
## in step with the pixel-art UI: irregular bevelled flagstones instead of box slabs,
## and dithered pixel-art billboard sprites for flames, smoke, steam and mist.


## Irregular low-poly flagstone: a jittered polygon outline with a bevelled top edge,
## slight top-surface undulation and a per-stone brightness tint (vertex colour).
## `size` is the footprint (x, z) in metres. Use with a material that has
## vertex_color_use_as_albedo enabled to get the tint.
static func flagstone_mesh(rng: RandomNumberGenerator, size: Vector2, thickness: float = 0.08) -> ArrayMesh:
	var sides: int = rng.randi_range(6, 9)
	var bevel: float = minf(size.x, size.y) * rng.randf_range(0.07, 0.12)
	var y_top: float = thickness * 0.5
	var y_rim: float = y_top - thickness * 0.45
	var y_bot: float = -thickness * 0.5
	var tint_v: float = rng.randf_range(0.84, 1.0)
	var tint := Color(tint_v, tint_v * rng.randf_range(0.97, 1.0), tint_v * rng.randf_range(0.95, 1.0))

	var outer: Array[Vector2] = []
	var inner: Array[Vector2] = []
	var top_h: Array[float] = []
	var phase: float = rng.randf() * TAU
	for i in sides:
		var a: float = phase + TAU * (float(i) + rng.randf_range(-0.28, 0.28)) / float(sides)
		var r: float = rng.randf_range(0.78, 1.0)
		var p := Vector2(cos(a) * size.x * 0.5 * r, sin(a) * size.y * 0.5 * r)
		outer.append(p)
		inner.append(p - p.normalized() * bevel)
		top_h.append(y_top + rng.randf_range(-0.012, 0.012))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1) # faceted, hand-chipped look
	st.set_color(tint)
	var center := Vector3(0.0, y_top + 0.006, 0.0)
	for i in sides:
		var j: int = (i + 1) % sides
		var ti := Vector3(inner[i].x, top_h[i], inner[i].y)
		var tj := Vector3(inner[j].x, top_h[j], inner[j].y)
		var ri := Vector3(outer[i].x, y_rim, outer[i].y)
		var rj := Vector3(outer[j].x, y_rim, outer[j].y)
		var bi := Vector3(outer[i].x, y_bot, outer[i].y)
		var bj := Vector3(outer[j].x, y_bot, outer[j].y)
		# Top fan
		_tri(st, center, ti, tj)
		# Bevel band
		_tri(st, ti, ri, rj)
		_tri(st, ti, rj, tj)
		# Side wall
		_tri(st, ri, bi, bj)
		_tri(st, ri, bj, rj)
	st.generate_normals()
	return st.commit()


## Adds a triangle wound so its face points away from the stone's interior
## (Godot treats clockwise as front-facing).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	var centroid: Vector3 = (a + b + c) / 3.0
	# Outward direction: up for the top, radially outward for the sides.
	var outward := Vector3(centroid.x, 0.0, centroid.z)
	if centroid.y > 0.0:
		outward += Vector3(0.0, 1.0, 0.0) * maxf(outward.length(), 0.1) * 2.0
	if n.dot(outward) > 0.0:
		# Counter-clockwise from outside -> flip to clockwise.
		st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
	else:
		st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)


const FLAME_SHADER: Shader = preload("res://assets/shaders/pixel_flame.gdshader")
const SMOKE_SHADER: Shader = preload("res://assets/shaders/pixel_smoke.gdshader")
const FLAME_SHEET: Texture2D = preload("res://assets/textures/fx/flame_sheet.png")
const SMOKE_SHEET: Texture2D = preload("res://assets/textures/fx/smoke_sheet.png")
const GROUND_DETAIL: Texture2D = preload("res://assets/textures/ground_detail.png")


## Overlays the tileable 64x64 pixel-art earth/scree texture (clay clods, dust, ash
## specks, pebbles) on a vertex-coloured terrain or stone material. The texture is
## near-white, so it only breaks up the surface: each chapter's vertex colours
## still decide the palette. World-space triplanar mapping keeps the texel size
## constant across the slope; `texel_m` is the size of one texture pixel in metres.
static func apply_ground_detail(mat: StandardMaterial3D, texel_m: float = 0.125) -> void:
	mat.albedo_texture = GROUND_DETAIL
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	var s: float = 1.0 / (float(GROUND_DETAIL.get_width()) * texel_m)
	mat.uv1_scale = Vector3(s, s, s)


## Camera-facing pixel-art smoke/steam/mist puff for particle draw passes.
## Each particle shows one of four 16x16 puff variants. Colour comes from the
## particle colour (ParticleProcessMaterial.color / color_ramp) times `tint`; the
## particle alpha erodes the puff from its rim inward instead of blending it.
static func soft_puff_mesh(diameter: float, tint: Color = Color(1, 1, 1, 1)) -> QuadMesh:
	var mat := ShaderMaterial.new()
	mat.shader = SMOKE_SHADER
	mat.set_shader_parameter("sprite_sheet", SMOKE_SHEET)
	mat.set_shader_parameter("anim_fps", 0.0)
	mat.set_shader_parameter("tint", tint)
	var quad := QuadMesh.new()
	quad.size = Vector2(diameter, diameter)
	quad.material = mat
	return quad


## Camera-facing animated pixel-art flame tongue (4-frame 16x16 sheet).
static func pixel_flame_mesh(size: float, fps: float = 9.0, energy: float = 1.6) -> QuadMesh:
	var mat := ShaderMaterial.new()
	mat.shader = FLAME_SHADER
	mat.set_shader_parameter("sprite_sheet", FLAME_SHEET)
	mat.set_shader_parameter("anim_fps", fps)
	mat.set_shader_parameter("energy", energy)
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	# Pivot near the flame's base so particles grow upwards from their spawn point.
	quad.center_offset = Vector3(0.0, size * 0.35, 0.0)
	quad.material = mat
	return quad


## Lifetime scale curve: quick swell, then shrink to nothing (flames taper as they rise).
static func taper_curve(peak_at: float = 0.2) -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.55))
	c.add_point(Vector2(peak_at, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	var tex := CurveTexture.new()
	tex.curve = c
	return tex


## Lifetime scale curve for smoke: starts small, billows out, keeps its size.
static func billow_curve() -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.35))
	c.add_point(Vector2(0.45, 0.9))
	c.add_point(Vector2(1.0, 1.0))
	var tex := CurveTexture.new()
	tex.curve = c
	return tex


## Random spin for puff particles. The pixel sprite shaders keep sprites
## screen-aligned (rotated pixel art smears), so this only varies the particle
## transform; frame variety comes from the four-variant sheet instead.
static func randomize_puff_rotation(proc: ParticleProcessMaterial) -> void:
	proc.angle_min = -180.0
	proc.angle_max = 180.0
	proc.angular_velocity_min = -12.0
	proc.angular_velocity_max = 12.0


static var _contact_shadow_tex: ImageTexture = null


static func _get_contact_shadow_texture() -> ImageTexture:
	if _contact_shadow_tex != null:
		return _contact_shadow_tex
	var size: int = 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half: float = float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - smoothstep(0.18, 0.96, r), 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(0.05, 0.06, 0.08, a))
	_contact_shadow_tex = ImageTexture.create_from_image(img)
	return _contact_shadow_tex


## Soft ground contact shadow disc placed right beneath a character's feet so figures
## stay visually grounded even under diffuse overcast light.
static func make_contact_shadow(radius: float = 0.46, opacity: float = 0.36) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "ContactShadow"
	var quad := QuadMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _get_contact_shadow_texture()
	mat.albedo_color = Color(1.0, 1.0, 1.0, opacity)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.no_depth_test = false
	quad.material = mat
	mi.mesh = quad
	mi.rotation_degrees.x = -90.0
	mi.position.y = 0.025
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Subtle periodic cold-breath puff at mouth height for overcast morning / night scenes.
static func make_cold_breath(pos: Vector3, forward_dir: Vector3 = Vector3(0.0, 0.0, -1.0)) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "ColdBreath"
	p.position = pos
	p.amount = 3
	p.lifetime = 3.2
	p.explosiveness = 0.82
	p.randomness = 0.25
	p.local_coords = false
	p.preprocess = randf_range(0.0, 2.8)

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	var dir: Vector3 = (forward_dir.normalized() * 0.85 + Vector3(0.0, 0.28, 0.0)).normalized()
	proc.direction = dir
	proc.spread = 18.0
	proc.initial_velocity_min = 0.16
	proc.initial_velocity_max = 0.26
	proc.gravity = Vector3(0.0, 0.08, 0.0)
	proc.damping_min = 0.12
	proc.damping_max = 0.20
	proc.scale_min = 0.72
	proc.scale_max = 1.12
	proc.scale_curve = billow_curve()

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.10, 0.40, 0.62, 1.0])
	grad.colors = PackedColorArray([
		Color(0.88, 0.92, 0.96, 0.0),
		Color(0.88, 0.92, 0.96, 0.34),
		Color(0.84, 0.89, 0.94, 0.14),
		Color(0.82, 0.87, 0.92, 0.0),
		Color(0.82, 0.87, 0.92, 0.0),
	])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	proc.color_ramp = gtex
	randomize_puff_rotation(proc)

	p.process_material = proc
	p.draw_pass_1 = soft_puff_mesh(0.28)
	return p


## Dry dust/gravel puff emitter triggered per footstep via emit_particle().
static func make_step_dust() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "FootstepDust"
	p.amount = 16
	p.lifetime = 0.65
	p.emitting = false
	p.local_coords = false

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 55.0
	proc.initial_velocity_min = 0.22
	proc.initial_velocity_max = 0.52
	proc.gravity = Vector3(0.0, -0.35, 0.0)
	proc.scale_min = 0.55
	proc.scale_max = 1.0
	proc.scale_curve = billow_curve()

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(0.68, 0.63, 0.54, 0.0),
		Color(0.68, 0.63, 0.54, 0.34),
		Color(0.58, 0.54, 0.47, 0.14),
		Color(0.54, 0.50, 0.44, 0.0),
	])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	proc.color_ramp = gtex
	randomize_puff_rotation(proc)

	p.process_material = proc
	p.draw_pass_1 = soft_puff_mesh(0.28)
	return p


## Drifting ash flecks across the burning village in the Prologue.
static func make_drifting_ash() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "DriftingAsh"
	p.amount = 72
	p.lifetime = 7.5
	p.preprocess = 5.0
	p.local_coords = false

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(11.0, 4.2, 14.0)
	proc.direction = Vector3(0.55, -0.18, -0.35).normalized()
	proc.spread = 28.0
	proc.initial_velocity_min = 0.45
	proc.initial_velocity_max = 1.15
	proc.gravity = Vector3(0.18, -0.12, -0.10)
	proc.turbulence_enabled = true
	proc.turbulence_noise_strength = 0.45
	proc.turbulence_noise_scale = 2.4
	proc.scale_min = 0.65
	proc.scale_max = 1.35

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.18, 0.78, 1.0])
	grad.colors = PackedColorArray([
		Color(0.62, 0.54, 0.48, 0.0),
		Color(0.56, 0.50, 0.45, 0.72),
		Color(0.36, 0.32, 0.30, 0.52),
		Color(0.25, 0.23, 0.22, 0.0),
	])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	proc.color_ramp = gtex

	var quad := QuadMesh.new()
	quad.size = Vector2(0.055, 0.04)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	quad.material = mat

	p.process_material = proc
	p.draw_pass_1 = quad
	return p


## Slow, low-lying overcast mist wisps drifting along cliff rims in Chapter I.
static func make_cliff_mist(extent_x: float, extent_z: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "CliffMistWisps"
	p.amount = 16
	p.lifetime = 14.0
	p.preprocess = 10.0
	p.local_coords = false

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(extent_x, 0.45, extent_z)
	proc.direction = Vector3(0.85, 0.05, 0.35).normalized()
	proc.spread = 14.0
	proc.initial_velocity_min = 0.35
	proc.initial_velocity_max = 0.70
	proc.gravity = Vector3(0.0, 0.02, 0.0)
	proc.scale_min = 0.75
	proc.scale_max = 1.35
	proc.scale_curve = billow_curve()

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(0.76, 0.81, 0.86, 0.0),
		Color(0.76, 0.81, 0.86, 0.18),
		Color(0.74, 0.79, 0.84, 0.14),
		Color(0.74, 0.79, 0.84, 0.0),
	])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	proc.color_ramp = gtex
	randomize_puff_rotation(proc)

	p.process_material = proc
	p.draw_pass_1 = soft_puff_mesh(4.6)
	return p


## A ring of hand-sized stones for a small ground fire.
static func fire_ring(rng: RandomNumberGenerator, radius: float, count: int, stone_color: Color) -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Mat_StoneFireRing"
	mat.albedo_color = stone_color
	mat.roughness = 0.97
	for i in range(count):
		var a: float = TAU * float(i) / float(count) + rng.randf_range(-0.14, 0.14)
		var stone := MeshInstance3D.new()
		stone.mesh = flagstone_mesh(rng, Vector2(rng.randf_range(0.17, 0.25), rng.randf_range(0.13, 0.19)), rng.randf_range(0.09, 0.14))
		stone.material_override = mat
		stone.position = Vector3(cos(a) * radius, 0.045, sin(a) * radius)
		stone.rotation = Vector3(rng.randf_range(-0.12, 0.12), -a, rng.randf_range(-0.12, 0.12))
		root.add_child(stone)
	return root


## A fire someone left before light: the ring, grey ash with a black heart, burnt ends of oak.
static func cold_fire_pit(pit_seed: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = pit_seed
	var root: Node3D = fire_ring(rng, 0.36, 7, Color("#7A7064"))
	root.name = "ColdFirePit"
	for layer: Array in [[0.33, 0.030, Color("#8C8780")], [0.17, 0.042, Color("#2E2B29")]]:
		var ash := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = float(layer[0]) * 0.86
		disc.bottom_radius = layer[0]
		disc.height = layer[1]
		disc.radial_segments = 9
		disc.rings = 1
		ash.mesh = disc
		var ash_mat := StandardMaterial3D.new()
		ash_mat.resource_name = "Mat_AshCold"
		ash_mat.albedo_color = layer[2]
		ash_mat.roughness = 1.0
		ash.material_override = ash_mat
		ash.position.y = float(layer[1]) * 0.5
		root.add_child(ash)
	var char_mat := StandardMaterial3D.new()
	char_mat.resource_name = "Mat_WoodCharred"
	char_mat.albedo_color = Color("#1E1B19")
	char_mat.roughness = 0.98
	for i in range(3):
		var stick := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.018
		cyl.bottom_radius = 0.028
		cyl.height = rng.randf_range(0.24, 0.38)
		cyl.radial_segments = 5
		stick.mesh = cyl
		stick.material_override = char_mat
		stick.position = Vector3(rng.randf_range(-0.12, 0.12), 0.065, rng.randf_range(-0.12, 0.12))
		stick.rotation = Vector3(PI * 0.5 + rng.randf_range(-0.12, 0.12), rng.randf_range(0.0, TAU), 0.0)
		root.add_child(stick)
	return root
