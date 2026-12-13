extends CanvasLayer
class_name CozyStyleOverlay

## Toggleable Cozy Pixel-Miniatur post-process overlay (Layer 2 — behind HUD & Dialogue).
## Press [P] anytime to cycle: Cozy Pixel (640x360) -> Retro Pixel (480x270) -> Soft Miniature (HD).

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


func _apply_mode(mode: int) -> void:
	if _mat == null:
		return
	match mode:
		0: # Cozy Pixel (A Short Hike sweet spot: crisp 640x360 + subtle dithering + tilt-shift)
			_mat.set_shader_parameter("pixel_enabled", 1.0)
			_mat.set_shader_parameter("target_resolution", Vector2(640.0, 360.0))
			_mat.set_shader_parameter("dither_strength", 0.016)
			_mat.set_shader_parameter("color_steps", 44.0)
			_mat.set_shader_parameter("tilt_shift_strength", 0.42)
		1: # Retro Handheld Pixel (chunky 480x270)
			_mat.set_shader_parameter("pixel_enabled", 1.0)
			_mat.set_shader_parameter("target_resolution", Vector2(480.0, 270.0))
			_mat.set_shader_parameter("dither_strength", 0.024)
			_mat.set_shader_parameter("color_steps", 32.0)
			_mat.set_shader_parameter("tilt_shift_strength", 0.35)
		_: # Soft Ghibli/Tunic Miniature (Native HD + warm tilt-shift)
			_mat.set_shader_parameter("pixel_enabled", 0.0)
			_mat.set_shader_parameter("tilt_shift_strength", 0.55)
