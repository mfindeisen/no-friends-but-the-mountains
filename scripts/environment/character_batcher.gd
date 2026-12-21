extends Node
class_name CharacterBatcher

## One draw per material for each character instead of one per body part, applied on
## top of the built chapter (the models, rigs and animators stay as authored). The rigs
## are rigid parts (head, torso, upper arms, forearms, thighs, shins, skirt panels...)
## hanging from pivots that HumanoidAnimator, the goat and cutscene code rotate. That is
## about 15 meshes and 20 to 50 surfaces per figure, and every one of them is drawn in
## the colour pass, the sun's light pass and each shadow cascade.
##
## Here each rig gets a Skeleton3D with one bone per pivot and per part and a single
## skinned mesh: every part's surfaces baked into the rest pose and bound rigidly
## (weight 1) to the part's bone, flat-colour surfaces sharing one palette material (see
## SurfaceMerger._palette_material: albedo, roughness and metallic exactly as before).
## Each frame the bones copy their nodes' local transforms, so the animation is the
## same. The original parts stay in the tree (names, scripts, attachments), only their
## render instances are hidden. If code later hides a part or swaps its material, that
## character goes back to drawing its parts.
##
## Rigs: GLB instances in the "characters" group or with a "Pelvis" pivot. Parts are the
## GLB's own meshes; anything attached later (carried kelîm, contact shadow) is left as is.

## Off: batch_tree() does nothing (A/B comparisons; set before the chapter builds).
static var enabled: bool = true

## Geometric error (m) of the detail the batched figures keep: the parts' finest LOD
## steps go below it (an art pixel is ~3.3 cm at the closest dialogue zoom in the default
## look, 1.25 cm in the finest HD look), and only the vertices still used are kept. The
## web renderer skins every vertex of every figure each frame, whatever LOD is drawn.
## 0 keeps the full detail.
static var base_lod_error: float = 0.012

## Figures outside the camera's view (with OFFSCREEN_MARGIN around them for their
## shadow) take their pose only every OFFSCREEN_EVERY frames: the bone copy is GDScript
## work per bone, and the web renderer re-skins every figure whose bones moved.
static var rest_offscreen: bool = true
const OFFSCREEN_EVERY: int = 8
const OFFSCREEN_MARGIN: float = 3.0

## Parts compared against how they were batched per frame (round robin).
const WATCH_PER_FRAME: int = 8

## Each rig: {root, skel, bones: Array[Node3D] (bone i follows node i), parts:
## Array[MeshInstance3D], records: Array (per part [visible, material_override,
## surface overrides]), nodes: Array[MeshInstance3D] (skinned meshes), alive,
## on_rehide: Callable}.
var _rigs: Array[Dictionary] = []
var _batched: bool = true
var _watch_rig: int = 0
var _watch_part: int = 0
var _frame: int = 0
## Rig signature (model, rest pose, parts and groups) -> {meshes: render flags ->
## ArrayMesh, skin}. Kept across chapters: Avîn, the villagers and the children come
## back in every chapter, and the geometry carries no materials.
static var _geometry_cache: Dictionary = {}
## Mesh instance id -> whether it came with LODs.
static var _has_lods: Dictionary = {}
## GLB path -> {NodePath from its root: the node's authored local transform}.
static var _defaults: Dictionary = {}


## Builds the skinned meshes for every rig below [param root]; returns the batcher (a
## child of root that updates the bones) or null if there was nothing to do.
static func batch_tree(root: Node) -> CharacterBatcher:
	if not enabled or root == null:
		return null
	var b := CharacterBatcher.new()
	b.name = "CharacterSkins"
	# After the animators (chapter _process, HumanoidAnimator) moved the pivots.
	b.process_priority = 900
	root.add_child(b)
	b._walk(root)
	if b._rigs.is_empty():
		b.queue_free()
		return null
	return b


static func is_rig_root(n: Node) -> bool:
	if not (n is Node3D) or not n.scene_file_path.ends_with(".glb"):
		return false
	return n.is_in_group("characters") or _find_prefix(n, "Pelvis") != null


