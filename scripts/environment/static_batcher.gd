extends Node3D
class_name StaticBatcher

## Fewer draw calls for the static set, applied on top of a built chapter: the scenes,
## builders and models stay as authored, and nothing here is saved. Each draw call costs
## the browser far more than the triangles in it, so the set's many small pieces (walls,
## pebbles, crates, houses, stone heaps) are drawn in bulk, per 24 m cell:
##  - several instances of one mesh with the same materials -> one MultiMeshInstance3D
##    (keeps the mesh's LODs; foliage keeps its sway, which reads the instance matrix)
##  - other small pieces whose materials only look at world space or UVs -> merged into
##    one mesh per cell, one surface per material
## The original nodes stay in the tree, untouched (collision, scripts, names, groups);
## only their render instances are hidden. A watcher compares every source against how
## it was batched (transform, visibility, mesh, materials, shadow, layers) and as soon as
## the game changes one (a door swings, a house burns, a prop is picked up or freed) the
## cell it was in is unbatched: its sources draw themselves again, exactly as before.
## Skipped: characters, skinned or animated nodes, foliage that sways by script (pass
## them in [param exclude]) and nodes with the "no_static_batch" or "no_surface_merge"
## meta, each with its children.

## World cell edge (metres): small enough that the camera still culls the cells it
## does not see, large enough to gather a house and its yard.
const CELL_SIZE: float = 24.0
## A mesh that appears at least this often in a cell becomes a MultiMesh there.
const MIN_INSTANCES: int = 3
## Meshes with more triangles than this are not merged: their LODs matter more than
## their draw call (they can still become a MultiMesh, which keeps LODs).
const MAX_MERGE_TRIS: int = 2500
## Watched sources checked per frame (round robin).
const CHECKS_PER_FRAME: int = 64
## Shaders whose look only depends on world-space position and normal (and the vertex
## colour), so baking the instance transform into the vertices changes nothing.
const WORLD_SPACE_SHADERS: Array[String] = [
	"res://assets/shaders/stylized_surface.gdshader",
	"res://assets/shaders/stylized_surface_vc.gdshader",
]

## Off: batch() does nothing (A/B comparisons; set before the chapter builds).
static var enabled: bool = true

## Each cell batch: {node: GeometryInstance3D, sources: Array of records, alive: bool,
## on_visibility / on_exiting: the source signal callables}.
## A record: [GeometryInstance3D, global_transform, mesh, material_override,
## surface override materials, cast_shadow, layers].
var _batches: Array[Dictionary] = []
## [batch index, record index] of every watched source.
var _watch: Array[Vector2i] = []
var _cursor: int = 0
var _batched: bool = true
var _excluded: Dictionary = {}
## Mesh + materials -> mesh copy carrying those materials (MultiMesh has no surface
## overrides).
var _mesh_copies: Dictionary = {}
## PrimitiveMesh surface -> vertex format.
var _formats: Dictionary = {}


## Batches the static meshes below [param root] and returns the batcher (a child of
## root), or null when batching is off or found nothing worth doing.
static func batch(root: Node3D, exclude: Array = []) -> StaticBatcher:
	if not enabled or root == null:
		return null
	var b := StaticBatcher.new()
	b.name = "StaticBatches"
	b.top_level = true
	root.add_child(b)
	b.global_transform = Transform3D.IDENTITY
	for n in exclude:
		if is_instance_valid(n):
			b._excluded[n.get_instance_id()] = true
	b._build(root)
	if b._batches.is_empty():
		b.queue_free()
		return null
	return b


## Number of live cell batches and of the sources they draw (tests, perf readouts).
func stats() -> Vector2i:
	var cells: int = 0
	var sources: int = 0
	for b in _batches:
		if b.alive:
			cells += 1
			sources += (b.sources as Array).size()
	return Vector2i(cells, sources)


## Instance ids of the sources a live batch draws in their place (ShadowProxies gathers
## the batch, not these).
func batched_source_ids() -> Dictionary:
	var out: Dictionary = {}
	for b in _batches:
		if b.alive:
			for rec in b.sources:
				if is_instance_valid(rec[0]):
					out[(rec[0] as Object).get_instance_id()] = true
	return out


