extends RefCounted
class_name VoxelWorld

## Optional voxel look (a test mode, off by default: Settings "World", the [V] key, or
## start Godot with `-- --voxel` / `-- --voxel=coarse`).
##
## After a chapter has built and stylized its set, `apply(root, voxel_m)` swaps every
## static set mesh for a blocky copy made of small cubes of `voxel_m` metres:
##   * set pieces: each triangle is rasterized into a grid in the mesh's own space (so
##     a rotated house is voxelized along its own walls), then only the cube faces that
##     border an empty cell are emitted. Every cube takes its material's colour with a
##     small shade jitter, lit by voxel_surface.gdshader in the game's three hard steps.
##     Very large meshes (backdrop mountains, cliff walls) get coarser cubes, at most
##     MAX_CELLS_PER_AXIS across.
##   * terrain (GroundKit.build_terrain marks it with the HEIGHTFIELD_META grid): one
##     column per cell, flat tops plus stepped side walls, TERRAIN_SCALE times coarser.
## Surfaces the cubes cannot stand in for keep their original geometry: textured
## (kelîm, photographs), transparent or glowing materials, unknown shaders (flames,
## smoke, water). Characters, skinned meshes, scattered tufts/pebbles (MultiMesh) and
## colliders are left alone, so movement and collision do not change.
##
## The mesh data is read on the main thread, rasterized and meshed on the
## WorkerThreadPool (pure packed-array work), and turned into ArrayMeshes on the main
## thread again. `revert(root)` puts the original meshes and materials back, so the
## look can be compared live. Voxel meshes are cached per mesh, materials and cell
## size while the chapter lives; ChapterBase clears the cache on exit.

const SHADER: Shader = preload("res://assets/shaders/voxel_surface.gdshader")
const TERRAIN_SHADER: Shader = preload("res://assets/shaders/voxel_terrain.gdshader")
const CUTAWAY_SHADER: Shader = preload("res://assets/shaders/occlusion_cutaway.gdshader")
const HEIGHTFIELD_META: StringName = &"voxel_heightfield"
const ORIG_META: StringName = &"_voxel_orig"

## Most cells along a set piece's longest side (backdrops get coarser cubes).
const MAX_CELLS_PER_AXIS: int = 128
## Most terrain columns (the terrain cell grows past this).
const MAX_TERRAIN_COLUMNS: int = 300000
## Per-voxel brightness variation (+/-).
const JITTER: float = 0.06
## Terrain cubes are this many times the set-piece voxel size.
const TERRAIN_SCALE: float = 2.0

## Unit-cube corners of the six faces (+x, -x, +y, -y, +z, -z: the order of
## _mesh_job's neighbour steps), counter-clockwise seen from outside; _quad_indices
## reverses them into Godot's clockwise front faces.
const FACE_NORMALS: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
const FACE_CORNERS: Array[Vector3] = [
	Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(1, 0, 1),
	Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(0, 1, 0), Vector3(0, 0, 0),
	Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 0),
	Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1),
	Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(0, 1, 1), Vector3(0, 0, 1),
	Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0),
]

static var _mesh_cache: Dictionary = {}
static var _material: ShaderMaterial = null


static func clear_cache() -> void:
	_mesh_cache.clear()


static func voxel_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material