static func _find_prefix(n: Node, prefix: String) -> Node:
	for c in n.get_children():
		if String(c.name).begins_with(prefix):
			return c
		var f: Node = _find_prefix(c, prefix)
		if f != null:
			return f
	return null


## Live rigs (tests, perf readouts).
func rig_count() -> int:
	var n: int = 0
	for r in _rigs:
		if r.alive:
			n += 1
	return n


## A/B (tools/capture_compare.gd, tools/perf_probe.gd): draw the skinned meshes (on)
## or the original parts (off).
func set_batched(on: bool) -> void:
	_batched = on
	for r in _rigs:
		if not r.alive:
			continue
		for mi in r.nodes:
			(mi as MeshInstance3D).visible = on
		for p in r.parts:
			if is_instance_valid(p) and (p as Node3D).is_inside_tree():
				RenderingServer.instance_set_visible((p as MeshInstance3D).get_instance(), (p as Node3D).is_visible_in_tree() and not on)


## A/B: the skinned meshes with the parts' full detail (on) or from base_lod_error (off).
func set_full_detail(on: bool) -> void:
	for r in _rigs:
		if not r.alive:
			continue
		for mi in r.nodes:
			if (mi as Object).has_meta(&"_lod_meshes"):
				(mi as MeshInstance3D).mesh = (mi as Object).get_meta(&"_lod_meshes")[1 if on else 0]


## Every character draws its parts again; the skinned meshes are dropped.
func unbatch_all() -> void:
	for i in _rigs.size():
		_unbatch(i)


func _exit_tree() -> void:
	_rigs.clear()


func _process(_delta: float) -> void:
	_frame += 1
	var planes: Array[Plane] = []
	if rest_offscreen:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			planes = cam.get_frustum()
	for i in _rigs.size():
		var r: Dictionary = _rigs[i]
		if not r.alive:
			continue
		if not is_instance_valid(r.root) or not is_instance_valid(r.skel):
			r.alive = false
			continue
		if not (r.root as Node3D).is_visible_in_tree():
			continue
		if not planes.is_empty() and (_frame + i) % OFFSCREEN_EVERY != 0 \
				and not _near_view(planes, (r.root as Node3D).global_position + Vector3(0.0, 0.9, 0.0)):
			continue
		var skel: Skeleton3D = r.skel
		var bones: Array = r.bones
		for b in bones.size():
			if not is_instance_valid(bones[b]):
				_unbatch(i)
				break
			skel.set_bone_pose(b, (bones[b] as Node3D).transform)
	_watch()


static func _near_view(planes: Array[Plane], p: Vector3) -> bool:
	for pl in planes:
		if pl.distance_to(p) > OFFSCREEN_MARGIN:
			return false
	return true


## A few parts per frame: still there, same visibility and materials as when batched.
func _watch() -> void:
	if _rigs.is_empty() or not _batched:
		return
	for _k in WATCH_PER_FRAME:
		_watch_rig %= _rigs.size()
		var r: Dictionary = _rigs[_watch_rig]
		if not r.alive or _watch_part >= (r.parts as Array).size():
			_watch_rig += 1
			_watch_part = 0
			continue
		if _part_changed(r.parts[_watch_part], r.records[_watch_part]):
			_unbatch(_watch_rig)
		_watch_part += 1


func _part_changed(obj: Object, rec: Array) -> bool:
	if not is_instance_valid(obj):
		return true
	var p := obj as MeshInstance3D
	if p.visible != rec[0] or p.material_override != rec[1]:
		return true
	var ov: Array = rec[2]
	for s in ov.size():
		if p.get_surface_override_material(s) != ov[s]:
			return true
	return false


func _unbatch(i: int) -> void:
	if i >= _rigs.size() or not _rigs[i].alive:
		return
	var r: Dictionary = _rigs[i]
	r.alive = false
	if is_instance_valid(r.skel):
		(r.skel as Node).queue_free()
	for p in r.parts:
		if not is_instance_valid(p):
			continue
		var mi := p as MeshInstance3D
		for sig in [mi.visibility_changed, mi.tree_entered]:
			if (sig as Signal).is_connected(r.on_rehide):
				(sig as Signal).disconnect(r.on_rehide)
		if mi.is_inside_tree():
			RenderingServer.instance_set_visible(mi.get_instance(), mi.is_visible_in_tree())
	if is_instance_valid(r.root):
		(r.root as Node).remove_meta(&"no_static_batch")


