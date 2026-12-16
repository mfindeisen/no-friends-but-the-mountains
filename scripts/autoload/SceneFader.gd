extends CanvasLayer

## Persistent fade veil and chapter loading card that survives scene changes.
## Godot frees the old scene and adds the new one a frame later; without this veil the
## empty frame (and the first frames while shaders compile) flash the clear colour.
##
## For playable chapters (Prologue, Chapter I–III), change_scene() shows the chapter's
## title card immediately over pure black with a pixel-styled loading bar at the bottom,
## streams resources on a background thread (ResourceLoader.load_threaded_request), tracks
## the chapter's stepped 3D world build, settles GPU shader frames, and then lifts cleanly
## into the live scene.

## Pure black (#000000), the same as the chapter cards (ChapterTransition.VEIL_COLOR).
const DEFAULT_COLOR := Color(0.0, 0.0, 0.0, 1.0)
const SLIDER_TRACK_TEX: Texture2D = preload("res://assets/ui/pixel/slider_track.png")

const SETTLE_FRAMES: int = 2
const CHAPTER_SETTLE_FRAMES: int = 2
## Minimum time (in seconds) a new chapter's title card stays readable when loading is very fast.
const MIN_CARD_READ_SECONDS: float = 1.85

## Progress bar weights across the three real loading stages.
const WEIGHT_RESOURCE_LOAD: float = 0.55
const WEIGHT_WORLD_BUILD: float = 0.35
const WEIGHT_GPU_SETTLE: float = 0.10

var _veil: ColorRect
var _card_center: CenterContainer
var _kicker: Label
var _title: Label
var _subtitle: Label
var _loading_margin: MarginContainer
var _bar_fill: ColorRect
var _loading_label: Label

var _busy: bool = false
var _loading_chapter: bool = false
var _chapter_ready: bool = false
var _chapter_transition: ChapterTransition = null

var _progress_active: bool = false
var _target_progress: float = 0.0
var _display_progress: float = 0.0
var _card_elapsed: float = 0.0
var _counting_card_time: bool = false
var _prewarmed_paths: Dictionary = {}


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	get_viewport().size_changed.connect(_apply_safe_area)