## A/B (tools/capture_compare.gd, tools/perf_probe.gd): draw the batches (on) or every
## source on its own (off). The watcher rests while off.
func set_batched(on: bool) -> void:
	_batched = on
	for i in _batches.size():
		var b: Dictionary = _batches[i]
		if not b.alive:
			continue
		(b.node as GeometryInstance3D).visible = on
		for rec in b.sources:
			if is_instance_valid(rec[0]):
				var gi := rec[0] as GeometryInstance3D
				RenderingServer.instance_set_visible(gi.get_instance(), gi.is_visible_in_tree() and not on)


## A/B: the cell batches at full detail at any distance (on) or with their LODs (off).
func set_full_detail(on: bool) -> void:
	for b in _batches:
		if b.alive and b.node is MeshInstance3D:
			(b.node as GeometryInstance3D).lod_bias = 1000.0 if on else 1.0


## Gives every source back its own draw and drops all batches.
func unbatch_all() -> void:
	for i in _batches.size():
		_unbatch(i)


func _exit_tree() -> void:
	# The chapter is going away with all its sources: nothing to restore.
	_batches.clear()
	_watch.clear()


func _process(_delta: float) -> void:
	if not _batched or _watch.is_empty():
		return
	var n: int = mini(CHECKS_PER_FRAME, _watch.size())
	for _k in n:
		_cursor = (_cursor + 1) % _watch.size()
		var w: Vector2i = _watch[_cursor]
		var b: Dictionary = _batches[w.x]
		if b.alive and _changed(b.sources[w.y]):
			_unbatch(w.x)
	# Unbatched cells leave dead entries; compact now and then.
	if _cursor == 0:
		_watch = _watch.filter(func(v: Vector2i) -> bool: return _batches[v.x].alive)


func _changed(rec: Array) -> bool:
	if not is_instance_valid(rec[0]):
		return true
	var gi := rec[0] as GeometryInstance3D
	if not gi.is_inside_tree():
		return true
	if not gi.global_transform.is_equal_approx(rec[1]) or gi.cast_shadow != rec[5] or gi.layers != rec[6] \
			or gi.material_override != rec[3] or gi.transparency != 0.0:
		return true
	if gi is MeshInstance3D:
		var mi := gi as MeshInstance3D
		if mi.mesh != rec[2]:
			return true
		var ov: Array = rec[4]
		for s in ov.size():
			if mi.get_surface_override_material(s) != ov[s]:
				return true
	return false


func _on_source_visibility_changed(batch_index: int) -> void:
	if _batched:
		_unbatch(batch_index)


func _on_source_exiting(batch_index: int) -> void:
	if is_inside_tree() and not is_queued_for_deletion():
		_unbatch.call_deferred(batch_index)


func _unbatch(i: int) -> void:
	if i >= _batches.size() or not _batches[i].alive:
		return
	var b: Dictionary = _batches[i]
	b.alive = false
	if is_instance_valid(b.node):
		(b.node as Node).queue_free()
	for rec in b.sources:
		if not is_instance_valid(rec[0]):
			continue
		var gi := rec[0] as GeometryInstance3D
		if gi.visibility_changed.is_connected(b.on_visibility):
			gi.visibility_changed.disconnect(b.on_visibility)
		if gi.tree_exiting.is_connected(b.on_exiting):
			gi.tree_exiting.disconnect(b.on_exiting)
		if gi.is_inside_tree():
			RenderingServer.instance_set_visible(gi.get_instance(), gi.is_visible_in_tree())


# --- building ---------------------------------------------------------------------

func _build(root: Node) -> void:
	var cands: Array[MeshInstance3D] = []
	_collect(root, cands)
	_gather_lights(root)
	# 1) MultiMesh groups: same mesh, materials, render flags and lights in one cell.
	var mm_groups: Dictionary = {}
	for mi in cands:
		var key: String = "%s|%s|%s|%s" % [_cell_key(mi), mi.mesh.get_instance_id(), _mats_key(mi), _light_key(mi)]
		if not mm_groups.has(key):
			mm_groups[key] = []
		mm_groups[key].append(mi)
	var taken: Dictionary = {}
	for key in mm_groups:
		var list: Array = mm_groups[key]
		if list.size() >= MIN_INSTANCES and _lights_ok(list):
			_add_multimesh(list)
			for mi in list:
				taken[mi.get_instance_id()] = true
	# 2) Merge the rest per cell + render flags + lights, one surface per material.
	var cells: Dictionary = {}
	for mi in cands:
		if taken.has(mi.get_instance_id()) or not _mergeable(mi):
			continue
		var key: String = "%s|%s" % [_cell_key(mi), _light_key(mi)]
		if not cells.has(key):
			cells[key] = []
		cells[key].append(mi)
	for key in cells:
		var list: Array = cells[key]
		if list.size() >= 2 and _lights_ok(list):
			_add_merged(list)


