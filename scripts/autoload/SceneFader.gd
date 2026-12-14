extends CanvasLayer

## Persistent fade veil that survives scene changes.
## Godot frees the old scene and adds the new one a frame later; without this veil the
## empty frame (and the first frames while shaders compile) flash the clear colour.
## Every chapter / menu change goes through change_scene() so the screen stays covered
## from the old scene's last frame until the new scene's own opening veil is drawn.

## Warm soot black (#14110F), the same as the chapter cards (ChapterTransition.VEIL_COLOR).
const DEFAULT_COLOR := Color(0.0784, 0.0667, 0.0588, 1.0)
const SETTLE_FRAMES: int = 3

var _veil: ColorRect
var _busy: bool = false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_veil = ColorRect.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.color = Color(DEFAULT_COLOR, 0.0)
	_veil.visible = false
	add_child(_veil)


func is_busy() -> bool:
	return _busy


## Fade to `color`, swap to `path`, hold until the new scene has rendered, then fade back out.
func change_scene(path: String, color: Color = DEFAULT_COLOR, fade_in: float = 0.45, fade_out: float = 0.55) -> void:
	await _cover_and_run(func() -> void: get_tree().change_scene_to_file(path), color, fade_in, fade_out)


func reload_scene(color: Color = DEFAULT_COLOR, fade_in: float = 0.45, fade_out: float = 0.55) -> void:
	await _cover_and_run(func() -> void: get_tree().reload_current_scene(), color, fade_in, fade_out)


## Dims the screen, runs `action` (a short cut inside the scene) and fades back in.
func cover(action: Callable, fade_in: float = 0.45, fade_out: float = 0.55) -> void:
	await _cover_and_run(action, DEFAULT_COLOR, fade_in, fade_out)


func _cover_and_run(action: Callable, color: Color, fade_in: float, fade_out: float) -> void:
	if _busy:
		return
	_busy = true
	_veil.visible = true
	# Keep whatever coverage is already on screen; only the hue blends toward the target.
	var start_a: float = _veil.color.a
	_veil.color = Color(color, start_a)
	if start_a < 1.0:
		var tw_in := create_tween()
		tw_in.tween_property(_veil, "color:a", 1.0, fade_in * (1.0 - start_a))
		await tw_in.finished

	action.call()
	for i in SETTLE_FRAMES:
		await get_tree().process_frame

	var tw_out := create_tween()
	tw_out.tween_property(_veil, "color:a", 0.0, fade_out)
	await tw_out.finished
	_veil.visible = false
	_busy = false