func _build_ui() -> void:
	_veil = ColorRect.new()
	_veil.name = "Veil"
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.color = Color(DEFAULT_COLOR, 0.0)
	_veil.visible = false
	add_child(_veil)

	# Centered chapter title card (matches scenes/ui/ChapterTransition.tscn typography & colours).
	_card_center = CenterContainer.new()
	_card_center.name = "CardCenter"
	_card_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_center.visible = false
	add_child(_card_center)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(880.0, 0.0)
	vbox.add_theme_constant_override("separation", 14)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_center.add_child(vbox)

	_kicker = Label.new()
	_kicker.theme_type_variation = &"SectionLabel"
	_kicker.add_theme_font_size_override("font_size", 24)
	_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_kicker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_kicker)

	_title = Label.new()
	_title.add_theme_color_override("font_color", Color(0.92549, 0.909804, 0.878431, 1.0))
	_title.add_theme_font_size_override("font_size", 48)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_title)

	_subtitle = Label.new()
	_subtitle.add_theme_color_override("font_color", Color(0.678431, 0.72549, 0.768627, 0.9))
	_subtitle.add_theme_font_size_override("font_size", 24)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_subtitle)

	# Bottom pixel-styled loading bar + quiet percentage caption.
	_loading_margin = MarginContainer.new()
	_loading_margin.name = "LoadingBarMargin"
	_loading_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_loading_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_loading_margin.add_theme_constant_override("margin_left", 40)
	_loading_margin.add_theme_constant_override("margin_right", 40)
	_loading_margin.add_theme_constant_override("margin_bottom", 44)
	_loading_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_margin.visible = false
	add_child(_loading_margin)

	var bar_center := CenterContainer.new()
	bar_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_margin.add_child(bar_center)

	var bar_vbox := VBoxContainer.new()
	bar_vbox.add_theme_constant_override("separation", 8)
	bar_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_center.add_child(bar_vbox)

	var bar_frame := Control.new()
	bar_frame.name = "ProgressFrame"
	bar_frame.custom_minimum_size = Vector2(360.0, 16.0)
	bar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_vbox.add_child(bar_frame)

	var track := NinePatchRect.new()
	track.texture = SLIDER_TRACK_TEX
	track.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	track.patch_margin_left = 4
	track.patch_margin_top = 4
	track.patch_margin_right = 4
	track.patch_margin_bottom = 4
	track.set_anchors_preset(Control.PRESET_FULL_RECT)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_frame.add_child(track)

	var bar_inner := Control.new()
	bar_inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar_inner.offset_left = 4.0
	bar_inner.offset_top = 4.0
	bar_inner.offset_right = -4.0
	bar_inner.offset_bottom = -4.0
	bar_inner.clip_contents = true
	bar_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_frame.add_child(bar_inner)

	# Ember Gold (#F2A93B) matching the Intro heading Kicker color, with crisp pixel shading.
	_bar_fill = ColorRect.new()
	_bar_fill.name = "ProgressFill"
	_bar_fill.color = Color(0.94902, 0.662745, 0.231373, 1.0)
	_bar_fill.anchor_left = 0.0
	_bar_fill.anchor_top = 0.0
	_bar_fill.anchor_right = 0.0
	_bar_fill.anchor_bottom = 1.0
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_inner.add_child(_bar_fill)

	var fill_hi := ColorRect.new()
	fill_hi.color = Color(1.0, 0.792157, 0.431373, 0.92)
	fill_hi.anchor_left = 0.0
	fill_hi.anchor_top = 0.0
	fill_hi.anchor_right = 1.0
	fill_hi.anchor_bottom = 0.0
	fill_hi.offset_bottom = 2.0
	fill_hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_fill.add_child(fill_hi)

	var fill_lo := ColorRect.new()
	fill_lo.color = Color(0.760784, 0.478431, 0.129412, 0.95)
	fill_lo.anchor_left = 0.0
	fill_lo.anchor_top = 1.0
	fill_lo.anchor_right = 1.0
	fill_lo.anchor_bottom = 1.0
	fill_lo.offset_top = -2.0
	fill_lo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_fill.add_child(fill_lo)

	# Subtle pixel segment notches over the inner track so the bar reads as chunky pixel blocks.
	for x_px in range(12, 352, 12):
		var notch := ColorRect.new()
		notch.color = Color(0.078, 0.055, 0.086, 0.34)
		notch.position = Vector2(float(x_px), 0.0)
		notch.size = Vector2(2.0, 8.0)
		notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_inner.add_child(notch)

	_loading_label = Label.new()
	_loading_label.theme_type_variation = &"SectionLabel"
	_loading_label.add_theme_font_size_override("font_size", 22)
	_loading_label.add_theme_color_override("font_color", Color(0.94902, 0.662745, 0.231373, 0.9))
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_vbox.add_child(_loading_label)


func _apply_safe_area() -> void:
	var inset_bottom: int = 0
	if GameState.is_mobile():
		var screen_size: Vector2i = DisplayServer.screen_get_size()
		if screen_size.y > 0:
			var safe: Rect2i = DisplayServer.get_display_safe_area()
			var vp_size: Vector2 = get_viewport().get_visible_rect().size
			var scale_y: float = vp_size.y / float(screen_size.y)
			inset_bottom = int(ceil(float(screen_size.y - (safe.position.y + safe.size.y)) * scale_y))
	_loading_margin.add_theme_constant_override("margin_bottom", 44 + inset_bottom)


func _process(delta: float) -> void:
	if _counting_card_time:
		_card_elapsed += delta
	if _progress_active:
		var dt: float = minf(delta, 0.08)
		var speed: float = 6.0 if _target_progress >= 0.999 else 2.8
		_display_progress = move_toward(_display_progress, _target_progress, dt * speed)
		_update_loading_visuals()


