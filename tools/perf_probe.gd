extends SceneTree

## Render-cost probe: per chapter, what the gameplay camera draws at the start, at every
## interactable and along the walked route (Prologue). Prints draw calls, objects,
## primitives and frame time per station, plus a scene census (meshes, multimesh
## instances, lights, shadowed lights). Use the web renderer to see what the browser pays:
##   godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 \
##         --script res://tools/perf_probe.gd -- [--only=prologue] [--frames=60]
## Do not reference project class_name symbols here (see capture_screenshots.gd).

const CHAPTERS: Array = [
	["prologue", "res://scenes/prologue/Prologue.tscn"],
	["chapter1", "res://scenes/chapter1/Chapter1.tscn"],
	["chapter2", "res://scenes/chapter2/Chapter2.tscn"],
	["chapter3", "res://scenes/chapter3/Chapter3.tscn"],
]
const ROUTE_Z: Dictionary = {
	"prologue": [7.0, 1.5, -5.0, -12.0, -16.5, -21.0, -27.0, -33.0, -40.0, -47.0, -55.0, -63.5, -72.0, -82.0],
}

var _only: String = ""
var _frames: int = 60
var _summary: Array[String] = []
## --ablate: after the stations, toggle cost factors off one at a time at the worst station.
var _ablate: bool = false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.substr(7)
		elif arg == "--ablate":
			_ablate = true
		elif arg.begins_with("--frames="):
			_frames = int(arg.substr(9))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_run.call_deferred()


func _run() -> void:
	await _wait_frames(4)
	print("renderer: ", RenderingServer.get_current_rendering_method(), " / ", RenderingServer.get_video_adapter_name())
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.set("prologue_choice", "kelim")
	for entry in CHAPTERS:
		if _only != "" and _only != entry[0]:
			continue
		await _probe_chapter(entry[0], entry[1], gs)
	print("\n==== SUMMARY (avg / max over stations) ====")
	for s in _summary:
		print(s)
	quit(0)


func _probe_chapter(tag: String, path: String, gs: Node) -> void:
	if gs != null:
		gs.set("is_transitioning", false)
		gs.set("is_dialogue_active", false)
	change_scene_to_file(path)
	await _wait_frames(6)
	var scene: Node = current_scene
	await _skip_intro_and_dialogue(scene, gs)
	_hide_ui(scene)
	await _wait_frames(30)
	_census(tag, scene)

	var stations: Array = []  # [label, position or null]
	stations.append(["start", null])
	var seen: Array[Vector3] = []
	for z in get_nodes_in_group("interactable"):
		if not (z is Node3D and scene.is_ancestor_of(z)):
			continue
		var p: Vector3 = (z as Node3D).global_position
		var dup: bool = false
		for s in seen:
			if s.distance_to(p) < 4.0:
				dup = true
				break
		if not dup:
			seen.append(p)
			stations.append([String(z.name), p + Vector3(0.0, 0.2, 1.2)])
	if ROUTE_Z.has(tag) and scene.has_method("path_x"):
		for area in scene.find_children("*", "Area3D", true, false):
			if not (area as Area3D).is_in_group("interactable"):
				(area as Area3D).set_deferred("monitoring", false)
		var ground = scene.get("_ground")
		for rz in ROUTE_Z[tag]:
			var rx: float = float(scene.call("path_x", rz))
			var ry: float = float(ground.call("height", rx, rz)) if ground != null else 0.0
			stations.append(["route z=%.1f" % rz, Vector3(rx, ry + 0.2, rz)])

	var tot := [0.0, 0.0, 0.0, 0.0]
	var mx := [0.0, 0.0, 0.0, 0.0]
	for st in stations:
		if st[1] != null:
			_move_avin(scene, st[1])
		await _wait_frames(20)
		var r: Array = await _measure()
		print("  %-28s draws %5d  objs %5d  prims %8d  frame %6.2f ms   | visible d%5d o%5d p%8d | shadow d%5d o%5d p%8d" % [st[0], r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9]])
		for i in 4:
			tot[i] += r[i]
			mx[i] = maxf(mx[i], r[i])
	if _ablate:
		await _run_ablation(scene, stations)
	var n: float = float(stations.size())
	_summary.append("%-9s draws %5.0f / %5.0f  objs %5.0f / %5.0f  prims %8.0f / %8.0f  frame %5.2f / %5.2f ms" % [
		tag, tot[0] / n, mx[0], tot[1] / n, mx[1], tot[2] / n, mx[2], tot[3] / n, mx[3]])