## Voxelizes every static set mesh below `root` (see the class notes).
static func apply(root: Node, voxel_m: float) -> void:
	var t0: int = Time.get_ticks_msec()
	var targets: Array[Dictionary] = []
	_collect(root, voxel_m, targets)

	# One job per voxel mesh still missing from the cache.
	var jobs: Array[Dictionary] = []
	var job_of_key: Dictionary = {}
	for target in targets:
		var key: String = target["key"]
		if _mesh_cache.has(key) or job_of_key.has(key):
			continue
		var job: Dictionary = _terrain_job(target) if target.has("terrain") else _mesh_job_input(target)
		if job.is_empty():
			_mesh_cache[key] = null
			continue
		job_of_key[key] = jobs.size()
		jobs.append(job)

	var run := func(i: int) -> void:
		var job: Dictionary = jobs[i]
		if job.has("grid_h"):
			_run_terrain_job(job)
		else:
			_run_mesh_job(job)
	if jobs.size() > 1 and OS.get_processor_count() > 1 and not OS.has_feature("web"):
		var task: int = WorkerThreadPool.add_group_task(run, jobs.size(), -1, true, "VoxelWorld")
		WorkerThreadPool.wait_for_group_task_completion(task)
	else:
		for i in jobs.size():
			run.call(i)

	for key: String in job_of_key:
		_mesh_cache[key] = _build_mesh(jobs[job_of_key[key]])

	var faces: int = 0
	var swapped: int = 0
	for target in targets:
		var voxel_mesh: ArrayMesh = _mesh_cache.get(target["key"])
		if voxel_mesh == null:
			continue
		var mi: MeshInstance3D = target["mi"]
		mi.set_meta(ORIG_META, {"mesh": mi.mesh, "overrides": target["overrides"], "voxel_m": voxel_m})
		mi.mesh = voxel_mesh
		for i in mi.get_surface_override_material_count():
			mi.set_surface_override_material(i, null)
		swapped += 1
	for key: String in job_of_key:
		faces += int(jobs[job_of_key[key]].get("faces", 0))
	print("[VoxelWorld] %d meshes (%d new voxel meshes, %d faces), %.2f m voxels in %d ms" % [swapped, job_of_key.size(), faces, voxel_m, Time.get_ticks_msec() - t0])


