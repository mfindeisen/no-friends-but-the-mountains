extends CanvasLayer
class_name CozyStyleOverlay

## Toggleable Cozy Pixel-Miniatur post-process overlay (Layer 2 — behind HUD & Dialogue).
## Press [P] anytime to cycle: Cozy Pixel (640x360) -> Retro Pixel (480x270) -> Soft Miniature (HD).
##
## While visible it also renders the 3D world: into a SubViewport at twice the art grid
## (720 rows for Cozy's 360, never more than the window), which the style shader reads.
## The root viewport then draws no 3D at all. The overlay shrinks the image to the art
## grid anyway, so the world no longer pays for full-window pixels (2.25x fewer at 1080p,
## 4x at 1440p) and an art pixel is exactly 2x2 texels, one bilinear tap in the shader.
## The ink outline (CameraRig) is computed on the same grid, so it stays intact; Godot's
## scaling_3d_scale upscales bilinearly before the overlay samples and washes it out.
## Hidden (screenshot tools), the root viewport renders the world again as before.
##
## The pixel looks shade one colour per art pixel, so the style shader runs once per art
## pixel: into a SubViewport of the art grid ("ArtView", 640x360 for Cozy), which the
## StyleRect then scales up to the window with nearest filtering (the same cells as
## shading every window pixel, ~9x fewer shader runs at 1080p). The looks without a grid
## (HD), the legacy path and windows smaller than the grid shade the window directly.
## The world view sits inside the art view so it is rendered first in the frame.
##
## Automatic render scale: when the frame rate stays low (a weak GPU at a large window),
## the world view drops to one sample per art pixel (about half the GPU time) and tries
## the sharp 2x2 again after a while, backing off if it is still too slow. Tools fix the
## scale with Engine meta "fixed_render_scale" (1 or 2).
const COZY_SHADER: Shader = preload("res://assets/shaders/cozy_pixel_diorama.gdshader")
const PS1_CALM_SHADER: Shader = preload("res://assets/shaders/ps1_calm.gdshader")
const COZY_SCENE_SHADER: Shader = preload("res://assets/shaders/cozy_pixel_diorama_scene.gdshader")
const PS1_CALM_SCENE_SHADER: Shader = preload("res://assets/shaders/ps1_calm_scene.gdshader")
## Shows the art view on the window, one art pixel per cell.
const ART_BLIT_CODE: String = "shader_type canvas_item;\nuniform sampler2D art : repeat_disable, filter_nearest;\nvoid fragment() { COLOR = vec4(texture(art, SCREEN_UV).rgb, 1.0); }\n"
## World render resolution in art pixels per axis (2 = each art pixel from 2x2 samples).
const SUPERSAMPLE: int = 2
## Drop to 1x when the median frame of the last second is longer than this (48 fps)...
const SLOW_FRAME_SEC: float = 1.0 / 48.0
## ...and try 2x again after AUTO_RETRY_SEC at 1x with median frames shorter than this.
const FAST_FRAME_SEC: float = 1.0 / 57.0
const AUTO_RETRY_SEC: float = 10.0
const AUTO_RETRY_MAX_SEC: float = 160.0
## Frames sampled for the median; longer gaps (hitches, background tab) are ignored.
const AUTO_WINDOW: int = 60
const AUTO_IGNORE_SEC: float = 0.25

@onready var _rect: ColorRect = $StyleRect

var _mat: ShaderMaterial = null
var _world_view: SubViewport = null
var _world_cam: Camera3D = null
var _art_view: SubViewport = null
var _art_rect: ColorRect = null
var _blit_mat: ShaderMaterial = null
## On: the project's MSAA also when supersampling (A/B comparisons in the tools).
var msaa_with_supersampling: bool = false:
	set(v):
		msaa_with_supersampling = v
		_resize_world_view()
