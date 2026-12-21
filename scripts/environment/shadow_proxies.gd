extends Node3D
class_name ShadowProxies

## Fewer draw calls in the sun's shadow map, applied on top of a built (and batched)
## chapter. Every static piece that casts a shadow is drawn into the shadow map once per
## surface (material), and StaticBatcher's cell batches carry 10 to 20 surfaces each. In
## the browser every draw costs CPU time, so each such piece gets a shadow-only twin: its
## surfaces as one mesh (positions and normals, with LODs) that casts in its place, while
## the piece itself still draws exactly as before, only with cast_shadow off.
## One twin per piece keeps the piece's own culling: merging whole cells (cell_size > 0)
## was measured too, and cost the browser more (big meshes in every shadow cascade) than
## the saved draws gave back.
## Nothing authored changes. A watcher compares each piece with how it was gathered
## (transform, visibility, shadow setting) and as soon as the game changes one, its twin
## is dropped and the piece casts its own shadow again.
## Skipped (they keep their own shadow): characters, moving or animated nodes, foliage
## that sways (pass it in [param exclude]), transparent or cut-out materials, shaders that
## might move vertices, meshes larger than MAX_PIECE_SIZE (terrain, mountain ranges) and
## nodes with the "no_static_batch" or "no_surface_merge" meta.

## 0: one proxy per piece (its surfaces become one shadow draw; culling and LOD stay the
## piece's own). Over 0: the pieces of each cell of this size (m) share one proxy.
static var cell_size: float = 0.0
## Pieces longer than this (m) keep their own shadow.
const MAX_PIECE_SIZE: float = 48.0
## A cell needs at least this many draws in the shadow pass to be worth a proxy.
const MIN_DRAWS: int = 2
## Watched pieces checked per frame (round robin).
const CHECKS_PER_FRAME: int = 64
const LOD_NORMAL_MERGE_ANGLE: float = 60.0
const LOD_NORMAL_SPLIT_ANGLE: float = 25.0

## Off: build() does nothing (A/B comparisons; set before the chapter builds).
static var enabled: bool = true

## Each cell: {node: MeshInstance3D, pieces: Array of [GeometryInstance3D, global
## transform, original cast_shadow], alive: bool, on_visibility, on_exiting}.
var _cells: Array[Dictionary] = []
## [cell index, piece index] of every watched piece.
var _watch: Array[Vector2i] = []
var _cursor: int = 0
var _batched: bool = true
var _excluded: Dictionary = {}
## Instance ids of StaticBatcher sources hidden behind a batch (their batch is gathered).
var _hidden_sources: Dictionary = {}
var _materials: Dictionary = {}
## Why pieces kept their own shadow: reason -> count (perf readouts).
var rejected: Dictionary = {}


## Builds the proxies for the static set below [param root] and returns the node (a
## child of root), or null when off or nothing was worth it.
static func build(root: Node3D, exclude: Array = [], batcher: StaticBatcher = null) -> ShadowProxies:
	if not enabled or root == null:
		return null
	var p := ShadowProxies.new()
	p.name = "ShadowProxies"
	p.top_level = true
	root.add_child(p)
	p.global_transform = Transform3D.IDENTITY
	for n in exclude:
		if is_instance_valid(n):
			p._excluded[n.get_instance_id()] = true
	if batcher != null and is_instance_valid(batcher):
		p._hidden_sources = batcher.batched_source_ids()
	p._build(root)
	if p._cells.is_empty():
		p.queue_free()
		return null
	return p


## (cells, pieces) currently replaced by proxies.
func stats() -> Vector2i:
	var c: int = 0
	var n: int = 0
	for cell in _cells:
		if cell.alive:
			c += 1
			n += (cell.pieces as Array).size()
	return Vector2i(c, n)


