extends CanvasLayer

## Small frame-time readout for checking performance where tools/perf_probe.gd cannot
## run (the browser build, phones). Toggle with F3; in the browser also on from the start
## with ?perf in the page URL. Shows FPS, average and worst frame time over the last
## half second, draw calls, primitives and the 3D render size (CozyStyleOverlay's world
## view, else the window).

const SAMPLE_SEC: float = 0.5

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
	set_process(visible)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F3:
		visible = not visible
		set_process(visible)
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
	var wv := get_tree().current_scene.get_node_or_null("CozyStyleOverlay/WorldView") as SubViewport if get_tree().current_scene != null else null
	if wv != null and get_tree().root.disable_3d:
		size = wv.size
	_label.text = "%d fps  %.1f ms (worst %.1f)\ndraws %d  prims %dk\n3D %dx%d  %s" % [
		roundi(float(_frames) / _acc), avg_ms, _worst * 1000.0,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		size.x, size.y, RenderingServer.get_current_rendering_method()]
	_acc = 0.0
	_frames = 0
	_worst = 0.0
