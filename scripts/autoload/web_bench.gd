extends Node

## Frame-time benchmark that also runs in the browser build, where tools/perf_probe.gd
## cannot (tools/ is not exported). Started by PerfOverlay only when asked for:
##   browser: index.html?bench=chapter1[&nobatch][&scale=1|2]
##   desktop: godot --path . -- --bench=chapter1 [--nobatch] [--scale=1|2]
## Loads the chapter straight away (no menu, nothing saved), skips the intro, then
## measures a few seconds at the start and at up to three interactables, and prints
## one "BENCH" line per station and a "BENCH RESULT" line (to the browser console).
##  nobatch: the chapter as authored (no SurfaceMerger, StaticBatcher, CharacterBatcher)
##  scale:   fixed world render scale instead of the automatic one

const CHAPTERS: Dictionary = {
	"prologue": "res://scenes/prologue/Prologue.tscn",
	"chapter1": "res://scenes/chapter1/Chapter1.tscn",
	"chapter2": "res://scenes/chapter2/Chapter2.tscn",
	"chapter3": "res://scenes/chapter3/Chapter3.tscn",
}
const WARMUP_SEC: float = 4.0
const MEASURE_SEC: float = 6.0
const MAX_STATIONS: int = 4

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


func start(params: Dictionary) -> void:
	_chapter = String(params.get("bench", "chapter1"))
	if not CHAPTERS.has(_chapter):
		_chapter = "chapter1"
	GameState.saving_disabled = true
	GameState.prologue_choice = "kelim"
	if params.has("nobatch"):
		SurfaceMerger.enabled = false
		StaticBatcher.enabled = false
		CharacterBatcher.enabled = false
	if params.has("scale"):
		Engine.set_meta(&"fixed_render_scale", clampi(int(params["scale"]), 1, 2))
	_run.call_deferred(params)


func _run(params: Dictionary) -> void:
	var tree := get_tree()
	await tree.process_frame
	tree.change_scene_to_file(CHAPTERS[_chapter])
	for _i in 6:
		await tree.process_frame
	var scene: Node = tree.current_scene
	_skip_intro(scene)
	await _wait(WARMUP_SEC)
	print("BENCH %s renderer=%s adapter=%s window=%s batching=%s scale=%s" % [
		_chapter, RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(),
		tree.root.size, not params.has("nobatch"), params.get("scale", "auto")])
	if OS.has_feature("web"):
		# The adapter name above is masked by the browser; ask WebGL for the real one.
		print("BENCH gpu=%s" % str(JavaScriptBridge.eval("(function(){var g=document.createElement('canvas').getContext('webgl2');var e=g&&g.getExtension('WEBGL_debug_renderer_info');return e?g.getParameter(e.UNMASKED_RENDERER_WEBGL):'unknown';})()")))
	var stations: Array = [["start", null]]
	for z in tree.get_nodes_in_group("interactable"):
		if stations.size() >= MAX_STATIONS:
			break
		if z is Node3D and scene.is_ancestor_of(z):
			stations.append([String(z.name), (z as Node3D).global_position + Vector3(0.0, 0.2, 1.2)])
	var all: PackedFloat32Array = PackedFloat32Array()
	var draws_sum: float = 0.0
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
			t += dt
		all.append_array(times)
		draws_sum += draws / float(times.size())
		print("BENCH %-24s %s  draws %d" % [st[0], _stats(times), roundi(draws / float(times.size()))])
	print("BENCH RESULT %s %s  draws %d" % [_chapter, _stats(all), roundi(draws_sum / float(stations.size()))])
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