func _update_loading_visuals() -> void:
	var p: float = clampf(_display_progress, 0.0, 1.0)
	# Snap fill width to 4px pixel increments inside the 352px inner bar.
	var stepped: float = floor(p * 88.0) / 88.0
	_bar_fill.anchor_right = stepped
	var pct: int = clampi(int(round(p * 100.0)), 0, 100)
	_loading_label.text = "%s  %d%%" % [tr("Loading"), pct]


func is_busy() -> bool:
	return _busy


## Starts streaming a chapter scene on a background loader thread while the player is
## reading an intro or end-of-chapter card (skipped on single-threaded Web builds).
func prewarm_scene(path: String) -> void:
	if path == "" or OS.has_feature("web") or _prewarmed_paths.has(path):
		return
	var err: Error = ResourceLoader.load_threaded_request(path, "", false)
	if err == OK:
		_prewarmed_paths[path] = true


## True while SceneFader is actively streaming and building a chapter scene.
## Chapters inspect this in _ready() to run stepped async builds and hand the opening
## card lifecycle to SceneFader.
func is_loading_chapter() -> bool:
	return _loading_chapter


## Called by ChapterBase between async build steps (fraction in 0.0..1.0).
func report_build_progress(fraction: float) -> void:
	if not _loading_chapter:
		return
	var target: float = WEIGHT_RESOURCE_LOAD + clampf(fraction, 0.0, 1.0) * WEIGHT_WORLD_BUILD
	_target_progress = maxf(_target_progress, target)


## Called by a chapter once its 3D set, NPCs, stylization, and state restore are finished.
func notify_chapter_ready(transition: ChapterTransition = null) -> void:
	_chapter_transition = transition
	_chapter_ready = true
	_target_progress = maxf(_target_progress, WEIGHT_RESOURCE_LOAD + WEIGHT_WORLD_BUILD)


## Fade to `color`, swap to `path`, hold until the new scene has rendered, then fade back out.
## Chapter scenes show their title card + bottom loading bar immediately while loading.
func change_scene(path: String, color: Color = DEFAULT_COLOR, fade_in: float = 0.45, fade_out: float = 0.55) -> void:
	var card_info: Dictionary = ChapterTransition.card_info_for_scene(path)
	if not card_info.is_empty():
		await _change_chapter_scene(path, card_info, color, fade_in)
		return
	await _cover_and_run(func() -> void: get_tree().change_scene_to_file(path), color, fade_in, fade_out)


func reload_scene(color: Color = DEFAULT_COLOR, fade_in: float = 0.45, fade_out: float = 0.55) -> void:
	await _cover_and_run(func() -> void: get_tree().reload_current_scene(), color, fade_in, fade_out)


## Dims the screen, runs `action` (a short cut inside the scene) and fades back in.
func cover(action: Callable, fade_in: float = 0.45, fade_out: float = 0.55) -> void:
	await _cover_and_run(action, DEFAULT_COLOR, fade_in, fade_out)