func _run_ablation(scene: Node, stations: Array) -> void:
	# Worst station by draw calls.
	var worst: Array = stations[0]
	var worst_d: float = -1.0
	for st in stations:
		if st[1] != null:
			_move_avin(scene, st[1])
		await _wait_frames(10)
		var r: Array = await _measure()
		if r[0] > worst_d:
			worst_d = r[0]
			worst = st
	if worst[1] != null:
		_move_avin(scene, worst[1])
	await _wait_frames(10)
	print("  -- ablation at '%s' --" % worst[0])
	var all: Array[Node] = scene.find_children("*", "", true, false)
	var omni: Array = all.filter(func(n): return n is OmniLight3D or n is SpotLight3D)
	var suns: Array = all.filter(func(n): return n is DirectionalLight3D)
	var parts: Array = all.filter(func(n): return n is GPUParticles3D or n is CPUParticles3D)
	var geo: Array = all.filter(func(n): return n is GeometryInstance3D)
	var outline: Array = all.filter(func(n): return n.name == "PixelOutlinePass")
	var overlay: Node = scene.get_node_or_null("CozyStyleOverlay")
	var vp: Viewport = root
	var cases: Array = [
		["baseline", func(on): pass],
		["no sun shadows", func(on):
			for l in suns: l.shadow_enabled = on if l.get_meta(&"_probe_sh", false) else l.shadow_enabled],
		["no omni/spot shadows", func(on):
			for l in omni: l.shadow_enabled = on if l.get_meta(&"_probe_sh", false) else l.shadow_enabled],
		["no omni/spot lights", func(on):
			for l in omni: l.visible = on],
		["only 1st directional", func(on):
			for i in range(1, suns.size()): suns[i].visible = on],
		["no particles", func(on):
			for x in parts: x.visible = on],
		["no outline pass", func(on):
			for x in outline: x.visible = on],
		["no cozy overlay", func(on):
			if overlay != null: overlay.visible = on],
		["3D at 50% resolution", func(on):
			vp.scaling_3d_scale = 1.0 if on else 0.5],
		["3D at 50% + no sun shadows", func(on):
			vp.scaling_3d_scale = 1.0 if on else 0.5
			for l in suns: l.shadow_enabled = on if l.get_meta(&"_probe_sh", false) else l.shadow_enabled],
		["no shadows on small meshes", func(on):
			for g in geo:
				var gi := g as GeometryInstance3D
				if gi.get_aabb().size.length() < 3.0:
					gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF],
	]
	for l in suns + omni:
		l.set_meta(&"_probe_sh", (l as Light3D).shadow_enabled)
	var base: Array = []
	for c in cases:
		(c[1] as Callable).call(false)
		await _wait_frames(6)
		var r: Array = await _measure()
		(c[1] as Callable).call(true)
		if base.is_empty():
			base = r
		print("  %-34s draws %5d (%+5d)  prims %8d (%+8d)  frame %6.2f ms (%+6.2f)" % [c[0], r[0], r[0] - base[0], r[2], r[2] - base[2], r[3], r[3] - base[3]])
	await _wait_frames(4)


