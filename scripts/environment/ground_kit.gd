extends RefCounted
class_name GroundKit

## Shared ground for every chapter: the pixel terrain material and the scattered
## life on top of it (grass and thorn tufts, pebbles and scree).
##
## Each chapter still builds its own terrain grid and palette. It stores
## "wildness" in the vertex colour alpha (0 = trodden path/floor, 1 = open ground),
## wraps the grid in a GroundKit.Grid, and hands that to the scatter helpers, which
## place things on the exact terrain surface without physics queries.

const TERRAIN_SHADER: Shader = preload("res://assets/shaders/pixel_terrain.gdshader")
const TUFT_SHADER: Shader = preload("res://assets/shaders/pixel_tuft.gdshader")
const TUFT_SHEET: Texture2D = preload("res://assets/textures/style/ground_tufts.png")
const GROUND_DETAIL: Texture2D = preload("res://assets/textures/ground_detail.png")
const ROCK_TEX: Texture2D = preload("res://assets/textures/style/rock_detail.png")

## Tuft frames in assets/textures/style/ground_tufts.png.
enum Tuft { GRASS, DRY_GRASS, FLOWERS, THORN }
const TUFT_FRAMES: int = 4


## Regular terrain grid as the chapters build it: (cols + 1) x (rows + 1) vertices,
## row 0 at z_max, column 0 at x_min.
class Grid:
	var x_min: float
	var x_max: float
	var z_min: float
	var z_max: float
	var cols: int
	var rows: int
	var heights: PackedFloat32Array
	var wild: PackedFloat32Array

	func _init(p_x_min: float, p_x_max: float, p_z_min: float, p_z_max: float, p_cols: int, p_rows: int, verts: Array[Vector3], colors: Array[Color]) -> void:
		x_min = p_x_min
		x_max = p_x_max
		z_min = p_z_min
		z_max = p_z_max
		cols = p_cols
		rows = p_rows
		heights.resize(verts.size())
		wild.resize(verts.size())
		for i in verts.size():
			heights[i] = verts[i].y
			wild[i] = colors[i].a

	func contains(x: float, z: float) -> bool:
		return x > x_min and x < x_max and z > z_min and z < z_max

	func _sample(arr: PackedFloat32Array, x: float, z: float) -> float:
		var fc: float = clampf((x - x_min) / (x_max - x_min) * cols, 0.0, cols - 0.001)
		var fr: float = clampf((z_max - z) / (z_max - z_min) * rows, 0.0, rows - 0.001)
		var c: int = int(fc)
		var r: int = int(fr)
		var tx: float = fc - c
		var tz: float = fr - r
		var stride: int = cols + 1
		var i0: int = r * stride + c
		var a: float = arr[i0]
		var b: float = arr[i0 + 1]
		var d: float = arr[i0 + stride]
		var e: float = arr[i0 + stride + 1]
		# Same diagonal split as the terrain mesh (i1-i2), so points sit on the faces.
		if tx + tz <= 1.0:
			return a + (b - a) * tx + (d - a) * tz
		return e + (d - e) * (1.0 - tx) + (b - e) * (1.0 - tz)

	func height(x: float, z: float) -> float:
		return _sample(heights, x, z)

	func wild_at(x: float, z: float) -> float:
		return _sample(wild, x, z)

	## Surface steepness: 0 flat, 1 vertical-ish.
	func slope(x: float, z: float) -> float:
		var e: float = 0.35
		var dx: float = height(x + e, z) - height(x - e, z)
		var dz: float = height(x, z + e) - height(x, z - e)
		return clampf(Vector2(dx, dz).length() / (2.0 * e), 0.0, 1.0)