## Off: every piece casts its own shadow again and the proxies are hidden (A/B switch).
func set_batched(on: bool) -> void:
	_batched = on
	for cell in _cells:
		if not cell.alive:
			continue
		(cell.node as GeometryInstance3D).visible = on
		for rec in cell.pieces:
			if is_instance_valid(rec[0]):
				(rec[0] as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else rec[2]


func unbatch_all() -> void:
	for i in _cells.size():
		_dissolve(i)


func _exit_tree() -> void:
	_cells.clear()
	_watch.clear()


func _process(_delta: float) -> void:
	if not _batched or _watch.is_empty():
		return
	var n: int = mini(CHECKS_PER_FRAME, _watch.size())
	for _k in n:
		_cursor = (_cursor + 1) % _watch.size()
		var w: Vector2i = _watch[_cursor]
		var cell: Dictionary = _cells[w.x]
		if cell.alive and _changed(cell.pieces[w.y]):
			_dissolve(w.x)
	if _cursor == 0:
		_watch = _watch.filter(func(v: Vector2i) -> bool: return _cells[v.x].alive)


func _changed(rec: Array) -> bool:
	if not is_instance_valid(rec[0]):
		return true
	var gi := rec[0] as GeometryInstance3D
	return not gi.is_inside_tree() or not gi.is_visible_in_tree() \
		or gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF \
		or not gi.global_transform.is_equal_approx(rec[1])


func _on_piece_visibility_changed(i: int) -> void:
	if _batched:
		_dissolve(i)


func _on_piece_exiting(i: int) -> void:
	if is_inside_tree() and not is_queued_for_deletion():
		_dissolve.call_deferred(i)


func _dissolve(i: int) -> void:
	if i >= _cells.size() or not _cells[i].alive:
		return
	var cell: Dictionary = _cells[i]
	cell.alive = false
	if is_instance_valid(cell.node):
		(cell.node as Node).queue_free()
	for rec in cell.pieces:
		if not is_instance_valid(rec[0]):
			continue
		var gi := rec[0] as GeometryInstance3D
		if gi.visibility_changed.is_connected(cell.on_visibility):
			gi.visibility_changed.disconnect(cell.on_visibility)
		if gi.tree_exiting.is_connected(cell.on_exiting):
			gi.tree_exiting.disconnect(cell.on_exiting)
		# Unless the game set its own shadow mode meanwhile.
		if gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			gi.cast_shadow = rec[2]


# --- building ---------------------------------------------------------------------

func _build(root: Node) -> void:
	var pieces: Array[GeometryInstance3D] = []
	_collect(root, pieces)
	var groups: Dictionary = {}
	for gi in pieces:
		var key: String = _cell_key(gi)
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(gi)
	for key in groups:
		var list: Array = groups[key]
		var draws: int = 0
		for gi in list:
			draws += _draws(gi)
		if draws >= MIN_DRAWS:
			_add_cell(list, String(key).ends_with("|2"))


func _collect(node: Node, out: Array[GeometryInstance3D]) -> void:
	if node == self or _excluded.has(node.get_instance_id()):
		return
	if node is CharacterBody3D or node is RigidBody3D or node is AnimatableBody3D \
			or node is Skeleton3D or node is PathFollow3D or node.is_in_group("characters") \
			or node.has_meta(&"no_static_batch") or node.has_meta(&"no_surface_merge"):
		return
	if node is Node3D and not (node as Node3D).visible:
		return
	if node is CanvasItem or node is CanvasLayer or node is Viewport:
		return
	for c in node.get_children():
		if c is AnimationPlayer or c is AnimationTree:
			return
	if node is GeometryInstance3D and _candidate(node as GeometryInstance3D):
		out.append(node as GeometryInstance3D)
	for c in node.get_children():
		_collect(c, out)


func _candidate(gi: GeometryInstance3D) -> bool:
	var why: String = _reject_reason(gi)
	if why != "":
		rejected[why] = int(rejected.get(why, 0)) + 1
	return why == ""


## Why a piece keeps its own shadow ("" = it can go into a proxy).
func _reject_reason(gi: GeometryInstance3D) -> String:
	if _hidden_sources.has(gi.get_instance_id()):
		return "batched source"
	if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
			and gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED:
		return "casts no shadow"
	if gi.transparency != 0.0 or gi.visibility_range_end > 0.0 or gi.visibility_range_begin > 0.0 \
			or gi.extra_cull_margin != 0.0 or gi.lod_bias != 1.0 or not gi.is_visible_in_tree():
		return "instance settings"
	var mesh: Mesh = _mesh_of(gi)
	if not (mesh is ArrayMesh or mesh is PrimitiveMesh) or mesh is PointMesh or mesh.get_surface_count() == 0:
		return "mesh type"
	if gi is MeshInstance3D:
		var mi := gi as MeshInstance3D
		if mi.skin != null or mi.custom_aabb.has_volume():
			return "skin or custom aabb"
	elif gi is MultiMeshInstance3D:
		var mm: MultiMesh = (gi as MultiMeshInstance3D).multimesh
		if mm.transform_format != MultiMesh.TRANSFORM_3D or mm.instance_count == 0 \
				or (mm.visible_instance_count >= 0 and mm.visible_instance_count != mm.instance_count):
			return "multimesh settings"
	else:
		return "node type"
	if mesh is ArrayMesh and (mesh as ArrayMesh).get_blend_shape_count() > 0:
		return "blend shapes"
	var box: AABB = gi.global_transform * gi.get_aabb()
	if box.size[box.get_longest_axis_index()] > MAX_PIECE_SIZE:
		return "too large"
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh:
			var am := mesh as ArrayMesh
			if am.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES or am.surface_get_format(s) & Mesh.ARRAY_FORMAT_BONES:
				return "primitive or bones"
		var m: Material = _material_of(gi, mesh, s)
		if not _shadow_safe(m):
			return "material " + (str((m as ShaderMaterial).shader.resource_path.get_file()) if m is ShaderMaterial and (m as ShaderMaterial).shader != null else m.get_class() + ("" if m.next_pass == null else "+next_pass"))
	return ""


func _mesh_of(gi: GeometryInstance3D) -> Mesh:
	if gi is MeshInstance3D:
		return (gi as MeshInstance3D).mesh
	if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
		return (gi as MultiMeshInstance3D).multimesh.mesh
	return null


func _material_of(gi: GeometryInstance3D, mesh: Mesh, s: int) -> Material:
	if gi.material_override != null:
		return gi.material_override
	if gi is MeshInstance3D:
		return (gi as MeshInstance3D).get_active_material(s)
	return mesh.surface_get_material(s)


## Opaque, and the shadow shape is the mesh itself: no cut-outs, no moved vertices.
static func _shadow_safe(m: Material) -> bool:
	if m == null:
		return true
	if m.next_pass != null:
		return false
	if m is ShaderMaterial:
		var sm := m as ShaderMaterial
		return sm.shader != null and StaticBatcher.WORLD_SPACE_SHADERS.has(sm.shader.resource_path)
	if m is StandardMaterial3D:
		var std := m as StandardMaterial3D
		return std.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
			and std.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED and not std.grow \
			and not std.fixed_size and not std.use_point_size \
			and std.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED \
			and std.cull_mode != BaseMaterial3D.CULL_FRONT
	return false


## Double-sided pieces (cull disabled, or cast both sides) go into their own proxy.
func _two_sided(gi: GeometryInstance3D) -> bool:
	if gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED:
		return true
	var mesh: Mesh = _mesh_of(gi)
	for s in mesh.get_surface_count():
		var m: Material = _material_of(gi, mesh, s)
		if m is BaseMaterial3D and (m as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED:
			return true
	return false


func _cell_key(gi: GeometryInstance3D) -> String:
	if cell_size <= 0.0:
		return "%d|%d" % [gi.get_instance_id(), 2 if _two_sided(gi) else 1]
	var c: Vector3 = gi.global_transform * gi.get_aabb().get_center()
	return "%d,%d|%d|%d" % [floori(c.x / cell_size), floori(c.z / cell_size), gi.layers, 2 if _two_sided(gi) else 1]


## Draws the piece costs in the shadow pass: one per surface.
func _draws(gi: GeometryInstance3D) -> int:
	return _mesh_of(gi).get_surface_count()


func _add_cell(list: Array, two_sided: bool) -> void:
	# Indexed, unmirrored surfaces go through SurfaceTool (native); the rest by hand.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_used: bool = false
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for gi in list:
		var g := gi as GeometryInstance3D
		var mesh: Mesh = _mesh_of(g)
		var xforms: Array[Transform3D] = []
		if g is MultiMeshInstance3D:
			var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
			for k in mm.instance_count:
				xforms.append(g.global_transform * mm.get_instance_transform(k))
		else:
			xforms.append(g.global_transform)
		for s in mesh.get_surface_count():
			var indexed: bool = mesh.surface_get_array_index_len(s) > 0
			var arr: Array = []
			for xf in xforms:
				if indexed and xf.basis.determinant() > 0.0:
					st.append_from(mesh, s, xf)
					st_used = true
					continue
				if arr.is_empty():
					arr = mesh.surface_get_arrays(s)
				_append_by_hand(arr, xf, verts, normals, indices)
	if st_used:
		var arr: Array = st.commit_to_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n := PackedVector3Array()
		if arr[Mesh.ARRAY_NORMAL] is PackedVector3Array:
			n = arr[Mesh.ARRAY_NORMAL]
		if n.size() != v.size():
			n.resize(v.size())
			n.fill(Vector3.UP)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var base: int = v.size()
		for k in indices.size():
			indices[k] += base
		v.append_array(verts)
		n.append_array(normals)
		idx.append_array(indices)
		verts = v
		normals = n
		indices = idx
	if indices.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, _material(two_sided))
	im.generate_lods(LOD_NORMAL_MERGE_ANGLE, LOD_NORMAL_SPLIT_ANGLE, [])
	var proxy := MeshInstance3D.new()
	proxy.name = "ShadowProxy"
	proxy.mesh = im.get_mesh()
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	proxy.layers = (list[0] as GeometryInstance3D).layers
	proxy.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(proxy)
	var index: int = _cells.size()
	var on_visibility: Callable = _on_piece_visibility_changed.bind(index)
	var on_exiting: Callable = _on_piece_exiting.bind(index)
	var recs: Array = []
	for gi in list:
		var g := gi as GeometryInstance3D
		recs.append([g, g.global_transform, g.cast_shadow])
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_changed.connect(on_visibility)
		g.tree_exiting.connect(on_exiting)
		_watch.append(Vector2i(index, recs.size() - 1))
	_cells.append({"node": proxy, "pieces": recs, "alive": true, "on_visibility": on_visibility, "on_exiting": on_exiting})


## Non-indexed or mirrored surfaces (a mirrored transform turns the triangles inside out:
## the winding is flipped back).
static func _append_by_hand(arr: Array, xf: Transform3D, verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nrm = arr[Mesh.ARRAY_NORMAL]
	var idx = arr[Mesh.ARRAY_INDEX]
	var has_idx: bool = idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0
	var base: int = verts.size()
	verts.append_array(xf * v)
	var nb: Basis = xf.basis.inverse().transposed()
	if nrm is PackedVector3Array and (nrm as PackedVector3Array).size() == v.size():
		for n in (nrm as PackedVector3Array):
			normals.append((nb * n).normalized())
	else:
		for _i in v.size():
			normals.append(Vector3.UP)
	var flip: bool = xf.basis.determinant() < 0.0
	var count: int = (idx as PackedInt32Array).size() if has_idx else v.size()
	var t: int = 0
	while t + 2 < count:
		var a: int = (idx as PackedInt32Array)[t] if has_idx else t
		var b: int = (idx as PackedInt32Array)[t + 1] if has_idx else t + 1
		var c: int = (idx as PackedInt32Array)[t + 2] if has_idx else t + 2
		if flip:
			indices.append_array([base + a, base + c, base + b])
		else:
			indices.append_array([base + a, base + b, base + c])
		t += 3


func _material(two_sided: bool) -> StandardMaterial3D:
	if not _materials.has(two_sided):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED if two_sided else BaseMaterial3D.CULL_BACK
		_materials[two_sided] = m
	return _materials[two_sided]