## Godot shows a part's render instance again whenever its visibility in the tree
## changes or it re-enters the tree (a whole figure revealed, reparented): hide it again.
func _rehide(i: int) -> void:
	if i >= _rigs.size() or not _rigs[i].alive or not _batched:
		return
	for p in _rigs[i].parts:
		if is_instance_valid(p) and (p as Node3D).is_inside_tree():
			RenderingServer.instance_set_visible((p as MeshInstance3D).get_instance(), false)


# --- building ---------------------------------------------------------------------

func _walk(node: Node) -> void:
	if node == self or node is CanvasItem or node is CanvasLayer or node is Viewport:
		return
	if node.has_meta(&"no_surface_merge"):
		return
	if is_rig_root(node):
		_batch_rig(node as Node3D)
		return
	for c in node.get_children():
		_walk(c)


func _batch_rig(root: Node3D) -> void:
	var parts: Array[MeshInstance3D] = []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.owner == root and _part_ok(mi, root):
			parts.append(mi)
	if parts.size() < 2:
		return
	# Bones: every pivot between the rig root and a part, parents before children.
	var bone_of: Dictionary = {}
	var bones: Array[Node3D] = []
	var parents: Array[int] = []
	for p in parts:
		# The part itself is a bone too: code moves some meshes directly (an upper arm
		# raised to carry something), not only their pivots.
		var chain: Array[Node3D] = []
		var n: Node = p
		while n != root:
			chain.push_front(n as Node3D)
			n = n.get_parent()
		for c in chain:
			if not bone_of.has(c.get_instance_id()):
				bone_of[c.get_instance_id()] = bones.size()
				bones.append(c)
				var par: Node = c.get_parent()
				parents.append(-1 if par == root else int(bone_of[par.get_instance_id()]))
	if bones.is_empty():
		return
	# Rest pose: the GLB's own (not however this figure is posed right now), so every
	# figure of a model shares one geometry; the bones take the live pose each frame.
	var defaults: Dictionary = _default_locals(root)
	var skel := Skeleton3D.new()
	skel.name = "BatchSkeleton"
	var rest_global: Array[Transform3D] = []
	for b in bones.size():
		var local: Transform3D = defaults.get(root.get_path_to(bones[b]), bones[b].transform)
		skel.add_bone("b%d_%s" % [b, bones[b].name])
		skel.set_bone_parent(b, parents[b])
		skel.set_bone_rest(b, local)
		skel.set_bone_pose(b, bones[b].transform)
		var g: Transform3D = local
		if parents[b] >= 0:
			g = rest_global[parents[b]] * g
		rest_global.append(g)
	var skin := Skin.new()
	for b in bones.size():
		skin.add_bind(b, rest_global[b].affine_inverse())

	# Surfaces by render flags, then by material group.
	var flag_groups: Dictionary = {}  # "cast|layers" -> {group key -> Array of entries}
	var had_lods: bool = false
	for p in parts:
		var bone: int = bone_of[p.get_instance_id()]
		var xf: Transform3D = rest_global[bone]
		var fkey: String = "%d|%d" % [p.cast_shadow, p.layers]
		if not flag_groups.has(fkey):
			flag_groups[fkey] = {}
		if not had_lods:
			var mid: int = p.mesh.get_instance_id()
			if not _has_lods.has(mid):
				_has_lods[mid] = not (RenderingServer.mesh_get_surface(p.mesh.get_rid(), 0).get("lods", []) as Array).is_empty()
			had_lods = _has_lods[mid]
		for s in p.mesh.get_surface_count():
			var mat: Material = p.get_active_material(s)
			var std_key: String = SurfaceMerger._standard_key(mat as StandardMaterial3D) if mat is StandardMaterial3D else ""
			var gkey: String = ("pal|" + std_key) if std_key != "" else ("mat|%d|%d" % [mat.get_instance_id() if mat != null else 0, p.mesh.surface_get_format(s) & ATTRIBUTE_MASK])
			if not flag_groups[fkey].has(gkey):
				flag_groups[fkey][gkey] = []
			flag_groups[fkey][gkey].append([p, s, xf, bone, mat])
	# Figures from one model in one rest pose share the geometry (and its LODs, the slow
	# part): only their palette materials differ, set per instance.
	var sig: String = root.scene_file_path
	for b in bones.size():
		sig += "|%s" % [rest_global[b]]
	for fkey in flag_groups:
		sig += "#" + fkey
		for gkey in flag_groups[fkey]:
			# The geometry depends on how surfaces are grouped, not on the materials.
			sig += "/P" if String(gkey).begins_with("pal|") else "/M"
			for e in flag_groups[fkey][gkey]:
				sig += ",%d:%d" % [(e[0] as MeshInstance3D).mesh.get_instance_id(), e[1]]
	if not _geometry_cache.has(sig):
		_geometry_cache[sig] = _build_geometry(flag_groups, had_lods, skin)
	var cached: Dictionary = _geometry_cache[sig]
	skin = cached.skin
	var nodes: Array[MeshInstance3D] = []
	for fkey in flag_groups:
		var mesh: ArrayMesh = cached.meshes[fkey]
		var mi := MeshInstance3D.new()
		mi.name = "BatchMesh"
		mi.mesh = mesh
		if (cached.full as Dictionary).has(fkey):
			mi.set_meta(&"_lod_meshes", [mesh, cached.full[fkey]])
		mi.skin = skin
		mi.skeleton = NodePath("..")
		# No custom AABB: Godot bounds skinned meshes by their bones' poses, and a
		# padded box would make the LOD pick a finer level (more triangles).
		var flags: PackedStringArray = String(fkey).split("|")
		mi.cast_shadow = int(flags[0]) as GeometryInstance3D.ShadowCastingSetting
		mi.layers = int(flags[1])
		var si: int = 0
		for gkey in flag_groups[fkey]:
			mi.set_surface_override_material(si, _group_material(gkey, flag_groups[fkey][gkey]))
			si += 1
		skel.add_child(mi)
		nodes.append(mi)
	root.add_child(skel)

	var index: int = _rigs.size()
	var on_rehide: Callable = _rehide.bind(index)
	var records: Array = []
	for p in parts:
		var ov: Array = []
		for s in p.mesh.get_surface_count():
			ov.append(p.get_surface_override_material(s))
		records.append([p.visible, p.material_override, ov])
		p.visibility_changed.connect(on_rehide)
		p.tree_entered.connect(on_rehide)
		RenderingServer.instance_set_visible(p.get_instance(), false)
	root.set_meta(&"no_surface_merge", true)
	root.set_meta(&"no_static_batch", true)
	_rigs.append({"root": root, "skel": skel, "bones": bones, "parts": parts,
		"records": records, "nodes": nodes, "alive": true, "on_rehide": on_rehide})