## Builds a triangulated terrain MeshInstance3D + StaticBody3D trimesh collider from a
## vertex/color grid (same diagonal split as Grid._sample) and returns its GroundKit.Grid.
static func build_terrain(
	parent: Node3D,
	x_min: float,
	x_max: float,
	z_min: float,
	z_max: float,
	cols: int,
	rows: int,
	verts: Array[Vector3],
	colors: Array[Color],
	material: Material,
	mesh_name: String = "Terrain",
	collider_name: String = "TerrainCollider"
) -> Grid:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stride: int = cols + 1
	for r in range(rows):
		for c in range(cols):
			var i0: int = r * stride + c
			var i1: int = i0 + 1
			var i2: int = i0 + stride
			var i3: int = i2 + 1
			st.set_color(colors[i0]); st.add_vertex(verts[i0])
			st.set_color(colors[i2]); st.add_vertex(verts[i2])
			st.set_color(colors[i1]); st.add_vertex(verts[i1])

			st.set_color(colors[i1]); st.add_vertex(verts[i1])
			st.set_color(colors[i2]); st.add_vertex(verts[i2])
			st.set_color(colors[i3]); st.add_vertex(verts[i3])

	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, material)

	var ground_inst := MeshInstance3D.new()
	ground_inst.name = mesh_name
	ground_inst.mesh = mesh
	parent.add_child(ground_inst)

	var body := StaticBody3D.new()
	body.name = collider_name
	body.collision_layer = CollisionLayers.GROUND
	body.collision_mask = CollisionLayers.NONE
	var col_shape := CollisionShape3D.new()
	var tri_shape: ConcavePolygonShape3D = mesh.create_trimesh_shape()
	tri_shape.backface_collision = true
	col_shape.shape = tri_shape
	body.add_child(col_shape)
	ground_inst.add_child(body)

	return Grid.new(x_min, x_max, z_min, z_max, cols, rows, verts, colors)


## Pixel terrain material (assets/shaders/pixel_terrain.gdshader).
## opts: grass_color (Color), grass_amount, patch_amount, dark_mul / light_mul
## (Vector3 multipliers), macro_size (m), texel_m.
static func terrain_material(opts: Dictionary = {}) -> ShaderMaterial:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	noise.seed = int(opts.get("seed", 1988))
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.normalize = true
	tex.noise = noise

	var m := ShaderMaterial.new()
	m.shader = TERRAIN_SHADER
	m.set_shader_parameter("detail_tex", GROUND_DETAIL)
	m.set_shader_parameter("rock_detail_tex", ROCK_TEX)
	m.set_shader_parameter("macro_noise", tex)
	m.set_shader_parameter("texel_m", float(opts.get("texel_m", 0.125)))
	m.set_shader_parameter("macro_size", float(opts.get("macro_size", 16.0)))
	m.set_shader_parameter("grass_color", opts.get("grass_color", Color(0.36, 0.42, 0.27)))
	m.set_shader_parameter("grass_amount", float(opts.get("grass_amount", 0.0)))
	m.set_shader_parameter("patch_amount", float(opts.get("patch_amount", 1.0)))
	m.set_shader_parameter("rock_slope_color", opts.get("rock_slope_color", Color("#ADA393")))
	m.set_shader_parameter("rock_slope_amount", float(opts.get("rock_slope_amount", 0.72)))
	if opts.has("dark_mul"):
		m.set_shader_parameter("dark_mul", opts["dark_mul"])
	if opts.has("light_mul"):
		m.set_shader_parameter("light_mul", opts["light_mul"])
	return m


