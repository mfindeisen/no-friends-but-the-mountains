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