## Restores every mesh `apply` replaced below `root`.
static func revert(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		_restore(n as MeshInstance3D)


static func _restore(mi: MeshInstance3D) -> void:
	if not mi.has_meta(ORIG_META):
		return
	var orig: Dictionary = mi.get_meta(ORIG_META)
	mi.mesh = orig["mesh"]
	var overrides: Array = orig["overrides"]
	for i in mini(overrides.size(), mi.get_surface_override_material_count()):
		mi.set_surface_override_material(i, overrides[i])
	mi.remove_meta(ORIG_META)


# ------------------------------------------------------------------
# Main thread: choosing the meshes and reading their data
# ------------------------------------------------------------------

static func _collect(node: Node, voxel_m: float, targets: Array[Dictionary]) -> void:
	if node is CharacterBody3D or node.is_in_group("characters"):
		return
	if node is MeshInstance3D:
		var target: Dictionary = _target_for(node as MeshInstance3D, voxel_m)
		if not target.is_empty():
			targets.append(target)
	for c in node.get_children():
		_collect(c, voxel_m, targets)


static func _target_for(mi: MeshInstance3D, voxel_m: float) -> Dictionary:
	if mi.has_meta(ORIG_META):
		if is_equal_approx(float((mi.get_meta(ORIG_META) as Dictionary)["voxel_m"]), voxel_m):
			return {}
		_restore(mi)
	var mesh: Mesh = mi.mesh
	if mesh == null or mi.material_override != null or mi.skin != null:
		return {}
	if mesh is ArrayMesh and (mesh as ArrayMesh).get_blend_shape_count() > 0:
		return {}

	var mats: Array = []
	var overrides: Array = []
	for i in mesh.get_surface_count():
		mats.append(mi.get_active_material(i))
		overrides.append(mi.get_surface_override_material(i))
	var target: Dictionary = {"mi": mi, "mesh": mesh, "mats": mats, "overrides": overrides}

	if mi.has_meta(HEIGHTFIELD_META):
		target["terrain"] = voxel_m * TERRAIN_SCALE
		target["key"] = "terrain|%d|%.4f" % [mi.get_instance_id(), voxel_m]
		return target

	var s: Vector3 = mi.global_transform.basis.get_scale().abs()
	if s.x < 0.0001 or s.y < 0.0001 or s.z < 0.0001:
		return {}
	# Scales are rounded to 10 % steps so props placed at slightly different sizes share
	# one voxel mesh.
	s = Vector3(_snap_scale(s.x), _snap_scale(s.y), _snap_scale(s.z))
	var cell := Vector3(voxel_m / s.x, voxel_m / s.y, voxel_m / s.z)
	var size: Vector3 = mesh.get_aabb().size
	if maxf(size.x * s.x, maxf(size.y * s.y, size.z * s.z)) / voxel_m > MAX_CELLS_PER_AXIS:
		# Backdrops: even cubes in the mesh's own space, the same for every instance.
		cell = Vector3.ONE * (maxf(size.x, maxf(size.y, size.z)) / MAX_CELLS_PER_AXIS)
	target["cell"] = cell
	var mat_ids: PackedStringArray = []
	for m: Material in mats:
		mat_ids.append(str(m.get_instance_id() if m != null else 0))
	target["key"] = "%d|%s|%.4f,%.4f,%.4f" % [mesh.get_instance_id(), ",".join(mat_ids), cell.x, cell.y, cell.z]
	return target


static func _snap_scale(v: float) -> float:
	return pow(1.1, roundf(log(v) / log(1.1)))


## The flat colour a surface's cubes take, or null if the surface keeps its geometry.
static func _surface_color(mat: Material) -> Variant:
	if mat == null:
		return Color(0.8, 0.8, 0.8)
	if mat is BaseMaterial3D:
		var bm := mat as BaseMaterial3D
		if bm.albedo_texture != null or bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or bm.emission_enabled:
			return null
		return bm.albedo_color
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		if sm.shader != WorldStyle.SURFACE_SHADER and sm.shader != WorldStyle.FOLIAGE_SHADER and sm.shader != CUTAWAY_SHADER:
			return null
		var em: Variant = sm.get_shader_parameter("emission_color")
		if em is Color and (em as Color).get_luminance() > 0.001:
			return null
		var c: Variant = sm.get_shader_parameter("albedo")
		if c is Color:
			return c
	return null


## Reads a set piece's surfaces into a job: cube surfaces as packed arrays (vertices
## already in cell units), the rest kept for _build_mesh to copy as they are.
static func _mesh_job_input(target: Dictionary) -> Dictionary:
	var mesh: Mesh = target["mesh"]
	var mats: Array = target["mats"]
	var cell: Vector3 = target["cell"]
	var inv := Vector3(1.0 / cell.x, 1.0 / cell.y, 1.0 / cell.z)
	var surfaces: Array[Dictionary] = []
	var kept: Array[int] = []
	var group_mats: Array[Material] = []
	for si in mesh.get_surface_count():
		var mat: Material = mats[si]
		var base: Variant = _surface_color(mat)
		if base == null or (mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES):
			kept.append(si)
			continue
		var arrays: Array = mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var vcols := PackedColorArray()
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).vertex_color_use_as_albedo and arrays[Mesh.ARRAY_COLOR] != null:
			vcols = arrays[Mesh.ARRAY_COLOR]
		# Cutaway shells keep their dithered cutaway material on the cubes.
		var out_mat: Material = mat if (mat is ShaderMaterial and (mat as ShaderMaterial).shader == CUTAWAY_SHADER) else voxel_material()
		var group: int = group_mats.find(out_mat)
		if group < 0:
			group = group_mats.size()
			group_mats.append(out_mat)
		surfaces.append({"verts": verts, "idx": idx, "vcols": vcols, "base": base, "group": group})
	if surfaces.is_empty():
		return {}
	return {"mesh": mesh, "mats": mats, "cell": cell, "inv": inv, "aabb": mesh.get_aabb(), "surfaces": surfaces, "kept": kept, "group_mats": group_mats}


