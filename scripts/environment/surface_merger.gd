extends RefCounted
class_name SurfaceMerger

## Fewer draw calls, applied on top of the built chapter (the scenes and models stay as
## authored): in each mesh, the surfaces whose materials differ only in colour become
## one surface with the colour baked into the vertex colour. A house model has 19
## surfaces (four limestones, two plasters, timbers, kelîm wools...) and so 19 draws per
## pass (main and every shadow cascade); merged it needs about six. A villager's head
## has 13 flat-colour surfaces (skin, hair, serpoş, coins...), merged one or two.
##  - stylized_surface (WorldStyle set pieces) -> stylized_surface_vc.gdshader
##  - untextured opaque StandardMaterial3D (characters' rim-lit cloth, skin, eyes and
##    gold coins, plain GLB colours) -> the same material reading albedo, roughness and
##    metallic per merged surface from a tiny palette texture (one texel per surface,
##    nearest filtered), since those differ between the surfaces
## The look is unchanged. Meshes that had LODs (GLB imports) get theirs regenerated.
##
## Surfaces with any other material (textures, transparency, emission) are kept as they
## were, with the mesh's own material and the instance's override, so code that later
## swaps a material by name (Chapter I's lamp flame) still finds it. Merged meshes are
## shared by every instance using the same mesh and materials.

const VC_SHADER: Shader = preload("res://assets/shaders/stylized_surface_vc.gdshader")
## Only meshes where merging saves at least this many surfaces are rebuilt.
const MIN_SAVED_SURFACES: int = 2
## ImporterMesh.generate_lods angles, the importer's defaults.
const LOD_NORMAL_MERGE_ANGLE: float = 60.0
const LOD_NORMAL_SPLIT_ANGLE: float = 25.0
## StandardMaterial3D properties left out of the merge key.
const STANDARD_KEY_SKIP: Array[String] = ["albedo_color", "roughness", "metallic", "resource_name", "resource_path", "resource_local_to_scene", "resource_scene_unique_id", "script"]

## Off: merge_tree() does nothing (A/B comparisons; set before the chapter builds).
static var enabled: bool = true
## (mesh id + material ids) -> [ArrayMesh, Array of override materials per surface]
static var _mesh_cache: Dictionary = {}
## group key -> merged material, so all houses share their stone, plaster... material.
static var _material_cache: Dictionary = {}
## StandardMaterial3D instance id -> its merge key (reading the property list is slow).
static var _standard_key_cache: Dictionary = {}


static func clear_cache() -> void:
	_mesh_cache.clear()
	_material_cache.clear()
	_standard_key_cache.clear()


## Merges the meshes below [param root] (characters included: run it after their
## recolouring and WorldStyle.stylize_character), skipping any node with the
## "no_surface_merge" meta, together with its children.
static func merge_tree(root: Node) -> void:
	if not enabled:
		return
	_walk(root)


static func _walk(node: Node) -> void:
	if node.has_meta(&"no_surface_merge") or node is Skeleton3D:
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
	# Imported meshes come with LODs; regenerate them for the merged mesh, else every
	# villager and house would draw its full detail at any distance.
	var had_lods: bool = not (RenderingServer.mesh_get_surface(mesh.get_rid(), 0).get("lods", []) as Array).is_empty()
	var im := ImporterMesh.new()
	var overrides: Array = []
	var done: Dictionary = {}
	for i in n:
		var key: String = group_of[i]
		if key == "":
			im.add_surface(mesh.surface_get_primitive_type(i), mesh.surface_get_arrays(i), [], {}, mesh.surface_get_material(i))
			overrides.append(mi.get_surface_override_material(i))
			continue
		if done.has(key):
			continue
		done[key] = true
		var src: Array = groups[key]
		var mat: Material = _palette_material(key, src, mats) if mats[src[0]] is StandardMaterial3D else _vc_material(key, mats[src[0]])
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, _merged_arrays(mesh, src, mats), [], {}, mat)
		overrides.append(null)
	if had_lods:
		im.generate_lods(LOD_NORMAL_MERGE_ANGLE, LOD_NORMAL_SPLIT_ANGLE, [])
	var out: ArrayMesh = im.get_mesh()
	return [out, overrides]


## Merge key: materials of one kind by every parameter but the colour; "" = keep.
static func _group_key(m: Material) -> String:
	if m is StandardMaterial3D:
		return _standard_key(m as StandardMaterial3D)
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


## Untextured, opaque, non-emissive StandardMaterial3D: every stored property but the
## albedo colour, roughness and metallic (which the palette carries) and the name goes
## into the key. Textured materials need their own UVs; emission is left alone because
## code toggles emissive surfaces by material name (lamp flames).
static func _standard_key(m: StandardMaterial3D) -> String:
	var id: int = m.get_instance_id()
	if not _standard_key_cache.has(id):
		_standard_key_cache[id] = _compute_standard_key(m)
	return _standard_key_cache[id]