## While set, the world view renders from this camera instead of the current one
## (ChapterBase's shader warm-up looks at the whole set from above while loading).
var warm_up_camera: Camera3D = null
## Off: the style shader shades every window pixel (A/B comparisons, tools).
var art_view_enabled: bool = true:
	set(v):
		art_view_enabled = v
		_update_art_view()
## Off: the root viewport renders the world at window size and the shader samples the
## screen, as before the world view existed (A/B comparisons in tools/capture_compare.gd).
var world_view_enabled: bool = true:
	set(v):
		world_view_enabled = v
		if is_node_ready():
			_apply_mode(GameState.pixel_style_mode)
			_update_world_view_active()
## Samples per art pixel and axis the world view renders at: 2 (sharp) or 1 (fast).
var supersample: int = SUPERSAMPLE:
	set(v):
		supersample = clampi(v, 1, SUPERSAMPLE)
		_resize_world_view()

var _frame_times: PackedFloat32Array = PackedFloat32Array()
var _frames_since_eval: int = 0
var _scale_changed_at: float = 0.0
var _retry_wait: float = AUTO_RETRY_SEC
## The automatic scale carries over to the next chapter (0: not decided yet), so a slow
## machine does not start every chapter sharp and stutter until it drops again.
static var _auto_scale: int = 0
static var _auto_retry_wait: float = AUTO_RETRY_SEC

## Set by CameraRig every frame: below 1 while the camera is closer than its usual follow
## view (conversation shots, close cinematics). The art grid coarsens with it, so an art
## pixel keeps roughly its size in the world and close views stay as pixelated as the
## usual one instead of turning smooth. Applied in ZOOM_STEPS steps, each a resize of the
## world and art views.
static var view_zoom: float = 1.0
const ZOOM_STEPS: float = 8.0
const ZOOM_MIN: float = 0.5
## Grid rows the views and shaders use right now (0: not applied yet).
var _rows_applied: float = 0.0
## The look's own grid before zooming (from apply_mode_to_material).
var _base_resolution: Vector2 = Vector2.ZERO


func _ready() -> void:
	process_priority = 1000 # after everything that moves the camera this frame
	_mat = _rect.material as ShaderMaterial
	GameState.pixel_style_changed.connect(_apply_mode)
	_build_world_view()
	# Where to start in automatic mode: as decided earlier this session, else fast in the
	# browser (most machines that open a link run it there, and 2x is tried after
	# AUTO_RETRY_SEC if frames are fast) and sharp on the desktop.
	if not Engine.has_meta(&"fixed_render_scale") and GameState.get_fixed_render_scale() == 0:
		supersample = _auto_scale if _auto_scale > 0 else (1 if OS.has_feature("web") else SUPERSAMPLE)
		_retry_wait = _auto_retry_wait
		_scale_changed_at = Time.get_ticks_msec() / 1000.0
	_apply_mode(GameState.pixel_style_mode)
	visibility_changed.connect(_update_world_view_active)
	get_tree().root.size_changed.connect(_resize_world_view)
	_update_world_view_active()


func _exit_tree() -> void:
	# The next scene (menu, another chapter) gets a root viewport that renders 3D again.
	get_tree().root.disable_3d = false


func _input(event: InputEvent) -> void:
	if GameState.is_dialogue_active or GameState.is_inventory_open or GameState.is_transitioning:
		return
	if event.is_action_pressed("toggle_pixel_style"):
		GameState.cycle_pixel_style()
		get_viewport().set_input_as_handled()


## Late in the frame (after CameraRig and cutscene code moved the camera), the world
## camera takes over whatever camera is current in the root viewport.
func _process(delta: float) -> void:
	if _world_view == null or not _world_view_active():
		return
	_auto_render_scale(delta)
	var rows: float = effective_art_rows(GameState.pixel_style_mode)
	if rows != _rows_applied:
		_apply_rows(rows)
	var src: Camera3D = warm_up_camera if is_instance_valid(warm_up_camera) else get_tree().root.get_camera_3d()
	if src == null:
		return
	var cam := _world_cam
	cam.global_transform = src.global_transform
	if cam.projection != src.projection:
		cam.projection = src.projection
	cam.fov = src.fov
	cam.size = src.size
	cam.near = src.near
	cam.far = src.far
	cam.h_offset = src.h_offset
	cam.v_offset = src.v_offset
	cam.frustum_offset = src.frustum_offset
	cam.keep_aspect = src.keep_aspect
	cam.cull_mask = src.cull_mask
	if cam.environment != src.environment:
		cam.environment = src.environment
	if cam.attributes != src.attributes:
		cam.attributes = src.attributes


func _build_world_view() -> void:
	var root: Window = get_tree().root
	_world_view = SubViewport.new()
	_world_view.name = "WorldView"
	_world_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_world_view.handle_input_locally = false
	_world_view.gui_disable_input = true
	_world_view.audio_listener_enable_3d = false
	# Same 3D quality settings as the root viewport (project settings land there).
	_world_view.msaa_3d = root.msaa_3d
	_world_view.screen_space_aa = root.screen_space_aa
	_world_view.use_taa = root.use_taa
	_world_view.use_debanding = root.use_debanding
	# The world view renders 2 x 2 pixels per art pixel: the same LOD error in art pixels
	# as the window allows in screen pixels.
	_world_view.mesh_lod_threshold = root.mesh_lod_threshold * float(supersample)
	_world_view.positional_shadow_atlas_size = root.positional_shadow_atlas_size
	_world_view.positional_shadow_atlas_16_bits = root.positional_shadow_atlas_16_bits
	for q in 4:
		_world_view.set_positional_shadow_atlas_quadrant_subdiv(q, root.get_positional_shadow_atlas_quadrant_subdiv(q))
	_world_view.anisotropic_filtering_level = root.anisotropic_filtering_level
	_world_view.texture_mipmap_bias = root.texture_mipmap_bias
	_world_cam = Camera3D.new()
	_world_cam.name = "WorldCamera"
	_world_view.add_child(_world_cam)
	_art_view = SubViewport.new()
	_art_view.name = "ArtView"
	_art_view.disable_3d = true
	_art_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_art_view.handle_input_locally = false
	_art_view.gui_disable_input = true
	_art_view.audio_listener_enable_2d = false
	_art_rect = ColorRect.new()
	_art_rect.name = "ArtRect"
	_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_view.add_child(_art_rect)
	_art_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var blit := Shader.new()
	blit.code = ART_BLIT_CODE
	_blit_mat = ShaderMaterial.new()
	_blit_mat.shader = blit
	add_child(_art_view)
	# Inside the art view: a viewport's children are rendered before it, so the art view
	# shades this frame's world image.
	_art_view.add_child(_world_view)
	_world_cam.current = true


func _world_view_active() -> bool:
	return world_view_enabled and visible and _world_view != null


func _update_world_view_active() -> void:
	if _world_view == null:
		return
	var on: bool = _world_view_active()
	_world_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	get_tree().root.disable_3d = on
	_resize_world_view()
	_process(0.0)


## The grid the style shader shades in the current look at this window size, or (0, 0)
## for the looks that shade every window pixel. Read from the material, so it always
## matches what the shader computes.
func _style_grid() -> Vector2i:
	if _mat == null or _mat.shader == null:
		return Vector2i.ZERO
	var win: Vector2 = Vector2(get_tree().root.size)
	if win.y < 1.0:
		return Vector2i.ZERO
	if _mat.shader == PS1_CALM_SCENE_SHADER:
		var rows: float = float(_mat.get_shader_parameter("target_height"))
		return Vector2i(int(maxf(roundf(rows * win.x / win.y), 1.0)), int(rows))
	if _mat.shader == COZY_SCENE_SHADER and float(_mat.get_shader_parameter("pixel_enabled")) > 0.5:
		var res: Vector2 = _mat.get_shader_parameter("target_resolution")
		return Vector2i(res)
	return Vector2i.ZERO


func _update_art_view() -> void:
	if _art_view == null or _rect == null:
		return
	var grid: Vector2i = _style_grid() if art_view_enabled and _world_view_active() else Vector2i.ZERO
	var win: Vector2i = get_tree().root.size
	var on: bool = grid.x > 0 and grid.y > 0 and grid.x <= win.x and grid.y <= win.y
	_art_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on:
		if _art_view.size != grid:
			_art_view.size = grid
		_art_rect.material = _mat
		_blit_mat.set_shader_parameter("art", _art_view.get_texture())
		_rect.material = _blit_mat
	else:
		_art_rect.material = null
		_rect.material = _mat


## Twice the art grid, with the window's aspect (so the camera frames the same view) and
## its columns matching the outline shader's grid; at most the window's own size.
func _resize_world_view() -> void:
	if _world_view == null:
		return
	var win: Vector2 = Vector2(get_tree().root.size)
	if win.x < 1.0 or win.y < 1.0:
		return
	var rows: float = effective_art_rows(GameState.pixel_style_mode)
	var cols: float = maxf(roundf(rows * win.x / win.y), 1.0)
	var want := Vector2i(int(cols) * supersample, int(rows) * supersample)
	var supersampled: bool = supersample > 1
	if want.y >= int(win.y):
		want = Vector2i(win)
		supersampled = false
	if _world_view.size != want:
		_world_view.size = want
	# At 2 x 2 samples per art pixel the style shader averages them already (supersampling):
	# MSAA on top (desktop: 2x) smooths nothing visible and nearly doubled the frame time
	# on an Intel HD 520. Without supersampling (1x, HD looks) the project's MSAA applies.
	var msaa: Viewport.MSAA = get_tree().root.msaa_3d
	if supersampled and not msaa_with_supersampling:
		msaa = Viewport.MSAA_DISABLED
	if _world_view.msaa_3d != msaa:
		_world_view.msaa_3d = msaa
	# The same LOD error in art pixels as the window allows in screen pixels.
	_world_view.mesh_lod_threshold = get_tree().root.mesh_lod_threshold * float(supersample)
	_update_art_view()


## See the class notes. Evaluated twice a second on the median of recent frames, so a
## single hitch (shader compile, autosave) never flips the scale.
func _auto_render_scale(delta: float) -> void:
	# Tools fix the scale with Engine meta "fixed_render_scale"; players in Settings.
	var fixed: int = int(Engine.get_meta(&"fixed_render_scale")) if Engine.has_meta(&"fixed_render_scale") else GameState.get_fixed_render_scale()
	if fixed > 0:
		if supersample != fixed:
			supersample = fixed
		return
	if GameState.is_transitioning or delta > AUTO_IGNORE_SEC or delta <= 0.0:
		return
	_frame_times.append(delta)
	if _frame_times.size() > AUTO_WINDOW:
		_frame_times.remove_at(0)
	_frames_since_eval += 1
	if _frames_since_eval < AUTO_WINDOW / 2 or _frame_times.size() < AUTO_WINDOW:
		return
	_frames_since_eval = 0
	var sorted := _frame_times.duplicate()
	sorted.sort()
	var median: float = sorted[sorted.size() / 2]
	var now: float = Time.get_ticks_msec() / 1000.0
	if supersample > 1 and median > SLOW_FRAME_SEC:
		# Too slow right after trying 2x again: wait longer before the next try.
		if now - _scale_changed_at < AUTO_RETRY_SEC * 0.5:
			_retry_wait = minf(_retry_wait * 2.0, AUTO_RETRY_MAX_SEC)
		_set_auto_scale(1, now)
	elif supersample == 1 and median < FAST_FRAME_SEC and now - _scale_changed_at > _retry_wait:
		_set_auto_scale(SUPERSAMPLE, now)


func _set_auto_scale(v: int, now: float) -> void:
	supersample = v
	_auto_scale = v
	_auto_retry_wait = _retry_wait
	_scale_changed_at = now
	_frame_times.clear()
	_frames_since_eval = 0


