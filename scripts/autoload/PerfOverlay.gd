extends CanvasLayer

## Small frame-time readout for checking performance where tools/perf_probe.gd cannot
## run (the browser build, phones). Toggle with F3; in the browser also on from the start
## with ?perf in the page URL. Shows FPS, average and worst frame time over the last
## half second, draw calls, primitives and the 3D render size (CozyStyleOverlay's world
## view, else the window).
## While it is shown, two A/B switches for measuring in the browser:
##  F4  the chapter's draw-call batching (CharacterBatcher, StaticBatcher) on / off
##  F5  world render scale: auto -> sharp 2x -> fast 1x -> auto

##  ?bench=chapter1 (browser) or -- --bench=chapter1 (desktop): see web_bench.gd

const SAMPLE_SEC: float = 0.5
const WEB_BENCH_PATH: String = "res://scripts/autoload/web_bench.gd"

var _label: Label = null
var _acc: float = 0.0
var _frames: int = 0
var _worst: float = 0.0


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(8.0, 8.0)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.85))
	_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
	_label.add_theme_constant_override("outline_size", 4)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	visible = false
	if OS.has_feature("web"):
		visible = bool(JavaScriptBridge.eval("new URLSearchParams(window.location.search).has('perf')"))
	var bench_requested: bool = false
	if OS.has_feature("web"):
		bench_requested = bool(JavaScriptBridge.eval("new URLSearchParams(window.location.search).has('bench')"))
	else:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--bench="):
				bench_requested = true
				break
	if bench_requested:
		var bench_script := load(WEB_BENCH_PATH) as Script
		if bench_script != null:
			var bench: Dictionary = bench_script.call("requested")
			if not bench.is_empty():
				visible = true
				var runner: Node = bench_script.new()
				runner.name = "WebBench"
				add_child(runner)
				runner.call("start", bench)
	set_process(visible)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_F3:
		visible = not visible
		set_process(visible)
		_reset()
	elif visible and key.physical_keycode == KEY_F4:
		var on: bool = not _batching()
		for b in _batchers():
			b.call("set_batched", on)
		_reset()
	elif visible and key.physical_keycode == KEY_F5:
		if not Engine.has_meta(&"fixed_render_scale"):
			Engine.set_meta(&"fixed_render_scale", 2)
		elif int(Engine.get_meta(&"fixed_render_scale")) == 2:
			Engine.set_meta(&"fixed_render_scale", 1)
		else:
			Engine.remove_meta(&"fixed_render_scale")
		_reset()


func _batchers() -> Array:
	var out: Array = []
	var scene: Node = get_tree().current_scene
	if scene != null:
		for prop in ["_character_batcher", "_static_batcher", "_shadow_proxies"]:
			var b = scene.get(prop)
			if b != null and is_instance_valid(b):
				out.append(b)
	return out


## The current chapter's batching state (a new chapter starts batched).
func _batching() -> bool:
	var list: Array = _batchers()
	return list.is_empty() or bool(list[0].get("_batched"))


func _reset() -> void:
	_acc = 0.0
	_frames = 0
	_worst = 0.0


func _process(delta: float) -> void:
	_acc += delta
	_frames += 1
	_worst = maxf(_worst, delta)
	if _acc < SAMPLE_SEC:
		return
	var avg_ms: float = _acc / float(_frames) * 1000.0
	var size: Vector2i = get_tree().root.size
	var ov: Node = get_tree().current_scene.get_node_or_null("CozyStyleOverlay") if get_tree().current_scene != null else null
	var wv := ov.get("_world_view") as SubViewport if ov != null else null
	if wv != null and get_tree().root.disable_3d:
		size = wv.size
	var scale: String = "auto"
	if Engine.has_meta(&"fixed_render_scale"):
		scale = "%dx" % int(Engine.get_meta(&"fixed_render_scale"))
	_label.text = "%d fps  %.1f ms (worst %.1f)\ndraws %d  prims %dk\n3D %dx%d  %s\n[F4] batching %s  [F5] scale %s" % [
		roundi(float(_frames) / _acc), avg_ms, _worst * 1000.0,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		size.x, size.y, RenderingServer.get_current_rendering_method(),
		"on" if _batching() else "off", scale]
	_acc = 0.0
	_frames = 0
	_worst = 0.0
