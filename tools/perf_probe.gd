extends SceneTree

## Render-cost probe: per chapter, what the gameplay camera draws at the start, at every
## interactable and along the walked route (Prologue). Prints draw calls, objects,
## primitives and frame time per station, plus a scene census (meshes, multimesh
## instances, lights, shadowed lights). Use the web renderer and --web to see what the
## browser pays (without --web the desktop settings apply, e.g. MSAA 2x, which roughly
## doubles the frame time on an Intel HD 520):
##   godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 \
##         --script res://tools/perf_probe.gd -- --web [--only=prologue] [--frames=60] \
##         [--ablate | --ablate-at=Station] [--ablate-base=Case] [--reps=3] [--size=1920x1080]
##         [--no-batch] [--scale=1|2] [--cases=name,part] [--proxy-cell=m]
## Frame times drift by up to ~30 % between runs (GPU clocks, heat): compare numbers from
## one run, which is what --ablate does (each case between two baselines).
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
## --size=WxH: window size (default 1280x720). Fill-rate costs grow with it.
var _size: Vector2i = Vector2i(1280, 720)
## --reps=N: each ablation case is measured N times, each time between two baselines.
var _reps: int = 3
## --ablate-at=Name: run the ablation at this station instead of the one with most draws.
var _ablate_at: String = ""
## --ablate-base=Case: keep this ablation case switched off for the whole ablation (e.g.
## "camera sees nothing (post only)" to break down the cost that does not depend on the scene).
var _ablate_base: String = ""
## --scale=1: measure the world view at one sample per art pixel (the automatic render
## scale's fast step, what weak GPUs run) instead of the sharp 2x.
var _scale: int = 2
## --cases=a,b: only the ablation cases whose name contains one of these (plus baseline).
var _cases: PackedStringArray = PackedStringArray()
## --web: apply the project's .web overrides the desktop run ignores (no MSAA, web
## shadow filter), so the numbers match what the browser build renders.
var _web: bool = false
var _shadow_q: int = 0
var _shadow_size: int = 4096


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.substr(7)
		elif arg == "--ablate":
			_ablate = true
		elif arg.begins_with("--frames="):
			_frames = int(arg.substr(9))
		elif arg.begins_with("--ablate-at="):
			_ablate_at = arg.substr(12)
			_ablate = true
		elif arg == "--web":
			_web = true
		elif arg.begins_with("--cases="):
			_cases = arg.substr(8).split(",", false)
		elif arg.begins_with("--scale="):
			_scale = clampi(int(arg.substr(8)), 1, 2)
		elif arg.begins_with("--ablate-base="):
			_ablate_base = arg.substr(14)
		elif arg == "--no-batch":
			# The chapters as authored: no SurfaceMerger, StaticBatcher, CharacterBatcher.
			for path in ["res://scripts/environment/surface_merger.gd", "res://scripts/environment/static_batcher.gd", "res://scripts/environment/character_batcher.gd", "res://scripts/environment/shadow_proxies.gd"]:
				load(path).set("enabled", false)
		elif arg.begins_with("--proxy-cell="):
			load("res://scripts/environment/shadow_proxies.gd").set("cell_size", float(arg.substr(13)))
		elif arg.begins_with("--reps="):
			_reps = maxi(1, int(arg.substr(7)))
		elif arg.begins_with("--size="):
			var wh: PackedStringArray = arg.substr(7).split("x")
			if wh.size() == 2:
				_size = Vector2i(int(wh[0]), int(wh[1]))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(_size)
	_shadow_q = int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality", 2))
	if _web:
		root.msaa_3d = int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d.web", 0)) as Viewport.MSAA
		_shadow_q = int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality.web", _shadow_q))
		RenderingServer.directional_soft_shadow_filter_set_quality(_shadow_q as RenderingServer.ShadowQuality)
	_shadow_size = int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 4096))
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# Sharp world view throughout: the overlay's automatic render scale would otherwise
	# react to the probe's own load.
	Engine.set_meta(&"fixed_render_scale", _scale)
	_run.call_deferred()