static func _terrain_job(target: Dictionary) -> Dictionary:
	var mi: MeshInstance3D = target["mi"]
	var src: Mesh = target["mesh"]
	var grid: GroundKit.Grid = mi.get_meta(HEIGHTFIELD_META)
	var t: float = float(target["terrain"])
	var area: float = (grid.x_max - grid.x_min) * (grid.z_max - grid.z_min)
	if area / (t * t) > MAX_TERRAIN_COLUMNS:
		t = sqrt(area / MAX_TERRAIN_COLUMNS)

	# The voxel ground reads the pixel terrain's own patch / grass / detail settings.
	var vmat := ShaderMaterial.new()
	vmat.shader = TERRAIN_SHADER
	vmat.set_shader_parameter("cell_size", t)
	var origin: Vector3 = mi.global_transform * Vector3(grid.x_min, 0.0, grid.z_min)
	vmat.set_shader_parameter("cell_origin", Vector2(origin.x, origin.z))
	var rock := Color(0.68, 0.64, 0.57)
	var rock_amount: float = 0.72
	var mat := target["mats"][0] as ShaderMaterial
	if mat != null:
		for param in ["detail_tex", "texel_m", "macro_noise", "macro_size", "dark_mul", "light_mul", "grass_color", "grass_amount", "patch_amount"]:
			var v: Variant = mat.get_shader_parameter(param)
			if v != null:
				vmat.set_shader_parameter(param, v)
		var rc: Variant = mat.get_shader_parameter("rock_slope_color")
		if rc is Color:
			rock = rc
		var ra: Variant = mat.get_shader_parameter("rock_slope_amount")
		if ra != null:
			rock_amount = float(ra)
	return {
		"grid_h": grid,
		"src_cols": src.surface_get_arrays(0)[Mesh.ARRAY_COLOR],
		"rock_lin": rock.srgb_to_linear(),
		"rock_amount": rock_amount,
		"t": t,
		"group_mats": [vmat],
		"kept": [],
	}


## Main thread: turns a finished job's arrays into an ArrayMesh.
static func _build_mesh(job: Dictionary) -> ArrayMesh:
	var groups: Array = job.get("out", [])
	if groups.is_empty():
		return null
	var out := ArrayMesh.new()
	var group_mats: Array = job["group_mats"]
	for g in groups.size():
		var arrays: Array = groups[g]
		if arrays.is_empty():
			continue
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, group_mats[g])
	if out.get_surface_count() == 0:
		return null
	var mesh: Mesh = job.get("mesh")
	for si: int in job["kept"]:
		var prim: Mesh.PrimitiveType = (mesh as ArrayMesh).surface_get_primitive_type(si) if mesh is ArrayMesh else Mesh.PRIMITIVE_TRIANGLES
		out.add_surface_from_arrays(prim, mesh.surface_get_arrays(si))
		out.surface_set_material(out.get_surface_count() - 1, job["mats"][si])
	return out


# ------------------------------------------------------------------
# Worker threads: rasterizing and meshing (packed arrays only)
# ------------------------------------------------------------------

static func _run_mesh_job(job: Dictionary) -> void:
	var inv: Vector3 = job["inv"]
	var cell: Vector3 = job["cell"]
	# Dense grid over the mesh bounds with one empty cell of padding on every side, so
	# neighbour lookups never leave it. Each cell holds its palette index + 1.
	var aabb: AABB = job["aabb"]
	var lo := Vector3i((aabb.position * inv).floor()) - Vector3i.ONE
	var hi := Vector3i((aabb.end * inv).floor()) + Vector3i.ONE
	var dim: Vector3i = hi - lo + Vector3i.ONE
	var strides := Vector3i(1, dim.x, dim.x * dim.y)
	var grid := PackedByteArray()
	grid.resize(dim.x * dim.y * dim.z)
	var filled := PackedInt32Array()
	var lo_f := Vector3(lo)

	var palette: Array[Color] = []
	var palette_group := PackedInt32Array()
	var palette_lookup: Dictionary = {}
	for surf: Dictionary in job["surfaces"]:
		var verts: PackedVector3Array = surf["verts"]
		var idx: PackedInt32Array = surf["idx"]
		if idx.is_empty():
			idx.resize(verts.size())
			for i in verts.size():
				idx[i] = i
		var vcols: PackedColorArray = surf["vcols"]
		var base: Color = surf["base"]
		var group: int = surf["group"]
		var pv := PackedVector3Array()
		pv.resize(verts.size())
		for i in verts.size():
			pv[i] = verts[i] * inv - lo_f
		var pal: int = _palette_index(base, group, palette, palette_group, palette_lookup)
		for t in range(0, idx.size() - 2, 3):
			if not vcols.is_empty():
				var vc: Color = (vcols[idx[t]] + vcols[idx[t + 1]] + vcols[idx[t + 2]]) / 3.0
				pal = _palette_index(Color(base.r * vc.r, base.g * vc.g, base.b * vc.b), group, palette, palette_group, palette_lookup)
			_raster_triangle(pv[idx[t]], pv[idx[t + 1]], pv[idx[t + 2]], grid, filled, strides, pal + 1)

	var lin_palette: Array[Color] = []
	for c in palette:
		lin_palette.append(c.srgb_to_linear())
	var steps := PackedInt32Array([1, -1, strides.y, -strides.y, strides.z, -strides.z])
	var corners := PackedVector3Array()
	for corner in FACE_CORNERS:
		corners.append(corner * cell)

	# The faces of every cube that border an empty cell, one surface per material group
	# (each group in its own pass: packed arrays are values, so they are filled through
	# locals).
	var out: Array = []
	var faces: int = 0
	for g in (job["group_mats"] as Array).size():
		var gv := PackedVector3Array()
		var gn := PackedVector3Array()
		var gc := PackedColorArray()
		for li in filled:
			var pal: int = grid[li] - 1
			if palette_group[pal] != g:
				continue
			var origin: Vector3 = (Vector3(li % strides.y, (li / strides.y) % dim.y, li / strides.z) + lo_f) * cell
			var shade: float = 1.0 + (float(posmod(hash(li), 1024)) / 1023.0 - 0.5) * 2.0 * JITTER
			var c: Color = lin_palette[pal] * shade
			c.a = 1.0
			for f in 6:
				if grid[li + steps[f]] != 0:
					continue
				var n: Vector3 = FACE_NORMALS[f]
				var k: int = f * 4
				gv.append(origin + corners[k])
				gv.append(origin + corners[k + 1])
				gv.append(origin + corners[k + 2])
				gv.append(origin + corners[k + 3])
				for _r in 4:
					gn.append(n)
					gc.append(c)
		faces += gv.size() / 4
		out.append(_surface_arrays(gv, gn, gc))
	job["out"] = out
	job["faces"] = faces