# --- per-object light limit ---------------------------------------------------------
# The Compatibility and Mobile renderers light each object with at most a few omni/spot
# lights (project setting rendering/limits/opengl/max_lights_per_object), picked by its
# box. A batch spans many pieces: it may only gather pieces that touch the same lights,
# and its own box must stay under the limit with headroom for lights that move or are
# made later (flares), else a fire's glow would go missing on some of them.

## Lights the limit keeps free for lights that move or appear after batching.
const LIGHT_HEADROOM: int = 2

## [center, radius] of every omni/spot light below the chapter root, shown or not (a
## hidden fire may be lit later).
var _lights: Array = []
var _light_limit: int = 0


func _gather_lights(root: Node) -> void:
	_lights.clear()
	_light_limit = 0
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		return # clustered lighting: no per-object limit
	_light_limit = int(ProjectSettings.get_setting("rendering/limits/opengl/max_lights_per_object", 8)) - LIGHT_HEADROOM
	for l in root.find_children("*", "Light3D", true, false):
		if l is OmniLight3D:
			_lights.append([(l as Node3D).global_position, (l as OmniLight3D).omni_range])
		elif l is SpotLight3D:
			_lights.append([(l as Node3D).global_position, (l as SpotLight3D).spot_range])


func _lights_touching(box: AABB) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in _lights.size():
		var c: Vector3 = _lights[i][0]
		var r: float = _lights[i][1]
		var q: Vector3 = c.clamp(box.position, box.end)
		if q.distance_squared_to(c) <= r * r:
			out.append(i)
	return out


func _world_box(mi: MeshInstance3D) -> AABB:
	return mi.global_transform * mi.get_aabb()


func _light_key(mi: MeshInstance3D) -> String:
	if _light_limit == 0:
		return ""
	return ",".join(Array(_lights_touching(_world_box(mi))).map(func(i): return str(i)))


func _lights_ok(list: Array) -> bool:
	if _light_limit == 0:
		return true
	var box: AABB = _world_box(list[0])
	for mi in list:
		box = box.merge(_world_box(mi))
	return _lights_touching(box).size() <= _light_limit


func _collect(node: Node, out: Array[MeshInstance3D]) -> void:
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
	if node is MeshInstance3D and _candidate(node as MeshInstance3D):
		out.append(node as MeshInstance3D)
	for c in node.get_children():
		_collect(c, out)


func _candidate(mi: MeshInstance3D) -> bool:
	var mesh: Mesh = mi.mesh
	if not (mesh is ArrayMesh or mesh is PrimitiveMesh) or mesh is PointMesh:
		return false
	if mesh.get_surface_count() == 0 or mi.skin != null \
			or (mesh is ArrayMesh and (mesh as ArrayMesh).get_blend_shape_count() > 0) or mi.transparency != 0.0 or mi.custom_aabb.has_volume() \
			or mi.visibility_range_end > 0.0 or mi.visibility_range_begin > 0.0 or mi.sorting_offset != 0.0 \
			or mi.lod_bias != 1.0 or mi.extra_cull_margin != 0.0 or not mi.is_visible_in_tree():
		return false
	for s in mesh.get_surface_count():
		if mi.get_active_material(s) == null or _format(mesh, s) & Mesh.ARRAY_FORMAT_BONES:
			return false
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return false
	for p in mi.get_property_list():
		if String(p.name).begins_with("instance_shader_parameters/"):
			return false
	return true


func _cell_key(mi: MeshInstance3D) -> String:
	var c: Vector3 = mi.global_transform * mi.get_aabb().get_center()
	return "%d,%d|%d|%d|%d" % [floori(c.x / CELL_SIZE), floori(c.z / CELL_SIZE),
		mi.cast_shadow, mi.layers, mi.gi_mode]


func _mats_key(mi: MeshInstance3D) -> String:
	var parts: PackedStringArray = []
	for s in mi.mesh.get_surface_count():
		parts.append(str(mi.get_active_material(s).get_instance_id()))
	return ",".join(parts)