func _apply_mode(mode: int) -> void:
	apply_mode_to_material(_mat, mode, world_view_enabled)
	_base_resolution = Vector2.ZERO
	if _mat != null:
		var res: Variant = _mat.get_shader_parameter("target_resolution")
		if res is Vector2:
			_base_resolution = res
	if _mat != null and _world_view != null and world_view_enabled:
		_mat.set_shader_parameter("screen_texture", _world_view.get_texture())
	_apply_rows(effective_art_rows(mode))


## Puts a grid of `rows` art rows everywhere it is used: the global `art_rows` (outline,
## cutaway dither), the style shader's own grid, and the world and art view sizes.
func _apply_rows(rows: float) -> void:
	_rows_applied = rows
	RenderingServer.global_shader_parameter_set(&"art_rows", rows)
	if _mat != null and _mat.shader != null:
		if _mat.shader == PS1_CALM_SCENE_SHADER or _mat.shader == PS1_CALM_SHADER:
			_mat.set_shader_parameter("target_height", rows)
		elif _base_resolution.y > 0.0:
			var res := Vector2(roundf(_base_resolution.x * rows / _base_resolution.y), rows)
			_mat.set_shader_parameter("target_resolution", res)
	_resize_world_view()


## The art grid's rows for `mode` at the current view_zoom (the look's own rows at 1).
static func effective_art_rows(mode: int) -> float:
	var base: float = get_art_rows(mode)
	if base >= 720.0:
		return base # the HD looks have no grid
	var z: float = roundf(clampf(view_zoom, ZOOM_MIN, 1.0) * ZOOM_STEPS) / ZOOM_STEPS
	return roundf(base * z)