static func _palette_index(c: Color, group: int, palette: Array[Color], palette_group: PackedInt32Array, lookup: Dictionary) -> int:
	var key: String = "%d|%s" % [group, c.to_html(false)]
	if lookup.has(key):
		return lookup[key]
	if palette.size() >= 254:
		return palette.size() - 1 # the byte grid holds at most 254 colours per mesh
	palette.append(c)
	palette_group.append(group)
	lookup[key] = palette.size() - 1
	return palette.size() - 1


## Marks every cell a triangle (in grid cell units) passes through. The triangle is
## scanned over the plane of its dominant normal axis: each cell whose centre lies
## inside gets the column of cells its plane crosses within that cell (so steep parts
## stay closed); the edges are walked as well so slivers thinner than a cell are kept.
static func _raster_triangle(a: Vector3, b: Vector3, c: Vector3, grid: PackedByteArray, filled: PackedInt32Array, strides: Vector3i, value: int) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	var an: Vector3 = n.abs()
	var axis: int = 2
	if an.x >= an.y and an.x >= an.z:
		axis = 0
	elif an.y >= an.z:
		axis = 1
	var ui: int = (axis + 1) % 3
	var vi: int = (axis + 2) % 3
	var su: int = strides[ui]
	var sv: int = strides[vi]
	var sw: int = strides[axis]

	if an[axis] > 1e-12:
		var au: float = a[ui]
		var av: float = a[vi]
		var bu: float = b[ui]
		var bv: float = b[vi]
		var cu: float = c[ui]
		var cv: float = c[vi]
		var dwdu: float = -n[ui] / n[axis]
		var dwdv: float = -n[vi] / n[axis]
		var half: float = 0.5 * (absf(dwdu) + absf(dwdv))
		var wmin: float = minf(a[axis], minf(b[axis], c[axis]))
		var wmax: float = maxf(a[axis], maxf(b[axis], c[axis]))
		var sgn: float = 1.0 if n[axis] > 0.0 else -1.0
		for iu in range(floori(minf(au, minf(bu, cu))), floori(maxf(au, maxf(bu, cu))) + 1):
			var u: float = float(iu) + 0.5
			for iv in range(floori(minf(av, minf(bv, cv))), floori(maxf(av, maxf(bv, cv))) + 1):
				var v: float = float(iv) + 0.5
				if ((bu - au) * (v - av) - (bv - av) * (u - au)) * sgn < 0.0:
					continue
				if ((cu - bu) * (v - bv) - (cv - bv) * (u - bu)) * sgn < 0.0:
					continue
				if ((au - cu) * (v - cv) - (av - cv) * (u - cu)) * sgn < 0.0:
					continue
				var w: float = a[axis] + dwdu * (u - au) + dwdv * (v - av)
				var base: int = iu * su + iv * sv
				for iw in range(floori(maxf(w - half, wmin)), floori(minf(w + half, wmax)) + 1):
					var li: int = base + iw * sw
					if grid[li] == 0:
						grid[li] = value
						filled.append(li)

	for e in 3:
		var p0: Vector3 = a if e == 0 else (b if e == 1 else c)
		var p1: Vector3 = b if e == 0 else (c if e == 1 else a)
		var d: Vector3 = p1 - p0
		var m: int = maxi(1, ceili(d.length() * 2.0))
		for k in range(m + 1):
			var p: Vector3 = p0 + d * (float(k) / float(m))
			var li: int = floori(p.x) + floori(p.y) * strides.y + floori(p.z) * strides.z
			if grid[li] == 0:
				grid[li] = value
				filled.append(li)