func _mergeable(mi: MeshInstance3D) -> bool:
	var mesh: Mesh = mi.mesh
	# Mirrored pieces would need their triangle winding flipped once baked.
	if mi.global_transform.basis.determinant() <= 0.0:
		return false
	var tris: int = 0
	for s in mesh.get_surface_count():
		if not _world_space_material(mi.get_active_material(s)):
			return false
		if mesh is ArrayMesh:
			var am := mesh as ArrayMesh
			var n: int = am.surface_get_array_index_len(s)
			tris += (n if n > 0 else am.surface_get_array_len(s)) / 3
		else:
			var arr: Array = mesh.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			tris += ((idx as PackedInt32Array).size() if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return tris <= MAX_MERGE_TRIS


## Vertex format of a surface (PrimitiveMesh has no surface_get_format).
func _format(mesh: Mesh, s: int) -> int:
	if mesh is ArrayMesh:
		return (mesh as ArrayMesh).surface_get_format(s)
	var key: String = "%d:%d" % [mesh.get_instance_id(), s]
	if _formats.has(key):
		return _formats[key]
	var arr: Array = mesh.surface_get_arrays(s)
	var f: int = 0
	for pair in [[Mesh.ARRAY_NORMAL, Mesh.ARRAY_FORMAT_NORMAL], [Mesh.ARRAY_TANGENT, Mesh.ARRAY_FORMAT_TANGENT],
			[Mesh.ARRAY_COLOR, Mesh.ARRAY_FORMAT_COLOR], [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_FORMAT_TEX_UV],
			[Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_FORMAT_TEX_UV2], [Mesh.ARRAY_BONES, Mesh.ARRAY_FORMAT_BONES]]:
		if arr[pair[0]] != null:
			f |= pair[1]
	_formats[key] = f
	return f


func _world_space_material(m: Material) -> bool:
	if m is ShaderMaterial:
		var sm := m as ShaderMaterial
		return sm.shader != null and sm.next_pass == null and WORLD_SPACE_SHADERS.has(sm.shader.resource_path)
	if m is StandardMaterial3D:
		var std := m as StandardMaterial3D
		return std.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and std.next_pass == null \
			and std.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED and not std.grow \
			and not std.fixed_size and not std.use_point_size \
			and std.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED \
			and not std.normal_enabled and not std.heightmap_enabled and not std.anisotropy_enabled \
			and not std.clearcoat_enabled and not std.detail_enabled \
			and (not std.uv1_triplanar or std.uv1_world_triplanar) \
			and (not std.uv2_triplanar or std.uv2_world_triplanar)
	return false


func _record(gi: GeometryInstance3D) -> Array:
	var ov: Array = []
	if gi is MeshInstance3D:
		var mi := gi as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			ov.append(mi.get_surface_override_material(s))
	return [gi, gi.global_transform, (gi as MeshInstance3D).mesh, gi.material_override, ov, gi.cast_shadow, gi.layers]


func _adopt(node: GeometryInstance3D, sources: Array, like: MeshInstance3D) -> void:
	node.cast_shadow = like.cast_shadow
	node.layers = like.layers
	node.gi_mode = like.gi_mode
	add_child(node)
	var index: int = _batches.size()
	var on_visibility: Callable = _on_source_visibility_changed.bind(index)
	var on_exiting: Callable = _on_source_exiting.bind(index)
	var recs: Array = []
	for mi in sources:
		var gi := mi as GeometryInstance3D
		recs.append(_record(gi))
		_watch.append(Vector2i(index, recs.size() - 1))
		gi.visibility_changed.connect(on_visibility)
		gi.tree_exiting.connect(on_exiting)
		RenderingServer.instance_set_visible(gi.get_instance(), false)
	_batches.append({"node": node, "sources": recs, "alive": true,
		"on_visibility": on_visibility, "on_exiting": on_exiting})


func _add_multimesh(list: Array) -> void:
	var first: MeshInstance3D = list[0]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _mesh_with_materials(first)
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, (list[i] as Node3D).global_transform)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Batch_%s" % first.name
	mmi.multimesh = mm
	_adopt(mmi, list, first)