func _run() -> void:
	await _wait_frames(4)
	print("renderer: ", RenderingServer.get_current_rendering_method(), " / ", RenderingServer.get_video_adapter_name(), "  window ", root.size)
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
		var sb = scene.get("_static_batcher")
		var bs: String = ""
		if sb != null and is_instance_valid(sb):
			var v: Vector2i = sb.call("stats")
			bs = "  batched %d cells / %d meshes" % [v.x, v.y]
		var sp = scene.get("_shadow_proxies")
		if sp != null and is_instance_valid(sp):
			var w: Vector2i = sp.call("stats")
			bs += "  shadow proxies %d / %d pieces" % [w.x, w.y]
		print("  %-28s draws %5d  prims %8d  frame %6.2f ms  gpu %6.2f  render-cpu %5.2f%s" % [st[0], r[0], r[2], r[3], r[10], r[11], bs])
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
		if _ablate_at != "":
			if st[0] == _ablate_at:
				worst = st
			continue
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
	var cutaway: Array = geo.filter(func(n):
		var gi := n as GeometryInstance3D
		var m: Material = gi.get_surface_override_material(0) if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null and (gi as MeshInstance3D).get_surface_override_material_count() > 0 else null
		return m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path.contains("occlusion_cutaway"))
	var vp: Viewport = root
	var env: Environment = null
	for n in all:
		if n is WorldEnvironment and (n as WorldEnvironment).environment != null:
			env = (n as WorldEnvironment).environment
			break
	if env != null:
		env.set_meta(&"_probe_glow", env.glow_enabled)
		env.set_meta(&"_probe_fog", env.fog_enabled)
		env.set_meta(&"_probe_tm", env.tonemap_mode)
		env.set_meta(&"_probe_adj", env.adjustment_enabled)
		env.set_meta(&"_probe_bg", env.background_mode)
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
			for x in parts:
				if is_instance_valid(x): x.visible = on],
		["no outline pass", func(on):
			for x in outline: x.visible = on],
		["no overlay (3D at window size, no post)", func(on):
			if overlay != null: overlay.visible = on],
		["legacy: 3D at window size", func(on):
			if overlay != null: overlay.set("world_view_enabled", on)],
		["world view at 1x art (auto render scale's fast step)", func(on):
			Engine.set_meta(&"fixed_render_scale", _scale if on else 1)
			if overlay != null: overlay.set("supersample", _scale if on else 1)],
		["sun: 1 cascade (orthogonal)", func(on):
			for l in suns:
				(l as DirectionalLight3D).directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if on else DirectionalLight3D.SHADOW_ORTHOGONAL],
		["sun shadow filter: soft low", func(on):
			RenderingServer.directional_soft_shadow_filter_set_quality(_shadow_q if on else RenderingServer.SHADOW_QUALITY_SOFT_LOW)],
		["sun shadow filter: hard", func(on):
			RenderingServer.directional_soft_shadow_filter_set_quality(_shadow_q if on else RenderingServer.SHADOW_QUALITY_HARD)],
		["sun shadow atlas 2048", func(on):
			RenderingServer.directional_shadow_atlas_set_size(_shadow_size if on else 2048, true)],
		["cutaway meshes hidden", func(on):
			for x in cutaway: x.visible = on],
		["static set not batched (StaticBatcher off)", func(on):
			var sb = scene.get("_static_batcher")
			if sb != null and is_instance_valid(sb): sb.call("set_batched", on)],
		["off-screen figures posed every frame", func(on):
			load("res://scripts/environment/character_batcher.gd").set("rest_offscreen", on)],
		["GPU particles as authored (no CPU twins)", func(on):
			var tw = scene.get("_particle_twins")
			if tw != null and is_instance_valid(tw): tw.call("set_twinned", on)],
		["static batches at full detail (no LODs)", func(on):
			var sb = scene.get("_static_batcher")
			if sb != null and is_instance_valid(sb): sb.call("set_full_detail", not on)],
		["characters with full detail (no base LOD)", func(on):
			var cb = scene.get("_character_batcher")
			if cb != null and is_instance_valid(cb): cb.call("set_full_detail", not on)],
		["shadow proxies off (every piece casts its own)", func(on):
			var sp = scene.get("_shadow_proxies")
			if sp != null and is_instance_valid(sp): sp.call("set_batched", on)],
		["characters not skinned (CharacterBatcher off)", func(on):
			var cb = scene.get("_character_batcher")
			if cb != null and is_instance_valid(cb): cb.call("set_batched", on)],
		["neither merged nor batched", func(on):
			var cb = scene.get("_character_batcher")
			if cb != null and is_instance_valid(cb): cb.call("set_batched", on)
			var sb = scene.get("_static_batcher")
			if sb != null and is_instance_valid(sb): sb.call("set_batched", on)
			load("res://scripts/environment/surface_merger.gd").call("set_merged", scene, on)],
		["no glow", func(on):
			if env != null: env.glow_enabled = on and env.get_meta(&"_probe_glow", false)],
		["no fog", func(on):
			if env != null: env.fog_enabled = on and env.get_meta(&"_probe_fog", false)],
		["no tonemap / adjustments", func(on):
			if env != null:
				env.tonemap_mode = env.get_meta(&"_probe_tm", 0) if on else Environment.TONE_MAPPER_LINEAR
				env.adjustment_enabled = on and env.get_meta(&"_probe_adj", false)],
		["unshaded (debug draw)", func(on):
			var wv = overlay.get("_world_view") if overlay != null else null
			if wv != null: (wv as Viewport).debug_draw = Viewport.DEBUG_DRAW_DISABLED if on else Viewport.DEBUG_DRAW_UNSHADED],
		["camera sees nothing (post only)", func(on):
			var c: Camera3D = root.get_camera_3d()
			if c != null:
				if not c.has_meta(&"_probe_mask"): c.set_meta(&"_probe_mask", c.cull_mask)
				c.cull_mask = c.get_meta(&"_probe_mask") if on else 0],
		["sky -> clear colour", func(on):
			if env != null: env.background_mode = env.get_meta(&"_probe_bg", 0) if on else Environment.BG_CLEAR_COLOR],
		["style shader per window pixel (no art view)", func(on):
			if overlay != null: overlay.set("art_view_enabled", on)],
		["post shader off (plain copy)", func(on):
			var r = overlay.get("_rect") if overlay != null else null
			if r != null:
				if not (r as CanvasItem).has_meta(&"_probe_mat"): (r as CanvasItem).set_meta(&"_probe_mat", (r as CanvasItem).material)
				var plain := ShaderMaterial.new()
				plain.shader = Shader.new()
				plain.shader.code = "shader_type canvas_item; uniform sampler2D screen_texture : filter_nearest; void fragment() { COLOR = texture(screen_texture, SCREEN_UV); }"
				plain.set_shader_parameter("screen_texture", (overlay.get("_world_view") as Viewport).get_texture())
				overlay.set("art_view_enabled", on)
				(r as CanvasItem).material = (r as CanvasItem).get_meta(&"_probe_mat") if on else plain],
		["other canvas layers hidden (HUD, UI)", func(on):
			for n in root.find_children("*", "CanvasLayer", true, false):
				if n != overlay and is_instance_valid(n):
					if not n.has_meta(&"_probe_vis"): n.set_meta(&"_probe_vis", (n as CanvasLayer).visible)
					(n as CanvasLayer).visible = on and n.get_meta(&"_probe_vis")],
		["characters hidden", func(on):
			for n in scene.get_tree().get_nodes_in_group("characters"):
				if n is Node3D and is_instance_valid(n): (n as Node3D).visible = on],
		["characters cast no shadow", func(on):
			for n in scene.get_tree().get_nodes_in_group("characters"):
				if not is_instance_valid(n):
					continue
				for g in n.find_children("*", "GeometryInstance3D", true, false):
					if not g.has_meta(&"_probe_cs"): g.set_meta(&"_probe_cs", (g as GeometryInstance3D).cast_shadow)
					(g as GeometryInstance3D).cast_shadow = g.get_meta(&"_probe_cs") if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF],
		["glow + tonemap + adjustments off", func(on):
			if env != null:
				env.glow_enabled = on and env.get_meta(&"_probe_glow", false)
				env.tonemap_mode = env.get_meta(&"_probe_tm", 0) if on else Environment.TONE_MAPPER_LINEAR
				env.adjustment_enabled = on and env.get_meta(&"_probe_adj", false)],
		["world view LOD threshold x2", func(on):
			var wv = overlay.get("_world_view") if overlay != null else null
			if wv != null:
				if not (wv as Viewport).has_meta(&"_probe_lod"): (wv as Viewport).set_meta(&"_probe_lod", (wv as Viewport).mesh_lod_threshold)
				(wv as Viewport).mesh_lod_threshold = (wv as Viewport).get_meta(&"_probe_lod") * (1.0 if on else 2.0)],
		["world view MSAA as the project's (desktop 2x)", func(on):
			if overlay != null: overlay.set("msaa_with_supersampling", not on)],
		["no shadows on small meshes", func(on):
			for g in geo:
				if not is_instance_valid(g):
					continue
				var gi := g as GeometryInstance3D
				if gi.get_aabb().size.length() < 3.0:
					gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF],
	]
	for l in suns + omni:
		l.set_meta(&"_probe_sh", (l as Light3D).shadow_enabled)
	if not _cases.is_empty():
		cases = cases.filter(func(c: Array) -> bool:
			if c[0] == "baseline" or (_ablate_base != "" and (c[0] as String).begins_with(_ablate_base)):
				return true
			for k in _cases:
				if (c[0] as String).contains(k):
					return true
			return false)
	if _ablate_base != "":
		for c in cases:
			if (c[0] as String).begins_with(_ablate_base):
				print("  (kept off for the whole ablation: %s)" % c[0])
				(c[1] as Callable).call(false)
				cases.erase(c)
				break
		await _wait_frames(6)
	# Each case runs _reps times, each between two baseline measurements; the delta is
	# the median of (case - mean of its neighbouring baselines), so drift cancels out.
	var base: Array = []
	for c in cases:
		var deltas: Array[float] = []
		var gdeltas: Array[float] = []
		var r: Array = []
		var b0: Array = await _measure()
		if base.is_empty():
			base = b0
		for _k in _reps:
			(c[1] as Callable).call(false)
			await _wait_frames(6)
			r = await _measure()
			(c[1] as Callable).call(true)
			await _wait_frames(6)
			var b1: Array = await _measure()
			deltas.append(r[3] - 0.5 * (b0[3] + b1[3]))
			gdeltas.append(r[10] - 0.5 * (b0[10] + b1[10]))
			b0 = b1
		print("  %-34s draws %5d (%+5d)  prims %8d (%+8d)  frame %+6.2f ms  gpu %+6.2f ms  (spread %.2f)" % [c[0], r[0], r[0] - base[0], r[2], r[2] - base[2], _median(deltas), _median(gdeltas), deltas.max() - deltas.min()])
	await _wait_frames(4)


