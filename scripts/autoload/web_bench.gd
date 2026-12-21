extends Node

## Frame-time benchmark that also runs in the browser build, where tools/perf_probe.gd
## cannot (tools/ is not exported). Started by PerfOverlay only when asked for:
##   browser: index.html?bench=chapter1[&nobatch][&scale=1|2][&noart]
##   desktop: godot --path . -- --bench=chapter1 [--nobatch] [--scale=1|2] [--noart]
## Loads the chapter straight away (no menu, nothing saved), skips the intro, then
## measures a few seconds at the start and at up to three interactables, and prints
## one "BENCH" line per station and a "BENCH RESULT" line (to the browser console).
##  nobatch: the chapter as authored (no SurfaceMerger, StaticBatcher, CharacterBatcher)
##  scale:   fixed world render scale instead of the automatic one
##  noart:   style shader on every window pixel instead of once per art pixel
##  off=a,b: switch cost factors off for the whole run: sunshadow, lights, particles,
##           glow, outline, characters, smallshadows, fog, overlay, batching, shadow40
##           (sun shadows to 40 m), casters2m (no shadows from set pieces under 2 m),
##           physics30 (30 physics ticks per second), nocasters (empty sun shadow map),
##           proxies (ShadowProxies off: every piece casts its own shadow), charlod
##           (figures with full detail, not CharacterBatcher.base_lod_error), batchlod
##           (StaticBatcher cells at full detail at any distance), twins (GPU particles
##           as authored, no ParticleTwins), rest (off-screen figures posed every frame)
##  shot=/abs.png (desktop): with event, save the window image at the end
##  event=flare|idle: instead of the stations, fire the illumination flares (prologue) or
##           do nothing, and list every frame longer than HITCH_SEC in the next EVENT_SEC
##  proxycell=N: ShadowProxies merge the pieces of N m cells (default 0: one per piece)
##  ablate=a,b: instead of the stations, toggle each factor off and on in turn at the start
##           and print what it costs (frame and render CPU time), measured within this load

const CHAPTERS: Dictionary = {
	"prologue": "res://scenes/prologue/Prologue.tscn",
	"chapter1": "res://scenes/chapter1/Chapter1.tscn",
	"chapter2": "res://scenes/chapter2/Chapter2.tscn",
	"chapter3": "res://scenes/chapter3/Chapter3.tscn",
}
const WARMUP_SEC: float = 4.0
const MEASURE_SEC: float = 6.0
const MAX_STATIONS: int = 4
const ABLATE_SEC: float = 2.0
const ABLATE_REPS: int = 3
const EVENT_SEC: float = 14.0
const HITCH_SEC: float = 0.04

var _chapter: String = ""


## Bench parameters from the page URL or the command line, or {} if none.
static func requested() -> Dictionary:
	var out: Dictionary = {}
	if OS.has_feature("web"):
		var q: String = String(JavaScriptBridge.eval("window.location.search"))
		for part in q.trim_prefix("?").split("&", false):
			var kv: PackedStringArray = part.split("=")
			out[kv[0]] = kv[1] if kv.size() > 1 else ""
	else:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--"):
				var kv: PackedStringArray = arg.substr(2).split("=")
				out[kv[0]] = kv[1] if kv.size() > 1 else ""
	if not out.has("bench"):
		return {}
	return out


var _shot: String = ""


func start(params: Dictionary) -> void:
	_shot = String(params.get("shot", ""))
	_chapter = String(params.get("bench", "chapter1"))
	if not CHAPTERS.has(_chapter):
		_chapter = "chapter1"
	GameState.saving_disabled = true
	GameState.prologue_choice = "kelim"
	if params.has("nobatch"):
		SurfaceMerger.enabled = false
		StaticBatcher.enabled = false
		CharacterBatcher.enabled = false
		ShadowProxies.enabled = false
	if params.has("proxycell"):
		ShadowProxies.cell_size = float(params["proxycell"])
	if params.has("scale"):
		Engine.set_meta(&"fixed_render_scale", clampi(int(params["scale"]), 1, 2))
	_run.call_deferred(params)