## The source mesh if its own materials are the active ones, else a copy that carries
## the active materials (the copy keeps the surfaces' LODs).
func _mesh_with_materials(mi: MeshInstance3D) -> Mesh:
	var mesh: Mesh = mi.mesh
	var same: bool = true
	for s in mesh.get_surface_count():
		if mi.get_active_material(s) != mesh.surface_get_material(s):
			same = false
			break
	if same:
		return mesh
	var key: String = "%d|%s" % [mesh.get_instance_id(), _mats_key(mi)]
	if not _mesh_copies.has(key):
		var copy: Mesh = mesh.duplicate()
		for s in copy.get_surface_count():
			copy.surface_set_material(s, mi.get_active_material(s))
		_mesh_copies[key] = copy
	return _mesh_copies[key]


func _add_merged(list: Array) -> void:
	# Material -> SurfaceTool gathering every surface using it, already in world space.
	var tools: Dictionary = {}
	var mats: Dictionary = {}
	for mi in list:
		var m: MeshInstance3D = mi
		var xf: Transform3D = m.global_transform
		for s in m.mesh.get_surface_count():
			var mat: Material = m.get_active_material(s)
			var key: String = "%d|%d" % [mat.get_instance_id(), _format(m.mesh, s) & ATTRIBUTE_MASK]
			if not tools.has(key):
				tools[key] = SurfaceTool.new()
				mats[key] = mat
			# SurfaceTool.append_from would transform the normals by the plain basis, which
			# tilts them on non-uniformly scaled pieces (flattened stones): bake the world
			# transform here and append with identity (it still offsets the indices).
			var tmp := ArrayMesh.new()
			tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _world_arrays(m.mesh, s, xf))
			(tools[key] as SurfaceTool).append_from(tmp, 0, Transform3D.IDENTITY)
	# The pieces' LODs (SurfaceMerger regenerates them) are regenerated for the cell too,
	# else a far cell would draw every house and wall at full detail.
	var had_lods: bool = false
	for mi in list:
		var rid: RID = (mi as MeshInstance3D).mesh.get_rid()
		if not (RenderingServer.mesh_get_surface(rid, 0).get("lods", []) as Array).is_empty():
			had_lods = true
			break
	var im := ImporterMesh.new()
	for key in tools:
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, (tools[key] as SurfaceTool).commit_to_arrays(), [], {}, mats[key])
	if had_lods:
		im.generate_lods(SurfaceMerger.LOD_NORMAL_MERGE_ANGLE, SurfaceMerger.LOD_NORMAL_SPLIT_ANGLE, [])
	var out: ArrayMesh = im.get_mesh()
	var node := MeshInstance3D.new()
	node.name = "Batch_cell"
	node.mesh = out
	_adopt(node, list, list[0])


## A surface's arrays with positions and normals in world space. Normals use the
## inverse transpose (renormalised) when the scale is not uniform; tangents are dropped
## (merged materials have no normal maps, see _world_space_material).
func _world_arrays(mesh: Mesh, s: int, xf: Transform3D) -> Array:
	var arr: Array = mesh.surface_get_arrays(s)
	arr[Mesh.ARRAY_VERTEX] = xf * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	arr[Mesh.ARRAY_TANGENT] = null
	var nrm = arr[Mesh.ARRAY_NORMAL]
	if nrm is PackedVector3Array:
		var sc: Vector3 = xf.basis.get_scale()
		if absf(sc.x - sc.y) < 1e-4 * absf(sc.x) and absf(sc.x - sc.z) < 1e-4 * absf(sc.x):
			arr[Mesh.ARRAY_NORMAL] = Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * (nrm as PackedVector3Array)
		else:
			var nb: Basis = xf.basis.inverse().transposed()
			var out := PackedVector3Array()
			out.resize((nrm as PackedVector3Array).size())
			var i: int = 0
			for n in (nrm as PackedVector3Array):
				out[i] = (nb * n).normalized()
				i += 1
			arr[Mesh.ARRAY_NORMAL] = out
	return arr


## Vertex attributes that must match for surfaces to share one SurfaceTool.
const ATTRIBUTE_MASK: int = Mesh.ARRAY_FORMAT_NORMAL \
	| Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2 \
	| Mesh.ARRAY_FORMAT_CUSTOM0 | Mesh.ARRAY_FORMAT_CUSTOM1 | Mesh.ARRAY_FORMAT_CUSTOM2 \
	| Mesh.ARRAY_FORMAT_CUSTOM3 | Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS
