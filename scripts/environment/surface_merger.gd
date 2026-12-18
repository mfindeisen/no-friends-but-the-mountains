extends RefCounted
class_name SurfaceMerger

## Fewer draw calls for set pieces after WorldStyle has restyled them: in each mesh, the
## surfaces whose stylized_surface materials differ only in colour become one surface
## with the colour baked into the vertex colour (stylized_surface_vc.gdshader). A house
## model has 19 surfaces (four limestones, two plasters, timbers, kelîm wools...) and so
## 19 draws per pass (main and every shadow cascade); merged it needs about six. The
## look is unchanged.
##
## Surfaces with any other material are kept as they were, with the mesh's own material
## and the instance's override, so code that later swaps a material by name (Chapter I's
## lamp flame) still finds it. Merged meshes are shared by every instance using the same
## mesh and materials. They carry no LODs (a GLB's generated LODs are lost).

const VC_SHADER: Shader = preload("res://assets/shaders/stylized_surface_vc.gdshader")
## Only meshes where merging saves at least this many surfaces are rebuilt.
const MIN_SAVED_SURFACES: int = 2

## Off: merge_tree() does nothing (A/B comparisons; set before the chapter builds).
static var enabled: bool = true
## (mesh id + material ids) -> [ArrayMesh, Array of override materials per surface]
static var _mesh_cache: Dictionary = {}
## group key -> merged material, so all houses share their stone, plaster... material.
static var _material_cache: Dictionary = {}


static func clear_cache() -> void:
	_mesh_cache.clear()
	_material_cache.clear()


## Merges the meshes below [param root], skipping characters (like WorldStyle) and any
## node with the "no_surface_merge" meta, together with its children.
static func merge_tree(root: Node) -> void:
	if not enabled:
		return
	_walk(root)


static func _walk(node: Node) -> void:
	if node is CharacterBody3D or node.is_in_group("characters") or node.has_meta(&"no_surface_merge"):
		return
	if node is MeshInstance3D:
		_merge_instance(node as MeshInstance3D)
	for c in node.get_children():
		_walk(c)


static func _merge_instance(mi: MeshInstance3D) -> void:
	var mesh := mi.mesh as ArrayMesh
	if mesh == null or mi.material_override != null or mesh.get_surface_count() < MIN_SAVED_SURFACES + 1 or mesh.get_blend_shape_count() > 0:
		return
	var n: int = mesh.get_surface_count()
	var mats: Array[Material] = []
	var cache_key: String = str(mesh.get_instance_id())
	for i in n:
		var m: Material = mi.get_active_material(i)
		mats.append(m)
		cache_key += ":" + (str(m.get_instance_id()) if m != null else "-")
	if not _mesh_cache.has(cache_key):
		_mesh_cache[cache_key] = _build(mi, mesh, mats)
	var built: Array = _mesh_cache[cache_key]
	if built.is_empty():
		return
	var orig_overrides: Array = []
	for i in n:
		orig_overrides.append(mi.get_surface_override_material(i))
	mi.set_meta(&"_surface_merger_orig", [mesh, orig_overrides, built])
	mi.mesh = built[0]
	var overrides: Array = built[1]
	for i in overrides.size():
		mi.set_surface_override_material(i, overrides[i])


## A/B (tools/capture_compare.gd, tools/perf_probe.gd): show the merged (on) or the
## original meshes below [param root].
static func set_merged(root: Node, on: bool) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if not mi.has_meta(&"_surface_merger_orig"):
			continue
		var rec: Array = mi.get_meta(&"_surface_merger_orig")
		var m := mi as MeshInstance3D
		var src: Array = rec[2] if on else [rec[0], rec[1]]
		m.mesh = src[0]
		for i in (src[1] as Array).size():
			m.set_surface_override_material(i, src[1][i])


## [] if nothing worth merging, else [ArrayMesh, overrides per new surface].
static func _build(mi: MeshInstance3D, mesh: ArrayMesh, mats: Array[Material]) -> Array:
	var n: int = mesh.get_surface_count()
	var group_of: Array[String] = []
	var groups: Dictionary = {} # key -> Array of source surfaces
	for i in n:
		var key: String = _group_key(mats[i]) if mesh.surface_get_primitive_type(i) == Mesh.PRIMITIVE_TRIANGLES else ""
		group_of.append(key)
		if key != "":
			if not groups.has(key):
				groups[key] = []
			groups[key].append(i)
	var saved: int = 0
	for key in groups:
		saved += (groups[key] as Array).size() - 1
	if saved < MIN_SAVED_SURFACES:
		return []
	var out := ArrayMesh.new()
	var overrides: Array = []
	var done: Dictionary = {}
	for i in n:
		var key: String = group_of[i]
		if key == "":
			out.add_surface_from_arrays(mesh.surface_get_primitive_type(i), mesh.surface_get_arrays(i))
			out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(i))
			overrides.append(mi.get_surface_override_material(i))
			continue
		if done.has(key):
			continue
		done[key] = true
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _merged_arrays(mesh, groups[key], mats))
		var vc_mat: Material = _vc_material(key, mats[groups[key][0]] as ShaderMaterial)
		out.surface_set_material(out.get_surface_count() - 1, vc_mat)
		overrides.append(null)
	return [out, overrides]


## Merge key: stylized_surface materials by every parameter but the colour; "" = keep.
static func _group_key(m: Material) -> String:
	if not (m is ShaderMaterial) or (m as ShaderMaterial).shader != WorldStyle.SURFACE_SHADER:
		return ""
	var sm := m as ShaderMaterial
	if sm.render_priority != 0 or sm.next_pass != null:
		return ""
	var parts: PackedStringArray = []
	for p in ["detail_tex", "texel_m", "top_tint", "under_tint", "emission_color"]:
		var v = sm.get_shader_parameter(p)
		parts.append(str(v.get_instance_id()) if v is Object else str(v))
	return "|".join(parts)


static func _vc_material(key: String, src: ShaderMaterial) -> ShaderMaterial:
	if not _material_cache.has(key):
		var m := src.duplicate() as ShaderMaterial
		m.shader = VC_SHADER
		m.set_shader_parameter("albedo", Color.WHITE)
		_material_cache[key] = m
	return _material_cache[key]


## Vertex, normal and colour (each source surface's albedo) of [param surfaces], one
## index list. stylized_surface needs nothing else (no UVs, tangents or normal maps).
static func _merged_arrays(mesh: ArrayMesh, surfaces: Array, mats: Array[Material]) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for s in surfaces:
		var arr: Array = mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nrm = arr[Mesh.ARRAY_NORMAL]
		var base: int = verts.size()
		var albedo = (mats[s] as ShaderMaterial).get_shader_parameter("albedo")
		var col: Color = albedo if albedo is Color else Color(0.6, 0.6, 0.6)
		verts.append_array(v)
		if nrm is PackedVector3Array and (nrm as PackedVector3Array).size() == v.size():
			norms.append_array(nrm)
		else:
			var up := PackedVector3Array()
			up.resize(v.size())
			up.fill(Vector3.UP)
			norms.append_array(up)
		var c := PackedColorArray()
		c.resize(v.size())
		c.fill(col)
		cols.append_array(c)
		var si = arr[Mesh.ARRAY_INDEX]
		if si is PackedInt32Array and (si as PackedInt32Array).size() > 0:
			for k in (si as PackedInt32Array):
				idx.append(base + k)
		else:
			for k in v.size():
				idx.append(base + k)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_INDEX] = idx
	return out