## Average draw calls, objects, primitives and frame time (ms) over _frames frames.
func _measure() -> Array:
	var d: float = 0.0
	var o: float = 0.0
	var p: float = 0.0
	var vp: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var pv := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var t0: int = Time.get_ticks_usec()
	for _i in _frames:
		await RenderingServer.frame_post_draw
		d += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		o += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		p += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		var k: int = 0
		for ty in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			pv[k] += RenderingServer.viewport_get_render_info(vp, ty, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			pv[k + 1] += RenderingServer.viewport_get_render_info(vp, ty, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
			pv[k + 2] += RenderingServer.viewport_get_render_info(vp, ty, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			k += 3
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0 / _frames
	var out: Array = [d / _frames, o / _frames, p / _frames, ms]
	for v in pv:
		out.append(v / _frames)
	return out


func _census(tag: String, scene: Node) -> void:
	var meshes: int = 0
	var tris: int = 0
	var mm_nodes: int = 0
	var mm_inst: int = 0
	var lights: int = 0
	var shadowed: int = 0
	var particles: int = 0
	var vis_range: int = 0
	var huge: Array[String] = []
	var heavy: Array = []
	var light_list: Array[String] = []
	for n in scene.find_children("*", "", true, false):
		if n is GeometryInstance3D and (n as GeometryInstance3D).visibility_range_end > 0.0:
			vis_range += 1
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).is_visible_in_tree():
			meshes += 1
			var mi := n as MeshInstance3D
			var t: int = _tri_count(mi.mesh)
			tris += t
			heavy.append([t, "%s<%s>" % [mi.name, mi.get_parent().name]])
			var a: AABB = mi.global_transform * mi.get_aabb()
			if a.size.length() > 60.0 and t > 5000:
				huge.append("%s (%d tris, %.0fm)" % [mi.name, t, a.size.length()])
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			mm_nodes += 1
			mm_inst += (n as MultiMeshInstance3D).multimesh.instance_count
		elif n is Light3D and (n as Light3D).is_visible_in_tree() and not (n is DirectionalLight3D):
			lights += 1
			var rng: float = (n as OmniLight3D).omni_range if n is OmniLight3D else (n as SpotLight3D).spot_range
			light_list.append("%s r%.0f%s" % [n.name, rng, " SHADOW" if (n as Light3D).shadow_enabled else ""])
			if (n as Light3D).shadow_enabled:
				shadowed += 1
		elif n is GPUParticles3D or n is CPUParticles3D:
			particles += 1
	print("\n== %s ==  meshes %d (%d tris)  multimesh %d nodes / %d instances  omni+spot %d (%d shadowed)  particles %d  with visibility_range %d" % [
		tag, meshes, tris, mm_nodes, mm_inst, lights, shadowed, particles, vis_range])
	heavy.sort_custom(func(a, b): return a[0] > b[0])
	var top: Array[String] = []
	for i in mini(15, heavy.size()):
		top.append("%s %d" % [heavy[i][1], heavy[i][0]])
	print("  heaviest meshes: ", ", ".join(top))
	print("  lights: ", ", ".join(light_list))
	for d in scene.find_children("*", "DirectionalLight3D", true, false):
		var dl := d as DirectionalLight3D
		print("  sun %s shadow=%s mode=%d max_dist=%.0f" % [dl.name, dl.shadow_enabled, dl.directional_shadow_mode, dl.directional_shadow_max_distance])
	if not huge.is_empty():
		print("  large meshes (>60m, >5k tris): ", ", ".join(huge))


func _tri_count(mesh: Mesh) -> int:
	var t: int = 0
	if mesh is ArrayMesh or mesh is PrimitiveMesh:
		for s in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
				t += (idx as PackedInt32Array).size() / 3
			elif arr[Mesh.ARRAY_VERTEX] is PackedVector3Array:
				t += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t


func _hide_ui(scene: Node) -> void:
	for n in scene.find_children("*", "CanvasLayer", true, false):
		if n.name != "CozyStyleOverlay":
			(n as CanvasLayer).visible = false
	var fader: Node = root.get_node_or_null("SceneFader")
	if fader is CanvasLayer:
		(fader as CanvasLayer).visible = false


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