func _default_locals(root: Node3D) -> Dictionary:
	var path: String = root.scene_file_path
	if not _defaults.has(path):
		var d: Dictionary = {}
		var packed := load(path) as PackedScene
		if packed != null:
			var inst: Node = packed.instantiate()
			for n in inst.find_children("*", "Node3D", true, false):
				d[inst.get_path_to(n)] = (n as Node3D).transform
			inst.free()
		_defaults[path] = d
	return _defaults[path]


## One skinned ArrayMesh per render-flag group (surfaces in group order, LODs
## regenerated if the parts had them) and the skin, for _geometry_cache.
func _build_geometry(flag_groups: Dictionary, had_lods: bool, skin: Skin) -> Dictionary:
	var meshes: Dictionary = {}
	var full: Dictionary = {}
	for fkey in flag_groups:
		var im := ImporterMesh.new()
		for gkey in flag_groups[fkey]:
			var entries: Array = flag_groups[fkey][gkey]
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, _skinned_arrays(entries, String(gkey).begins_with("pal|")), [], {}, null)
		if had_lods:
			im.generate_lods(SurfaceMerger.LOD_NORMAL_MERGE_ANGLE, SurfaceMerger.LOD_NORMAL_SPLIT_ANGLE, [])
			if base_lod_error > 0.0:
				full[fkey] = im.get_mesh()
				im = _coarser_base(im, base_lod_error)
				im.generate_lods(SurfaceMerger.LOD_NORMAL_MERGE_ANGLE, SurfaceMerger.LOD_NORMAL_SPLIT_ANGLE, [])
		meshes[fkey] = im.get_mesh()
	return {"meshes": meshes, "full": full, "skin": skin}