## Column voxels for a GroundKit terrain: flat tops at the nearest level, stepped walls
## down to lower neighbours. Colours come from the terrain's vertex colours (already
## linear, as pixel_terrain.gdshader reads them). Steep columns turn to the material's
## slope rock as in pixel_terrain (dithered mask, bedding bands by height), here per
## cube. Wildness and flatness go to UV for voxel_terrain.gdshader.
static func _run_terrain_job(job: Dictionary) -> void:
	var grid: GroundKit.Grid = job["grid_h"]
	var src_cols: PackedColorArray = job["src_cols"]
	var rock_lin: Color = job["rock_lin"]
	var rock_amount: float = job["rock_amount"]
	var t: float = job["t"]
	var w: float = grid.x_max - grid.x_min
	var d: float = grid.z_max - grid.z_min
	var nx: int = ceili(w / t)
	var nz: int = ceili(d / t)

	var heights := PackedFloat32Array()
	heights.resize(nx * nz)
	var levels := PackedInt32Array()
	levels.resize(nx * nz)
	for j in nz:
		var z: float = grid.z_min + (float(j) + 0.5) * t
		for i in nx:
			var h: float = grid.height(grid.x_min + (float(i) + 0.5) * t, z)
			heights[j * nx + i] = h
			levels[j * nx + i] = roundi(h / t)

	var colors := PackedColorArray() # ground colour with the shade jitter
	colors.resize(nx * nz)
	var rock_mask := PackedFloat32Array()
	rock_mask.resize(nx * nz)
	var uvs_col := PackedVector2Array() # (wildness, flatness)
	uvs_col.resize(nx * nz)
	var stride: int = grid.cols + 1
	for j in nz:
		var z: float = grid.z_min + (float(j) + 0.5) * t
		var r: int = clampi(roundi((grid.z_max - z) / d * grid.rows), 0, grid.rows)
		var j0: int = maxi(j - 1, 0)
		var j1: int = mini(j + 1, nz - 1)
		for i in nx:
			var id: int = j * nx + i
			var c: int = clampi(roundi((float(i) + 0.5) * t / w * grid.cols), 0, grid.cols)
			var col: Color = src_cols[r * stride + c]
			var i0: int = maxi(i - 1, 0)
			var i1: int = mini(i + 1, nx - 1)
			var gx: float = (heights[j * nx + i1] - heights[j * nx + i0]) / (float(i1 - i0) * t)
			var gz: float = (heights[j1 * nx + i] - heights[j0 * nx + i]) / (float(j1 - j0) * t)
			var ny: float = 1.0 / sqrt(1.0 + gx * gx + gz * gz)
			var rnd: float = float(posmod(hash(id * 7919 + 13), 1024)) / 1023.0
			var steep: float = 1.0 - _smoothstep(0.60, 0.82, ny)
			rock_mask[id] = rock_amount * 0.78 if steep + (rnd - 0.5) * 0.16 >= 0.35 else 0.0
			uvs_col[id] = Vector2(col.a, _smoothstep(0.72, 0.9, ny))
			var shade: float = 1.0 + (rnd - 0.5) * 2.0 * JITTER
			colors[id] = Color(col.r * shade, col.g * shade, col.b * shade, 1.0)

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var ex := Vector3(t, 0, 0)
	var ey := Vector3(0, t, 0)
	var ez := Vector3(0, 0, t)
	for j in nz:
		var z0: float = grid.z_min + float(j) * t
		for i in nx:
			var id: int = j * nx + i
			var la: int = levels[id]
			var o := Vector3(grid.x_min + float(i) * t, float(la) * t, z0)
			var c: Color = _terrain_level_color(colors[id], rock_lin, rock_mask[id], la - 1, t)
			var uv: Vector2 = uvs_col[id]
			verts.append(o)
			verts.append(o + ez)
			verts.append(o + ez + ex)
			verts.append(o + ex)
			for _r in 4:
				norms.append(Vector3.UP)
				cols.append(c)
				uvs.append(uv)
			# Stepped walls on the +x and +z boundaries, owned by the higher column and
			# facing the lower one, one cube face per level.
			for side in 2:
				var nb: int = id + 1 if side == 0 else id + nx
				if (side == 0 and i + 1 >= nx) or (side == 1 and j + 1 >= nz):
					continue
				var lb: int = levels[nb]
				if la == lb:
					continue
				var mine: bool = la > lb
				var owner: int = id if mine else nb
				var e1: Vector3
				var e2: Vector3
				var n: Vector3
				if side == 0:
					e1 = ey if mine else ez
					e2 = ez if mine else ey
					n = Vector3.RIGHT if mine else Vector3.LEFT
				else:
					e1 = ex if mine else ey
					e2 = ey if mine else ex
					n = Vector3.BACK if mine else Vector3.FORWARD
				var wuv := Vector2(uvs_col[owner].x, 0.0) # walls never grow grass
				var edge: Vector3 = Vector3(o.x + t, 0.0, z0) if side == 0 else Vector3(o.x, 0.0, z0 + t)
				for l in range(mini(la, lb), maxi(la, lb)):
					var p := Vector3(edge.x, float(l) * t, edge.z)
					var lc: Color = _terrain_level_color(colors[owner], rock_lin, maxf(rock_mask[owner], 0.35 * rock_amount), l, t)
					verts.append(p)
					verts.append(p + e1)
					verts.append(p + e1 + e2)
					verts.append(p + e2)
					for _r in 4:
						norms.append(n)
						cols.append(lc)
						uvs.append(wuv)
	var arrays: Array = _surface_arrays(verts, norms, cols)
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	job["out"] = [arrays]
	job["faces"] = verts.size() / 4