func _change_chapter_scene(path: String, card_info: Dictionary, color: Color, fade_in: float) -> void:
	if _busy:
		return
	_busy = true
	_loading_chapter = true
	_chapter_ready = false
	_chapter_transition = null
	var is_save_load: bool = GameState.has_pending_load()
	GameState.is_transitioning = true

	_veil.visible = true
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	var start_a: float = _veil.color.a
	_veil.color = Color(color, start_a)
	if start_a < 1.0:
		var tw_in := create_tween()
		tw_in.tween_property(_veil, "color:a", 1.0, fade_in * (1.0 - start_a))
		await tw_in.finished

	# Show the chapter title card and bottom loading bar immediately at full opacity
	# so the title is readable right away and never stutters while resources stream in.
	_kicker.text = String(card_info.get("kicker", ""))
	_title.text = String(card_info.get("title", ""))
	_subtitle.text = String(card_info.get("subtitle", ""))
	_apply_safe_area()

	_display_progress = 0.0
	_target_progress = 0.04
	_update_loading_visuals()
	_progress_active = true
	_card_elapsed = 0.0
	_counting_card_time = true

	_card_center.visible = true
	_card_center.modulate.a = 1.0
	_loading_margin.visible = true
	_loading_margin.modulate.a = 1.0

	# Present two frames so the title and initial bar are visibly drawn before heavy loading begins.
	await get_tree().process_frame
	await get_tree().process_frame

	# Phase 1: Stream the chapter scene and its preloaded 3D models on a loader thread.
	var packed: PackedScene = await _load_packed_threaded(path)
	_target_progress = maxf(_target_progress, WEIGHT_RESOURCE_LOAD)
	await get_tree().process_frame

	# Phase 2: Swap scene and let the chapter build its 3D set across frames.
	if packed != null:
		get_tree().change_scene_to_packed(packed)
	else:
		get_tree().change_scene_to_file(path)

	# Wait for the scene tree swap to instantiate the new chapter and run _ready().
	await get_tree().process_frame
	if get_tree().current_scene != null and not (get_tree().current_scene is ChapterBase):
		_chapter_ready = true

	var wait_guard: float = 0.0
	while not _chapter_ready and wait_guard < 30.0:
		await get_tree().process_frame
		wait_guard += 0.016

	# Phase 3: Settle rendered frames behind the black veil so GPU shaders warm up.
	_loading_chapter = false
	for i in range(CHAPTER_SETTLE_FRAMES):
		var settle_frac: float = float(i + 1) / float(CHAPTER_SETTLE_FRAMES)
		_target_progress = WEIGHT_RESOURCE_LOAD + WEIGHT_WORLD_BUILD + settle_frac * WEIGHT_GPU_SETTLE
		await get_tree().process_frame

	_target_progress = 1.0
	while _display_progress < 0.995:
		await get_tree().process_frame
	_display_progress = 1.0
	_update_loading_visuals()
	_progress_active = false

	# Fade out the loading bar quietly once everything is ready.
	var bar_out := create_tween()
	bar_out.tween_property(_loading_margin, "modulate:a", 0.0, 0.22)
	await bar_out.finished
	_loading_margin.visible = false

	# Hold a new chapter's title card long enough to read if loading finished quickly.
	if not is_save_load:
		var remaining: float = MIN_CARD_READ_SECONDS - _card_elapsed
		if remaining > 0.05:
			await get_tree().create_timer(remaining).timeout
		else:
			await get_tree().create_timer(0.15).timeout

	_counting_card_time = false

	# Lift the title card and black veil into the live 3D scene.
	var text_out_dur: float = 0.65 if is_save_load else 0.85
	var veil_out_dur: float = 0.90 if is_save_load else 1.40
	var tw_out := create_tween()
	tw_out.tween_property(_card_center, "modulate:a", 0.0, text_out_dur)
	tw_out.parallel().tween_property(_veil, "color:a", 0.0, veil_out_dur)
	await tw_out.finished

	_card_center.visible = false
	_veil.visible = false
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
	GameState.is_transitioning = false

	var transition_ref: ChapterTransition = _chapter_transition
	_chapter_transition = null
	if not is_save_load and is_instance_valid(transition_ref):
		transition_ref.emit_opening_card_finished()


func _load_packed_threaded(path: String) -> PackedScene:
	var progress: Array = []
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path, progress)
	if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		var err: Error = ResourceLoader.load_threaded_request(path, "", false)
		if err != OK:
			return load(path) as PackedScene
		status = ResourceLoader.load_threaded_get_status(path, progress)
	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not progress.is_empty():
			var p: float = clampf(float(progress[0]), 0.0, 1.0)
			_target_progress = maxf(_target_progress, 0.04 + p * (WEIGHT_RESOURCE_LOAD - 0.04))
		await get_tree().process_frame
		status = ResourceLoader.load_threaded_get_status(path, progress)
	_prewarmed_paths.erase(path)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		return ResourceLoader.load_threaded_get(path) as PackedScene
	return load(path) as PackedScene


func _cover_and_run(action: Callable, color: Color, fade_in: float, fade_out: float) -> void:
	if _busy:
		return
	_busy = true
	_veil.visible = true
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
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
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