## The same surfaces drawn from their coarsest LOD under [param error] (m), with only
## the vertices that LOD still uses (every per-vertex array remapped alike).
static func _coarser_base(im: ImporterMesh, error: float) -> ImporterMesh:
	var out := ImporterMesh.new()
	for s in im.get_surface_count():
		var arrays: Array = im.get_surface_arrays(s)
		var pick: int = -1
		for l in im.get_surface_lod_count(s):
			if im.get_surface_lod_size(s, l) <= error:
				pick = l
		if pick >= 0:
			arrays = _compact(arrays, im.get_surface_lod_indices(s, pick))
		out.add_surface(im.get_surface_primitive_type(s), arrays, [], {}, im.get_surface_material(s), im.get_surface_name(s))
	return out


static func _compact(arrays: Array, indices: PackedInt32Array) -> Array:
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var remap := PackedInt32Array()
	remap.resize(count)
	remap.fill(-1)
	var order := PackedInt32Array()
	var new_idx := PackedInt32Array()
	new_idx.resize(indices.size())
	for k in indices.size():
		var old: int = indices[k]
		if remap[old] < 0:
			remap[old] = order.size()
			order.append(old)
		new_idx[k] = remap[old]
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	for a in Mesh.ARRAY_MAX:
		var src = arrays[a]
		if a == Mesh.ARRAY_INDEX or src == null or not (typeof(src) >= TYPE_PACKED_BYTE_ARRAY and typeof(src) <= TYPE_PACKED_VECTOR4_ARRAY):
			continue
		var stride: int = src.size() / count
		var dst = src.duplicate()
		dst.resize(order.size() * stride)
		for i in order.size():
			var o: int = order[i] * stride
			for j in stride:
				dst[i * stride + j] = src[o + j]
		out[a] = dst
	out[Mesh.ARRAY_INDEX] = new_idx
	return out


func _group_material(gkey: String, entries: Array) -> Material:
	if not gkey.begins_with("pal|"):
		return entries[0][4]
	var mats: Array[Material] = []
	for e in entries:
		mats.append(e[4])
	return SurfaceMerger._palette_material(gkey, range(entries.size()), mats)


## A GLB part that is shown (with every pivot up to the rig root), plain triangles.
func _part_ok(mi: MeshInstance3D, root: Node3D) -> bool:
	var mesh := mi.mesh as ArrayMesh
	if mesh == null or mesh.get_surface_count() == 0 or mi.skin != null or mesh.get_blend_shape_count() > 0 \
			or mi.transparency != 0.0 or mi.visibility_range_end > 0.0:
		return false
	for s in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES or mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_BONES:
			return false
	var n: Node = mi
	while n != root:
		if n is Node3D and not (n as Node3D).visible:
			return false
		n = n.get_parent()
	return true