## Average draw calls, objects and primitives over _frames frames; frame time (ms) as
## the median frame interval, plus median GPU and CPU render times of the root viewport.
## Returns [draws, objs, prims, frame_ms, vis d/o/p, shadow d/o/p, gpu_ms, cpu_ms].
func _measure() -> Array:
	var d: float = 0.0
	var o: float = 0.0
	var p: float = 0.0
	var vp: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	# CozyStyleOverlay renders the world into its own SubViewport ("WorldView") and runs
	# the style shader in another one at the art grid ("ArtView").
	var ov: Node = current_scene.get_node_or_null("CozyStyleOverlay") if current_scene != null else null
	var wv_node: Viewport = ov.get("_world_view") as Viewport if ov != null else null
	var av_node: Viewport = ov.get("_art_view") as Viewport if ov != null else null
	var wv: RID = wv_node.get_viewport_rid() if wv_node != null else RID()
	var av: RID = av_node.get_viewport_rid() if av_node != null else RID()
	if wv.is_valid():
		RenderingServer.viewport_set_measure_render_time(wv, true)
	if av.is_valid():
		RenderingServer.viewport_set_measure_render_time(av, true)
	var info_vp: RID = wv if wv.is_valid() and root.disable_3d else vp
	var pv := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var times: Array[float] = []
	var gpu: Array[float] = []
	var cpu: Array[float] = []

	await RenderingServer.frame_post_draw
	var t0: int = Time.get_ticks_usec()
	for _i in _frames:
		await RenderingServer.frame_post_draw
		var t1: int = Time.get_ticks_usec()
		times.append(float(t1 - t0) / 1000.0)
		t0 = t1
		var g: float = RenderingServer.viewport_get_measured_render_time_gpu(vp)
		var c: float = RenderingServer.viewport_get_measured_render_time_cpu(vp)
		if wv.is_valid():
			g += RenderingServer.viewport_get_measured_render_time_gpu(wv)
			c += RenderingServer.viewport_get_measured_render_time_cpu(wv)
		if av.is_valid() and (av_node as SubViewport).render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			g += RenderingServer.viewport_get_measured_render_time_gpu(av)
			c += RenderingServer.viewport_get_measured_render_time_cpu(av)
		gpu.append(g)
		cpu.append(c)

		d += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		o += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		p += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		var k: int = 0
		for ty in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			pv[k] += RenderingServer.viewport_get_render_info(info_vp, ty, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			pv[k + 1] += RenderingServer.viewport_get_render_info(info_vp, ty, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
			pv[k + 2] += RenderingServer.viewport_get_render_info(info_vp, ty, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			k += 3
	var out: Array = [d / _frames, o / _frames, p / _frames, _median(times)]
	for v in pv:
		out.append(v / _frames)
	out.append(_median(gpu))
	out.append(_median(cpu))
	return out


func _median(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var v: Array[float] = values.duplicate()
	v.sort()
	return v[v.size() / 2]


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