func _run(params: Dictionary) -> void:
	var tree := get_tree()
	await tree.process_frame
	# The way the game loads a chapter (loading card, async build, shader warm-up).
	await SceneFader.change_scene(CHAPTERS[_chapter], SceneFader.DEFAULT_COLOR, 0.05)
	while SceneFader.is_busy():
		await tree.process_frame
	for _i in 6:
		await tree.process_frame
	var scene: Node = tree.current_scene
	_skip_intro(scene)
	if params.has("noart"):
		var ov: Node = scene.get_node_or_null("CozyStyleOverlay")
		if ov != null:
			ov.set("art_view_enabled", false)
	for what in String(params.get("off", "")).split(",", false):
		_switch(scene, what, false)
	if OS.has_feature("web"):
		# (Before the warm-up: a second WebGL context stalls a frame.) The adapter name below is masked by the browser; ask WebGL for the real one.
		print("BENCH gpu=%s" % str(JavaScriptBridge.eval("(function(){var g=document.createElement('canvas').getContext('webgl2');var e=g&&g.getExtension('WEBGL_debug_renderer_info');return e?g.getParameter(e.UNMASKED_RENDERER_WEBGL):'unknown';})()")))
	await _wait(WARMUP_SEC)
	print("BENCH %s renderer=%s adapter=%s window=%s batching=%s scale=%s art_view=%s off=%s" % [
		_chapter, RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(),
		tree.root.size, not params.has("nobatch"), params.get("scale", "auto"), not params.has("noart"), params.get("off", "-")])
	var stations: Array = [["start", null]]
	for z in tree.get_nodes_in_group("interactable"):
		if stations.size() >= MAX_STATIONS:
			break
		if z is Node3D and scene.is_ancestor_of(z):
			stations.append([String(z.name), (z as Node3D).global_position + Vector3(0.0, 0.2, 1.2)])
	var all: PackedFloat32Array = PackedFloat32Array()
	var draws_sum: float = 0.0
	# Where the frame goes: script/process and physics time (Performance monitors), and the
	# CPU / GPU time the renderer reports for the window, the world view and the art view.
	var vps: Array[RID] = [tree.root.get_viewport_rid()]
	var ov: Node = scene.get_node_or_null("CozyStyleOverlay")
	for key in ["_world_view", "_art_view"]:
		var v: Viewport = ov.get(key) as Viewport if ov != null else null
		if v != null:
			vps.append(v.get_viewport_rid())
	for v in vps:
		RenderingServer.viewport_set_measure_render_time(v, true)
	if params.has("event"):
		await _event(scene, String(params["event"]))
		print("BENCH DONE")
		if not OS.has_feature("web"):
			tree.quit()
		return
	if params.has("ablate"):
		await _ablate(scene, String(params["ablate"]).split(",", false), vps)
		print("BENCH DONE")
		if not OS.has_feature("web"):
			tree.quit()
		return
	var split := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	var split_n: int = 0
	for st in stations:
		if st[1] != null:
			_move_avin(scene, st[1])
			_skip_intro(scene)
			await _wait(1.5)
		var times: PackedFloat32Array = PackedFloat32Array()
		var draws: float = 0.0
		var t: float = 0.0
		while t < MEASURE_SEC:
			await tree.process_frame
			var dt: float = get_process_delta_time()
			times.append(dt)
			draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			split[1] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
			for v in vps:
				split[2] += RenderingServer.viewport_get_measured_render_time_cpu(v) / 1000.0
				split[3] += RenderingServer.viewport_get_measured_render_time_gpu(v) / 1000.0
			split_n += 1
			t += dt
		all.append_array(times)
		draws_sum += draws / float(times.size())
		var ovs: Node = scene.get_node_or_null("CozyStyleOverlay")
		print("BENCH %-24s %s  draws %d  scale %s" % [st[0], _stats(times), roundi(draws / float(times.size())), str(ovs.get("supersample")) if ovs != null else "-"])
	print("BENCH RESULT %s %s  draws %d" % [_chapter, _stats(all), roundi(draws_sum / float(stations.size()))])
	var n: float = maxf(float(split_n), 1.0)
	print("BENCH SPLIT %s physics %.2f ms  render-cpu %.2f ms  gpu %.2f ms" % [
		_chapter, split[1] / n * 1000.0, split[2] / n * 1000.0, split[3] / n * 1000.0])
	if not OS.has_feature("web"):
		tree.quit()


func _stats(times: PackedFloat32Array) -> String:
	var s: PackedFloat32Array = times.duplicate()
	s.sort()
	var sum: float = 0.0
	for v in s:
		sum += v
	var n: int = s.size()
	return "avg %.2f ms  median %.2f  p95 %.2f  fps %.1f" % [
		sum / n * 1000.0, s[n / 2] * 1000.0, s[mini(n - 1, int(n * 0.95))] * 1000.0, n / sum]


func _wait(sec: float) -> void:
	var t: float = 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()