## A terrain cube's colour at height level `level`: the ground colour, mixed towards
## the slope rock by `rock` with pixel_terrain's light/dark bedding bands.
static func _terrain_level_color(ground: Color, rock_lin: Color, rock: float, level: int, t: float) -> Color:
	if rock <= 0.0:
		return ground
	var band: float = sin((float(level) + 0.5) * t * 4.8) * 0.5 + 0.5
	var rc: Color = rock_lin * (1.08 if band > 0.52 else 0.86)
	var c: Color = ground.lerp(rc, rock)
	c.a = 1.0
	return c


static func _smoothstep(e0: float, e1: float, x: float) -> float:
	var k: float = clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## Mesh arrays for quads listed four corners at a time, counter-clockwise seen from
## the front; each is emitted as two triangles reversed into Godot's clockwise front
## faces. Empty input gives an empty Array.
static func _surface_arrays(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray) -> Array:
	if verts.is_empty():
		return []
	var quad_count: int = verts.size() / 4
	var idx := PackedInt32Array()
	idx.resize(quad_count * 6)
	for q in quad_count:
		var b: int = q * 4
		var o: int = q * 6
		idx[o] = b
		idx[o + 1] = b + 2
		idx[o + 2] = b + 1
		idx[o + 3] = b
		idx[o + 4] = b + 3
		idx[o + 5] = b + 2
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays
