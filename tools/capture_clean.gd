extends SceneTree

## "Clean look" screenshots: every chapter without any shader.
##  * the post-process overlay (CozyStyleOverlay) and the camera's ink outline are hidden
##  * every ShaderMaterial on a mesh becomes a plain StandardMaterial3D in its base
##    colour (terrain: its vertex colours); pure shader effects (smoke, glints,
##    searchlight beams) are hidden, flames become flat unshaded orange
## Per chapter it captures a top-down orthographic map, an oblique overview, the
## gameplay camera at every interactable and at the ROUTE_STATIONS along the walked route.
## Do not reference project class_name symbols here (see capture_screenshots.gd).
##
## Run with:
##   godot --path . --script res://tools/capture_clean.gd -- --no-save --out=/abs/dir

const CHAPTERS: Array = [
	["prologue", "res://scenes/prologue/Prologue.tscn"],
	["chapter1", "res://scenes/chapter1/Chapter1.tscn"],
	["chapter2", "res://scenes/chapter2/Chapter2.tscn"],
	["chapter3", "res://scenes/chapter3/Chapter3.tscn"],
]
const HIDE_SHADERS: Array[String] = ["outline", "smoke", "searchlight", "moon_glint", "dither"]
const FLAME_SHADERS: Array[String] = ["flame", "ember"]
## Extra stations along the walked route (z along the route, label), for chapters whose scene
## has path_x(z) / slope_y(z): the gameplay camera with Avîn standing on the trail there.
const ROUTE_STATIONS: Dictionary = {
	"prologue": [
		[7.0, "courtyard"], [1.5, "spring"], [-5.0, "lower_lane"], [-12.0, "lane_bend"],
		[-16.5, "gule_wall"], [-21.0, "orchard_gate"], [-27.0, "upper_lane"], [-33.0, "mizgeft"],
		[-40.0, "pickup"], [-47.0, "pass_entry"], [-55.0, "pass_oaks"], [-63.5, "farewell_cairn"],
		[-72.0, "high_pass"], [-82.0, "pass_mouth"],
	],
}
const COLOR_PARAMS: Array[String] = ["albedo", "water_color", "mid_color", "deep_color", "char_color", "glint_color"]

var _out_dir: String = "user://screenshots_clean"
var _only: String = ""
var _mat_cache: Dictionary = {}
## Meshes that had occlusion_cutaway (the shader hid them when in the way).
var _cutaway_meshes: Array[GeometryInstance3D] = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	_run.call_deferred()


func _run() -> void:
	await _wait_frames(4)
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.set("prologue_choice", "kelim")
	for entry in CHAPTERS:
		var tag: String = entry[0]
		if _only != "" and _only != tag:
			continue
		await _capture_chapter(tag, entry[1], gs)
	print("Clean screenshots saved to: ", ProjectSettings.globalize_path(_out_dir))
	quit(0)


func _capture_chapter(tag: String, path: String, gs: Node) -> void:
	_mat_cache.clear()
	_cutaway_meshes.clear()
	if gs != null:
		gs.set("is_transitioning", false)
		gs.set("is_dialogue_active", false)
	change_scene_to_file(path)
	await _wait_frames(6)
	var scene: Node = current_scene
	await _skip_intro_and_dialogue(scene, gs)
	_hide_ui(scene)
	_strip_shaders(scene)
	await _wait_frames(10)
	# Shaders added later (e.g. lazily built fx) get stripped too.
	_strip_shaders(scene)

	var bounds: AABB = _world_bounds(scene)
	print(tag, " bounds: ", bounds)
	for g in _cutaway_meshes:
		g.visible = true
	await _snap_map(scene, bounds, "%s_00_map_topdown.png" % tag, true)
	await _snap_map(scene, bounds, "%s_01_overview_oblique.png" % tag, false)

	await _snap("%s_02_start.png" % tag)
	var zones: Array = []
	for z in get_nodes_in_group("interactable"):
		if z is Node3D and scene.is_ancestor_of(z):
			zones.append(z)
	var idx: int = 3
	var seen: Array[Vector3] = []
	for z in zones:
		var p: Vector3 = (z as Node3D).global_position
		var dup: bool = false
		for s in seen:
			if s.distance_to(p) < 4.0:
				dup = true
				break
		if dup:
			continue
		seen.append(p)
		_move_avin(scene, p + Vector3(0.0, 0.2, 1.2))
		await _wait_frames(20)
		_strip_shaders(scene)
		_update_cutaways(scene)
		await _wait_frames(2)
		await _snap("%s_%02d_%s.png" % [tag, idx, String(z.name).to_snake_case()])
		idx += 1

	if ROUTE_STATIONS.has(tag) and scene.has_method("path_x"):
		# Story triggers stay quiet while Avîn is teleported along the route.
		for area in scene.find_children("*", "Area3D", true, false):
			if not (area as Area3D).is_in_group("interactable"):
				(area as Area3D).set_deferred("monitoring", false)
		await _wait_frames(2)
		for st in ROUTE_STATIONS[tag]:
			var rz: float = st[0]
			var ry: float = float(scene.call("slope_y", rz)) if scene.has_method("slope_y") else 0.0
			var ground = scene.get("_ground")
			var rx: float = float(scene.call("path_x", rz))
			if ground != null:
				ry = float(ground.call("height", rx, rz))
			_move_avin(scene, Vector3(rx, ry + 0.2, rz))
			await _wait_frames(20)
			_strip_shaders(scene)
			_update_cutaways(scene)
			await _wait_frames(2)
			await _snap("%s_%02d_route_%s.png" % [tag, idx, st[1]])
			idx += 1


## Union of the terrain grids (GroundKit marks them), else of all visible meshes.
## Stand-in for the cutaway shader: hide cutaway meshes between camera and Avîn.
func _update_cutaways(scene: Node) -> void:
	var cam: Camera3D = scene.get_viewport().get_camera_3d()
	var avin: Node3D = scene.get_node_or_null("Avin") as Node3D
	if cam == null or avin == null:
		return
	var from: Vector3 = cam.global_position
	var to: Vector3 = avin.global_position + Vector3(0, 0.9, 0)
	for g in _cutaway_meshes:
		if not is_instance_valid(g):
			continue
		var a: AABB = g.global_transform * g.get_aabb()
		g.visible = not (a.intersects_segment(from, to) and not a.has_point(to))


func _world_bounds(scene: Node) -> AABB:
	var out := AABB()
	var have: bool = false
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta(&"voxel_heightfield"):
			var g = mi.get_meta(&"voxel_heightfield")
			var a := AABB(Vector3(g.x_min, -5.0, g.z_min), Vector3(g.x_max - g.x_min, 10.0, g.z_max - g.z_min))
			out = a if not have else out.merge(a)
			have = true
	if have:
		return out
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var a: AABB = m.global_transform * m.get_aabb()
		if a.size.length() > 400.0:
			continue
		out = a if not have else out.merge(a)
		have = true
	return out


func _snap_map(scene: Node, bounds: AABB, filename: String, topdown: bool) -> void:
	var cam := Camera3D.new()
	cam.far = 2000.0
	scene.add_child(cam)
	var center: Vector3 = bounds.get_center()
	var aspect: float = 16.0 / 9.0
	var env: Environment = null
	var fog_was: bool = false
	var vfog_was: bool = false
	var we: Node = scene.find_child("WorldEnvironment", true, false)
	if we != null:
		env = we.get("environment")
	if env != null:
		fog_was = env.fog_enabled
		vfog_was = env.volumetric_fog_enabled
		env.fog_enabled = false
		env.volumetric_fog_enabled = false
	if topdown:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = maxf(bounds.size.z, bounds.size.x / aspect) * 1.04
		cam.global_position = Vector3(center.x, center.y + 300.0, center.z)
		cam.look_at(center, Vector3(0, 0, -1))
	else:
		cam.fov = 40.0
		var span: float = maxf(bounds.size.x, bounds.size.z)
		cam.global_position = center + Vector3(0.0, span * 0.75, span * 0.95)
		cam.look_at(center, Vector3.UP)
	cam.make_current()
	await _wait_frames(8)
	await _snap(filename)
	if env != null:
		env.fog_enabled = fog_was
		env.volumetric_fog_enabled = vfog_was
	var rig_cam: Camera3D = scene.get_node_or_null("CameraRig/Camera3D") as Camera3D
	if rig_cam != null:
		rig_cam.make_current()
	cam.queue_free()
	await _wait_frames(2)


func _hide_ui(scene: Node) -> void:
	for n in ["CozyStyleOverlay", "HUD", "DialogueBox", "InventoryOverlay", "SettingsPauseMenu", "ChapterTransition"]:
		var c: Node = scene.get_node_or_null(n)
		if c != null and c.has_method("hide"):
			c.call("hide")
	for n in scene.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	var fader: Node = root.get_node_or_null("SceneFader")
	if fader is CanvasLayer:
		(fader as CanvasLayer).visible = false


# ------------------------------------------------------------------ shader stripping

func _strip_shaders(node: Node) -> void:
	if node is GeometryInstance3D:
		_strip_geometry(node as GeometryInstance3D)
	for c in node.get_children():
		_strip_shaders(c)


func _strip_geometry(gi: GeometryInstance3D) -> void:
	if gi.material_overlay != null:
		gi.material_overlay = null
	if gi.material_override != null:
		var r = _convert(gi.material_override, gi)
		if r is bool:
			gi.visible = false
			return
		gi.material_override = r
	if gi is MeshInstance3D:
		var mi := gi as MeshInstance3D
		if mi.mesh == null:
			return
		for s in range(mi.mesh.get_surface_count()):
			var m: Material = mi.get_surface_override_material(s)
			if m == null:
				m = mi.mesh.surface_get_material(s)
			if m == null:
				continue
			var r = _convert(m, mi, s)
			if r is bool:
				mi.visible = false
				return
			if r != m:
				mi.set_surface_override_material(s, r)
	elif gi is GPUParticles3D:
		var gp := gi as GPUParticles3D
		for i in range(gp.draw_passes):
			var dm: Mesh = gp.get_draw_pass_mesh(i)
			if dm == null:
				continue
			for s in range(dm.get_surface_count()):
				var m: Material = dm.surface_get_material(s)
				if m is ShaderMaterial:
					var r = _convert(m, null)
					if r is bool:
						gp.visible = false
						return
					gp.material_override = r


## Returns a plain material, the input unchanged, or `true` meaning "hide this".
func _convert(m: Material, gi: GeometryInstance3D, surface: int = -1) -> Variant:
	if m is StandardMaterial3D or m is ORMMaterial3D:
		var bm := m as BaseMaterial3D
		if bm.next_pass == null and not bm.rim_enabled:
			return m
		var key: int = m.get_instance_id()
		if not _mat_cache.has(key):
			var c := bm.duplicate() as BaseMaterial3D
			c.next_pass = null
			c.rim_enabled = false
			_mat_cache[key] = c
		return _mat_cache[key]
	if not (m is ShaderMaterial):
		return m
	var sm := m as ShaderMaterial
	var spath: String = sm.shader.resource_path.get_file() if sm.shader != null else ""
	if spath.contains("cutaway") and gi != null and not _cutaway_meshes.has(gi):
		_cutaway_meshes.append(gi)
	for h in HIDE_SHADERS:
		if spath.contains(h):
			return true
	var vcol: bool = spath.contains("terrain") or _has_vertex_colors(gi, surface)
	var key2: String = "%d|%s" % [sm.get_instance_id(), vcol]
	if _mat_cache.has(key2):
		return _mat_cache[key2]
	var out := StandardMaterial3D.new()
	out.roughness = 0.9
	for f in FLAME_SHADERS:
		if spath.contains(f):
			out.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			out.albedo_color = Color(1.0, 0.55, 0.15)
			_mat_cache[key2] = out
			return out
	var col := Color(0.7, 0.7, 0.7)
	if spath.contains("terrain"):
		# Mean tone of ground_detail.png, which the shader multiplies over the vertex colours.
		col = Color(0.81, 0.76, 0.70)
	for p in COLOR_PARAMS:
		var v = sm.get_shader_parameter(p)
		if v is Color:
			col = v
			break
	out.albedo_color = col
	if vcol:
		out.vertex_color_use_as_albedo = true
	# Sprite-like shaders (tufts): keep their texture as a cut-out.
	if sm.shader != null and not spath.contains("terrain"):
		for u in sm.shader.get_shader_uniform_list():
			if u.get("hint_string", "") == "Texture2D" or u.get("type", 0) == TYPE_OBJECT:
				var t = sm.get_shader_parameter(u["name"])
				if t is Texture2D and (spath.contains("tuft") or spath.contains("sprite")):
					out.albedo_texture = t
					out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					out.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					break
	if spath.contains("river") or spath.contains("puddle"):
		out.roughness = 0.15
		out.metallic_specular = 0.8
	if spath.contains("cull") or spath.contains("tuft") or spath.contains("foliage"):
		out.cull_mode = BaseMaterial3D.CULL_DISABLED
	var em = sm.get_shader_parameter("emission_color")
	if em is Color and (em as Color).get_luminance() > 0.001:
		out.emission_enabled = true
		out.emission = em
	_mat_cache[key2] = out
	return out


func _has_vertex_colors(gi: GeometryInstance3D, surface: int) -> bool:
	if not (gi is MeshInstance3D) or surface < 0:
		return false
	var mesh: Mesh = (gi as MeshInstance3D).mesh
	if mesh is ArrayMesh:
		return ((mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR) != 0
	return false


# ------------------------------------------------------------------ helpers (as capture_screenshots.gd)

func _skip_intro_and_dialogue(scene: Node, gs: Node) -> void:
	if scene == null:
		return
	var ct: Node = scene.get_node_or_null("ChapterTransition")
	if ct != null:
		for n in ["Veil", "Center"]:
			var c: CanvasItem = ct.get_node_or_null(n) as CanvasItem
			if c != null:
				c.visible = false
	var dlg: Node = scene.get_node_or_null("DialogueBox")
	if dlg != null:
		dlg.call("_close_dialogue")
	if gs != null:
		gs.set("is_transitioning", false)
		gs.set("is_dialogue_active", false)
	await _wait_frames(4)


func _move_avin(scene: Node, pos: Vector3) -> void:
	var avin: Node3D = scene.get_node_or_null("Avin") as Node3D
	if avin != null:
		avin.global_position = pos
	var rig: Node3D = scene.get_node_or_null("CameraRig") as Node3D
	if rig != null and avin != null:
		rig.global_position = avin.global_position


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		push_warning("Could not capture image for " + filename)
		return
	var target: String = ProjectSettings.globalize_path(_out_dir).path_join(filename)
	img.save_png(target)
	print("Captured ", target)