## The entries' vertices in the skeleton's rest space, normals rotated alike (inverse
## transpose for non-uniform scale), each vertex bound with weight 1 to its part's
## bone. Palette groups get UVs at their slot's texel (like SurfaceMerger); other groups
## keep the source UVs and colours. Mirrored parts get their winding flipped.
func _skinned_arrays(entries: Array, palette: bool) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var cols := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var idx := PackedInt32Array()
	var first: Array = (entries[0][0] as MeshInstance3D).mesh.surface_get_arrays(entries[0][1])
	var keep_uv: bool = not palette and first[Mesh.ARRAY_TEX_UV] != null
	var keep_uv2: bool = not palette and first[Mesh.ARRAY_TEX_UV2] != null
	var keep_col: bool = not palette and first[Mesh.ARRAY_COLOR] != null
	var slot: int = 0
	for e in entries:
		var arr: Array = (e[0] as MeshInstance3D).mesh.surface_get_arrays(e[1])
		var xf: Transform3D = e[2]
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var count: int = v.size()
		var base: int = verts.size()
		verts.append_array(xf * v)
		var nrm = arr[Mesh.ARRAY_NORMAL]
		if nrm is PackedVector3Array and (nrm as PackedVector3Array).size() == count:
			var sc: Vector3 = xf.basis.get_scale()
			if absf(sc.x - sc.y) < 1e-4 * absf(sc.x) and absf(sc.x - sc.z) < 1e-4 * absf(sc.x):
				norms.append_array(Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * (nrm as PackedVector3Array))
			else:
				var nb: Basis = xf.basis.inverse().transposed()
				for n in (nrm as PackedVector3Array):
					norms.append((nb * n).normalized())
		else:
			var up := PackedVector3Array()
			up.resize(count)
			up.fill(Vector3.UP)
			norms.append_array(up)
		if palette:
			var uv := PackedVector2Array()
			uv.resize(count)
			uv.fill(Vector2((float(slot) + 0.5) / float(entries.size()), 0.5))
			uvs.append_array(uv)
		else:
			if keep_uv:
				uvs.append_array(_or_fill2(arr[Mesh.ARRAY_TEX_UV], count))
			if keep_uv2:
				uv2s.append_array(_or_fill2(arr[Mesh.ARRAY_TEX_UV2], count))
			if keep_col:
				var c = arr[Mesh.ARRAY_COLOR]
				if c is PackedColorArray and (c as PackedColorArray).size() == count:
					cols.append_array(c)
				else:
					var w := PackedColorArray()
					w.resize(count)
					w.fill(Color.WHITE)
					cols.append_array(w)
		slot += 1
		bones.append_array(_repeat_i([e[3], 0, 0, 0], count))
		weights.append_array(_repeat_f([1.0, 0.0, 0.0, 0.0], count))
		var si = arr[Mesh.ARRAY_INDEX]
		var flip: bool = xf.basis.determinant() < 0.0
		if si is PackedInt32Array and (si as PackedInt32Array).size() > 0:
			var src: PackedInt32Array = si
			if flip:
				for t in range(0, src.size() - 2, 3):
					idx.append(base + src[t])
					idx.append(base + src[t + 2])
					idx.append(base + src[t + 1])
			else:
				for k in src:
					idx.append(base + k)
		else:
			for t in range(0, count - 2, 3):
				idx.append(base + t)
				idx.append(base + (t + 1 if not flip else t + 2))
				idx.append(base + (t + 2 if not flip else t + 1))
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	if palette or keep_uv:
		out[Mesh.ARRAY_TEX_UV] = uvs
	if keep_uv2:
		out[Mesh.ARRAY_TEX_UV2] = uv2s
	if keep_col:
		out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_BONES] = bones
	out[Mesh.ARRAY_WEIGHTS] = weights
	out[Mesh.ARRAY_INDEX] = idx
	return out


## [param quad] repeated [param count] times, by doubling (no per-vertex loop).
func _repeat_i(quad: Array, count: int) -> PackedInt32Array:
	var a := PackedInt32Array(quad)
	while a.size() < count * 4:
		a.append_array(a)
	a.resize(count * 4)
	return a


func _repeat_f(quad: Array, count: int) -> PackedFloat32Array:
	var a := PackedFloat32Array(quad)
	while a.size() < count * 4:
		a.append_array(a)
	a.resize(count * 4)
	return a


func _or_fill2(a, count: int) -> PackedVector2Array:
	if a is PackedVector2Array and (a as PackedVector2Array).size() == count:
		return a
	var z := PackedVector2Array()
	z.resize(count)
	return z


## Vertex attributes that must match for surfaces of one material to share a surface.
const ATTRIBUTE_MASK: int = Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2 | Mesh.ARRAY_FORMAT_COLOR