## Switches one cost factor off (on=false) or back to how it was (on=true).
func _switch(scene: Node, what: String, on: bool) -> void:
	var nodes: Array[Node] = scene.find_children("*", "", true, false)
	match what:
		"sunshadow":
			for n in nodes:
				if n is DirectionalLight3D:
					_set_kept(n, &"shadow_enabled", on, false)
		"lights":
			for n in nodes:
				if n is OmniLight3D or n is SpotLight3D:
					_set_kept(n, &"visible", on, false)
		"particles":
			for n in nodes:
				if n is GPUParticles3D or n is CPUParticles3D:
					_set_kept(n, &"visible", on, false)
		"glow", "fog":
			for n in nodes:
				if n is WorldEnvironment and (n as WorldEnvironment).environment != null:
					_set_kept((n as WorldEnvironment).environment, &"glow_enabled" if what == "glow" else &"fog_enabled", on, false)
		"outline":
			for n in nodes:
				if n.name == "PixelOutlinePass":
					_set_kept(n, &"visible", on, false)
		"characters":
			for n in get_tree().get_nodes_in_group("characters"):
				if n is Node3D:
					_set_kept(n, &"visible", on, false)
		"smallshadows":
			for n in nodes:
				if n is GeometryInstance3D and (n as GeometryInstance3D).get_aabb().size.length() < 3.0:
					_set_kept(n, &"cast_shadow", on, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		"overlay":
			var ov: Node = scene.get_node_or_null("CozyStyleOverlay")
			if ov != null:
				_set_kept(ov, &"visible", on, false)
		"shadow40":
			for n in nodes:
				if n is DirectionalLight3D:
					_set_kept(n, &"directional_shadow_max_distance", on, 40.0)
		"casters2m":
			# No shadows from set pieces under 2 m (ChapterBase drops those under 1 m);
			# characters keep theirs. The static set is batched by shadow flag: rebuild it.
			var sb = scene.get("_static_batcher")
			if sb != null and is_instance_valid(sb):
				sb.call("unbatch_all")
				sb.queue_free()
			for n in nodes:
				if not (n is GeometryInstance3D) or n is MultiMeshInstance3D or n.name == "BatchMesh":
					continue
				var gi := n as GeometryInstance3D
				if _in_character(gi):
					continue
				var box: AABB = gi.global_transform * gi.get_aabb()
				if box.size[box.get_longest_axis_index()] < 2.0 and (gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or gi.has_meta(&"_bench_cast_shadow")):
					_set_kept(gi, &"cast_shadow", on, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			scene.set("_static_batcher", StaticBatcher.batch(scene, scene.get("_sway_nodes")))
		"nocasters":
			# The sun's shadow map drawn empty (the sun's lighting pass still runs).
			for n in nodes:
				if n is GeometryInstance3D:
					_set_kept(n, &"cast_shadow", on, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		"physics30":
			if not has_meta(&"_bench_ticks"):
				set_meta(&"_bench_ticks", Engine.physics_ticks_per_second)
			Engine.physics_ticks_per_second = int(get_meta(&"_bench_ticks")) if on else 30
		"charlod":
			# Off = the batched figures with the parts' full detail (no base LOD).
			var cb = scene.get("_character_batcher")
			if cb != null and is_instance_valid(cb):
				cb.call("set_full_detail", not on)
		"batchlod":
			# Off = StaticBatcher's cells at full detail at any distance.
			var sb = scene.get("_static_batcher")
			if sb != null and is_instance_valid(sb):
				sb.call("set_full_detail", not on)
		"rest":
			# Off = every figure takes its pose every frame, on screen or not.
			load("res://scripts/environment/character_batcher.gd").set("rest_offscreen", on)
		"twins":
			# Off = the GPU particle systems as authored (no CPU twins).
			var tw = scene.get("_particle_twins")
			if tw != null and is_instance_valid(tw):
				tw.call("set_twinned", on)
		"proxies":
			var sp = scene.get("_shadow_proxies")
			if sp != null and is_instance_valid(sp):
				sp.call("set_batched", on)
		"batching":
			for key in ["_static_batcher", "_character_batcher", "_shadow_proxies"]:
				var b = scene.get(key)
				if b != null and is_instance_valid(b):
					b.call("set_batched", on)


func _in_character(n: Node) -> bool:
	while n != null:
		if n.is_in_group("characters") or n is CharacterBody3D:
			return true
		n = n.get_parent()
	return false


## Sets [param prop] to [param off_value], remembering the value it had; on=true restores it.
func _set_kept(obj: Object, prop: StringName, on: bool, off_value: Variant) -> void:
	var key := StringName("_bench_" + prop)
	if not obj.has_meta(key):
		obj.set_meta(key, obj.get(prop))
	obj.set(prop, obj.get_meta(key) if on else off_value)


## Average frame time and render CPU time (ms) over [param sec] seconds.
func _sample(sec: float, vps: Array[RID]) -> Vector2:
	var t: float = 0.0
	var n: int = 0
	var cpu: float = 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()
		for v in vps:
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(v)
		n += 1
	return Vector2(t / float(n) * 1000.0, cpu / float(n))


## Triggers a scripted moment and lists the frames that took longer than HITCH_SEC.
func _event(scene: Node, what: String) -> void:
	match what:
		"idle":
			pass # nothing triggered: hitches the scene has by itself
		"flare":
			if scene.has_method("_fire_flare"):
				scene.call("_fire_flare", 0)
			else:
				print("BENCH event flare needs the prologue (bench=prologue)")
				return
	var t: float = 0.0
	var n: int = 0
	var hitches: PackedStringArray = PackedStringArray()
	var worst: float = 0.0
	# What entered the tree just before each long frame (new lights, fires, players...).
	var added: Array[String] = []
	var on_added := func(node: Node) -> void:
		added.append("%s(%s)" % [node.name, node.get_class()])
	get_tree().node_added.connect(on_added)
	var prev_added: Array[String] = []
	while t < EVENT_SEC:
		await get_tree().process_frame
		var dt: float = get_process_delta_time()
		t += dt
		n += 1
		worst = maxf(worst, dt)
		if dt > HITCH_SEC:
			hitches.append("%.2fs:%dms" % [t, roundi(dt * 1000.0)])
			if dt > 0.09:
				var names: Array[String] = prev_added + added
				print("BENCH HITCH %.2fs %d ms  new nodes: %s" % [t, roundi(dt * 1000.0), ", ".join(names.slice(0, 10)) if not names.is_empty() else "-"])
		prev_added = added.duplicate()
		added.clear()
	get_tree().node_added.disconnect(on_added)
	if not OS.has_feature("web") and _shot != "":
		get_viewport().get_texture().get_image().save_png(_shot)
	print("BENCH EVENT %s %s frames %d  worst %d ms  hitches(>%d ms) %d: %s" % [
		_chapter, what, n, roundi(worst * 1000.0), roundi(HITCH_SEC * 1000.0), hitches.size(), " ".join(hitches)])


## Each factor off for ABLATE_SEC between two baselines, ABLATE_REPS times, in one page
## load: browser timings drift too much between loads to compare separate runs.
func _ablate(scene: Node, cases: PackedStringArray, vps: Array[RID]) -> void:
	for what in cases:
		var df: Array[float] = []
		var dc: Array[float] = []
		var b0: Vector2 = await _sample(ABLATE_SEC, vps)
		for _k in ABLATE_REPS:
			_switch(scene, what, false)
			await _wait(0.3)
			var r: Vector2 = await _sample(ABLATE_SEC, vps)
			_switch(scene, what, true)
			await _wait(0.3)
			var b1: Vector2 = await _sample(ABLATE_SEC, vps)
			df.append(r.x - 0.5 * (b0.x + b1.x))
			dc.append(r.y - 0.5 * (b0.y + b1.y))
			b0 = b1
		df.sort()
		dc.sort()
		print("BENCH ABLATE %s %-12s frame %+.2f ms  render-cpu %+.2f ms  (base frame %.2f, render-cpu %.2f)" % [
			_chapter, what, df[df.size() / 2], dc[dc.size() / 2], b0.x, b0.y])


func _skip_intro(scene: Node) -> void:
	if scene == null:
		return
	var ct: Node = scene.get_node_or_null("ChapterTransition")
	if ct != null:
		for n in ["Veil", "Center"]:
			var c: CanvasItem = ct.get_node_or_null(n) as CanvasItem
			if c != null:
				c.visible = false
	var dlg: Node = scene.get_node_or_null("DialogueBox")
	if dlg != null and dlg.has_method("_close_dialogue"):
		dlg.call("_close_dialogue")
	GameState.is_transitioning = false
	GameState.is_dialogue_active = false


func _move_avin(scene: Node, pos: Vector3) -> void:
	var avin: Node3D = scene.get_node_or_null("Avin") as Node3D
	if avin != null:
		avin.global_position = pos
	var rig: Node3D = scene.get_node_or_null("CameraRig") as Node3D
	if rig != null and avin != null:
		rig.global_position = avin.global_position