## Scatters camera-facing pixel tufts.
## kinds: Array of [Tuft frame, weight, Color tint]; the tint is varied slightly
## per instance. density: Callable(x, z) -> 0..1 acceptance; defaults to the
## grid's wildness. Tufts skip steep slopes. Plants grow in clumps: every accepted
## spot gets 1..`clump` tufts of the same kind within `clump_radius` metres.
static func scatter_tufts(parent: Node3D, grid: Grid, rng: RandomNumberGenerator, count: int, kinds: Array, density: Callable = Callable(), size_range: Vector2 = Vector2(0.38, 0.62), max_slope: float = 0.75, clump: int = 5, clump_radius: float = 0.7) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = TUFT_SHADER
	mat.set_shader_parameter("sheet", TUFT_SHEET)
	mat.set_shader_parameter("frames", float(TUFT_FRAMES))
	quad.material = mat

	var total_w: float = 0.0
	for k in kinds:
		total_w += float(k[1])

	var xforms: Array[Transform3D] = []
	var cols: Array[Color] = []
	var customs: Array[Color] = []
	var tries: int = 0
	while xforms.size() < count and tries < count * 12:
		tries += 1
		var x: float = rng.randf_range(grid.x_min, grid.x_max)
		var z: float = rng.randf_range(grid.z_min, grid.z_max)
		var accept: float = density.call(x, z) if density.is_valid() else grid.wild_at(x, z)
		if rng.randf() > accept or grid.slope(x, z) > max_slope:
			continue
		var pick: float = rng.randf() * total_w
		var kind: Array = kinds[0]
		for k in kinds:
			pick -= float(k[1])
			if pick <= 0.0:
				kind = k
				break
		var tint: Color = kind[2]
		for j in rng.randi_range(1, clump):
			var px: float = x
			var pz: float = z
			if j > 0:
				var a: float = rng.randf() * TAU
				var r: float = sqrt(rng.randf()) * clump_radius
				px += cos(a) * r
				pz += sin(a) * r
				if not grid.contains(px, pz):
					continue
			var s: float = rng.randf_range(size_range.x, size_range.y)
			xforms.append(Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(px, grid.height(px, pz) - 0.03, pz)))
			var v: float = rng.randf_range(0.86, 1.08)
			cols.append(Color(tint.r * v, tint.g * v, tint.b * rng.randf_range(0.9, 1.05) * v))
			customs.append(Color((float(kind[0]) + 0.01) / float(TUFT_FRAMES), 0.0, 0.0, 0.0))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])
		mm.set_instance_custom_data(i, customs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "GroundTufts"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


## Scatters small chipped stones (pebbles, scree, rubble).
## colors: palette the stones are drawn from. size_range: footprint in metres.
static func scatter_pebbles(parent: Node3D, grid: Grid, rng: RandomNumberGenerator, count: int, colors: Array[Color], density: Callable = Callable(), size_range: Vector2 = Vector2(0.10, 0.34)) -> Node3D:
	var root := Node3D.new()
	root.name = "GroundPebbles"
	parent.add_child(root)

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = ROCK_TEX
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	var s: float = 1.0 / (64.0 * 0.04)
	mat.uv1_scale = Vector3(s, s, s)
	mat.roughness = 1.0

	# A few distinct stone shapes, each one MultiMesh.
	var variants: int = 4
	var buckets: Array = []
	for v in variants:
		buckets.append([])
	var tries: int = 0
	var placed: int = 0
	while placed < count and tries < count * 12:
		tries += 1
		var x: float = rng.randf_range(grid.x_min, grid.x_max)
		var z: float = rng.randf_range(grid.z_min, grid.z_max)
		var accept: float = density.call(x, z) if density.is_valid() else 1.0
		if rng.randf() > accept or grid.slope(x, z) > 0.9:
			continue
		var size: float = rng.randf_range(size_range.x, size_range.y)
		var basis := Basis(Vector3.UP, rng.randf() * TAU)
		basis = basis.rotated(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.25))
		basis = basis.scaled(Vector3(size, size * rng.randf_range(0.7, 1.4), size))
		var col: Color = colors[rng.randi() % colors.size()]
		var v: float = rng.randf_range(0.85, 1.1)
		buckets[rng.randi() % variants].append([Transform3D(basis, Vector3(x, grid.height(x, z) + 0.01, z)), Color(col.r * v, col.g * v, col.b * v)])
		placed += 1

	var shape_rng := RandomNumberGenerator.new()
	shape_rng.seed = 4242
	for v in variants:
		var list: Array = buckets[v]
		if list.is_empty():
			continue
		var mesh: ArrayMesh = OrganicFX.flagstone_mesh(shape_rng, Vector2(1.0, shape_rng.randf_range(0.7, 1.0)), shape_rng.randf_range(0.35, 0.6))
		mesh.surface_set_material(0, mat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
	return root
