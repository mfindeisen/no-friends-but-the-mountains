extends RefCounted
class_name OrganicFX

## Shared helpers that keep procedural set dressing from looking machine-made:
## irregular bevelled flagstones instead of box slabs, and soft billboard puffs
## instead of sphere meshes for smoke, steam and mist particles.

static var _puff_texture: Texture2D = null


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


## Soft radial-falloff texture shared by every puff.
static func puff_texture() -> Texture2D:
	if _puff_texture == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		g.colors = PackedColorArray([
			Color(1, 1, 1, 1.0),
			Color(1, 1, 1, 0.72),
			Color(1, 1, 1, 0.22),
			Color(1, 1, 1, 0.0),
		])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.width = 128
		tex.height = 128
		_puff_texture = tex
	return _puff_texture


## Camera-facing soft sprite for particle draw passes. Colour/alpha come from the
## particle colour (ParticleProcessMaterial.color / color_ramp) times `tint`.
static func soft_puff_mesh(diameter: float, tint: Color = Color(1, 1, 1, 1), unshaded: bool = false) -> QuadMesh:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = tint
	mat.albedo_texture = puff_texture()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.roughness = 1.0
	mat.disable_receive_shadows = true
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 0.6
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var quad := QuadMesh.new()
	quad.size = Vector2(diameter, diameter)
	quad.material = mat
	return quad


## Random spin so neighbouring puffs never repeat the same silhouette.
static func randomize_puff_rotation(proc: ParticleProcessMaterial) -> void:
	proc.angle_min = -180.0
	proc.angle_max = 180.0
	proc.angular_velocity_min = -12.0
	proc.angular_velocity_max = 12.0