## [param scene_view]: the material samples the overlay's world SubViewport (the
## *_scene shader variants) instead of the screen (main menu background).
static func apply_mode_to_material(mat: ShaderMaterial, mode: int, scene_view: bool = false) -> void:
	if mat == null:
		return
	var cozy: Shader = COZY_SCENE_SHADER if scene_view else COZY_SHADER
	if mode == 0: # PS1 Calm (1988): area-filtered 270p, static Bayer dither, soft quantization, zero grain
		var ps1: Shader = PS1_CALM_SCENE_SHADER if scene_view else PS1_CALM_SHADER
		if mat.shader != ps1:
			mat.shader = ps1
		mat.set_shader_parameter("target_height", 270.0)
		mat.set_shader_parameter("dither_strength", 0.032)
		mat.set_shader_parameter("color_steps", 22.0)
		mat.set_shader_parameter("step_softness", 0.14)
		mat.set_shader_parameter("warm_tint", 0.06)
		mat.set_shader_parameter("vignette_strength", 0.34)
		mat.set_shader_parameter("saturation", 0.86)
		mat.set_shader_parameter("contrast", 1.08)
		mat.set_shader_parameter("shadow_cool", 1.55)
		return

	if mat.shader != cozy:
		mat.shader = cozy

	# Reset optional effects to neutral defaults before applying the chosen look.
	mat.set_shader_parameter("saturation", 1.0)
	mat.set_shader_parameter("contrast", 1.0)
	mat.set_shader_parameter("shadow_cool", 1.0)
	mat.set_shader_parameter("warm_tint", 0.04)
	mat.set_shader_parameter("vignette_strength", 0.24)
	mat.set_shader_parameter("edge_strength", 0.0)
	mat.set_shader_parameter("grain_strength", 0.0)

	match mode:
		1: # PS1 / 1988 Dusk (480x270, Bayer dither, 20 color steps, subtle film grain, cold shadows)
			mat.set_shader_parameter("pixel_enabled", 1.0)
			mat.set_shader_parameter("target_resolution", Vector2(480.0, 270.0))
			mat.set_shader_parameter("dither_strength", 0.036)
			mat.set_shader_parameter("color_steps", 20.0)
			mat.set_shader_parameter("tilt_shift_strength", 0.0)
			mat.set_shader_parameter("saturation", 0.86)
			mat.set_shader_parameter("contrast", 1.08)
			mat.set_shader_parameter("shadow_cool", 1.55)
			mat.set_shader_parameter("vignette_strength", 0.34)
			mat.set_shader_parameter("grain_strength", 0.016)
		2: # Muted Pixel (640x360, stark desaturated grading, cool shadows, no tilt-shift blur)
			mat.set_shader_parameter("pixel_enabled", 1.0)
			mat.set_shader_parameter("target_resolution", Vector2(640.0, 360.0))
			mat.set_shader_parameter("dither_strength", 0.022)
			mat.set_shader_parameter("color_steps", 36.0)
			mat.set_shader_parameter("tilt_shift_strength", 0.0)
			mat.set_shader_parameter("saturation", 0.84)
			mat.set_shader_parameter("contrast", 1.06)
			mat.set_shader_parameter("shadow_cool", 1.38)
			mat.set_shader_parameter("warm_tint", 0.04)
			mat.set_shader_parameter("vignette_strength", 0.30)
			mat.set_shader_parameter("grain_strength", 0.010)
		3: # Crisp Pixel (854x480, no blur, clean silhouettes, subtle cool contrast)
			mat.set_shader_parameter("pixel_enabled", 1.0)
			mat.set_shader_parameter("target_resolution", Vector2(854.0, 480.0))
			mat.set_shader_parameter("dither_strength", 0.012)
			mat.set_shader_parameter("color_steps", 52.0)
			mat.set_shader_parameter("tilt_shift_strength", 0.0)
			mat.set_shader_parameter("saturation", 0.96)
			mat.set_shader_parameter("contrast", 1.04)
		4: # Retro Pixel (chunky 480x270)
			mat.set_shader_parameter("pixel_enabled", 1.0)
			mat.set_shader_parameter("target_resolution", Vector2(480.0, 270.0))
			mat.set_shader_parameter("dither_strength", 0.024)
			mat.set_shader_parameter("color_steps", 32.0)
			mat.set_shader_parameter("tilt_shift_strength", 0.35)
		5: # Ink & Woodcut (640x360 + fine dark luminance contours + muted tones)
			mat.set_shader_parameter("pixel_enabled", 1.0)
			mat.set_shader_parameter("target_resolution", Vector2(640.0, 360.0))
			mat.set_shader_parameter("dither_strength", 0.020)
			mat.set_shader_parameter("color_steps", 26.0)
			mat.set_shader_parameter("tilt_shift_strength", 0.0)
			mat.set_shader_parameter("saturation", 0.82)
			mat.set_shader_parameter("contrast", 1.06)
			mat.set_shader_parameter("edge_strength", 0.62)
			mat.set_shader_parameter("grain_strength", 0.022)
			mat.set_shader_parameter("vignette_strength", 0.28)
		6: # 1988 Archival (Native HD, muted 16mm film grain, stark documentary contrast)
			mat.set_shader_parameter("pixel_enabled", 0.0)
			mat.set_shader_parameter("tilt_shift_strength", 0.0)
			mat.set_shader_parameter("saturation", 0.78)
			mat.set_shader_parameter("contrast", 1.09)
			mat.set_shader_parameter("shadow_cool", 1.35)
			mat.set_shader_parameter("warm_tint", 0.08)
			mat.set_shader_parameter("vignette_strength", 0.36)
			mat.set_shader_parameter("grain_strength", 0.042)
		_: # Soft Miniature (Native HD + warm tilt-shift)
			mat.set_shader_parameter("pixel_enabled", 0.0)
			mat.set_shader_parameter("tilt_shift_strength", 0.55)
			mat.set_shader_parameter("saturation", 1.04)
			mat.set_shader_parameter("warm_tint", 0.06)


static func get_art_rows(mode: int) -> float:
	match mode:
		0, 1, 4:
			return 270.0
		2, 5:
			return 360.0
		3:
			return 480.0
		_:
			return 720.0