static func _compute_standard_key(m: StandardMaterial3D) -> String:
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.vertex_color_use_as_albedo \
			or m.emission_enabled or m.next_pass != null or m.render_priority != 0 \
			or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or m.grow or m.use_point_size:
		return ""
	var parts: PackedStringArray = ["std"]
	for p in m.get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_STORAGE) or STANDARD_KEY_SKIP.has(p.name):
			continue
		var v = m.get(p.name)
		if v is Texture:
			return ""
		parts.append(str(v.get_instance_id()) if v is Object else str(v))
	return "|".join(parts)


static func _vc_material(key: String, src: Material) -> Material:
	if not _material_cache.has(key):
		var m := src.duplicate() as ShaderMaterial
		m.shader = VC_SHADER
		m.set_shader_parameter("albedo", Color.WHITE)
		_material_cache[key] = m
	return _material_cache[key]


## The group's StandardMaterial3D with albedo, roughness and metallic taken from two
## N x 1 palette textures (texel k = source surface k, see _merged_arrays' UVs): the
## albedo texel is sampled as sRGB like albedo_color, roughness and metallic as data and
## multiplied by 1.0, so every surface keeps its exact values (to 1/255).
static func _palette_material(key: String, surfaces: Array, mats: Array[Material]) -> Material:
	var n: int = surfaces.size()
	var albedo := PackedByteArray()
	var data := PackedByteArray()
	var pkey: String = key
	for s in surfaces:
		var m := mats[s] as StandardMaterial3D
		var c: Color = m.albedo_color
		albedo.append_array([c.r8, c.g8, c.b8, 255])
		data.append_array([roundi(m.roughness * 255.0), roundi(m.metallic * 255.0), 0, 255])
		pkey += "|%s/%.3f/%.3f" % [c.to_html(false), m.roughness, m.metallic]
	if _material_cache.has(pkey):
		return _material_cache[pkey]
	var sm := (mats[surfaces[0]] as StandardMaterial3D).duplicate() as StandardMaterial3D
	sm.albedo_color = Color(1.0, 1.0, 1.0, sm.albedo_color.a)
	sm.albedo_texture = ImageTexture.create_from_image(Image.create_from_data(n, 1, false, Image.FORMAT_RGBA8, albedo))
	var data_tex := ImageTexture.create_from_image(Image.create_from_data(n, 1, false, Image.FORMAT_RGBA8, data))
	sm.roughness = 1.0
	sm.roughness_texture = data_tex
	sm.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	sm.metallic = 1.0
	sm.metallic_texture = data_tex
	sm.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sm.texture_repeat = false
	sm.uv1_scale = Vector3.ONE
	sm.uv1_offset = Vector3.ZERO
	_material_cache[pkey] = sm
	return sm


static func _albedo_of(m: Material) -> Color:
	if m is StandardMaterial3D:
		return (m as StandardMaterial3D).albedo_color
	var albedo = (m as ShaderMaterial).get_shader_parameter("albedo")
	return albedo if albedo is Color else Color(0.6, 0.6, 0.6)


## Vertex, normal, colour (each source surface's albedo, for stylized_surface_vc) and UV
## (the centre of source surface k's palette texel, for StandardMaterial3D groups) of
## [param surfaces], one index list. Neither needs tangents or the source UVs.
static func _merged_arrays(mesh: ArrayMesh, surfaces: Array, mats: Array[Material]) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var palette: bool = mats[surfaces[0]] is StandardMaterial3D
	var slot: int = 0
	for s in surfaces:
		var arr: Array = mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nrm = arr[Mesh.ARRAY_NORMAL]
		var base: int = verts.size()
		var col: Color = _albedo_of(mats[s])
		verts.append_array(v)
		if nrm is PackedVector3Array and (nrm as PackedVector3Array).size() == v.size():
			norms.append_array(nrm)
		else:
			var up := PackedVector3Array()
			up.resize(v.size())
			up.fill(Vector3.UP)
			norms.append_array(up)
		if palette:
			var uv := PackedVector2Array()
			uv.resize(v.size())
			uv.fill(Vector2((float(slot) + 0.5) / float(surfaces.size()), 0.5))
			uvs.append_array(uv)
		else:
			var c := PackedColorArray()
			c.resize(v.size())
			c.fill(col)
			cols.append_array(c)
		slot += 1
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
	if palette:
		out[Mesh.ARRAY_TEX_UV] = uvs
	else:
		out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_INDEX] = idx
	return out

