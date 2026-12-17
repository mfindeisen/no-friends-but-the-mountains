extends CanvasLayer
class_name CozyStyleOverlay

## Toggleable Cozy Pixel-Miniatur post-process overlay (Layer 2 — behind HUD & Dialogue).
## Press [P] anytime to cycle: Cozy Pixel (640x360) -> Retro Pixel (480x270) -> Soft Miniature (HD).

const COZY_SHADER: Shader = preload("res://assets/shaders/cozy_pixel_diorama.gdshader")
const PS1_CALM_SHADER: Shader = preload("res://assets/shaders/ps1_calm.gdshader")

@onready var _rect: ColorRect = $StyleRect

var _mat: ShaderMaterial = null


func _ready() -> void:
	_mat = _rect.material as ShaderMaterial
	GameState.pixel_style_changed.connect(_apply_mode)
	_apply_mode(GameState.pixel_style_mode)


func _input(event: InputEvent) -> void:
	if GameState.is_dialogue_active or GameState.is_inventory_open or GameState.is_transitioning:
		return
	if event.is_action_pressed("toggle_pixel_style"):
		GameState.cycle_pixel_style()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_voxel_world"):
		GameState.cycle_voxel_world()
		get_viewport().set_input_as_handled()


func _apply_mode(mode: int) -> void:
	apply_mode_to_material(_mat, mode)


static func apply_mode_to_material(mat: ShaderMaterial, mode: int) -> void:
	if mat == null:
		return
	if mode == 0: # PS1 Calm (1988): area-filtered 270p, static Bayer dither, soft quantization, zero grain
		if mat.shader != PS1_CALM_SHADER:
			mat.shader = PS1_CALM_SHADER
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

	if mat.shader != COZY_SHADER:
		mat.shader = COZY_SHADER

	# Reset optional effects to neutral defaults before applying the chosen look.
	mat.set_shader_parameter("saturation", 1.04)
	mat.set_shader_parameter("contrast", 1.0)
	mat.set_shader_parameter("shadow_cool", 1.0)
	mat.set_shader_parameter("warm_tint", 0.06)
	mat.set_shader_parameter("vignette_strength", 0.22)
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
		2: # Cozy Pixel (640x360 + subtle dithering + tilt-shift)
			mat.set_shader_parameter("pixel_enabled", 1.0)
			mat.set_shader_parameter("target_resolution", Vector2(640.0, 360.0))
			mat.set_shader_parameter("dither_strength", 0.016)
			mat.set_shader_parameter("color_steps", 44.0)
			mat.set_shader_parameter("tilt_shift_strength", 0.42)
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
