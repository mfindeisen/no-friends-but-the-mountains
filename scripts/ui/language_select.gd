extends Control
class_name LanguageSelectController

## First screen on launch: pick the language before the title screen.
## Focusing an entry previews it (the heading switches language as you move);
## confirming with click / Enter saves the choice and fades to the title screen.

const MAIN_MENU: String = "res://scenes/ui/MainMenu.tscn"
const SPLASH_HOLD: float = 1.8
const SPLASH_FADE: float = 0.75
const FADE_IN: float = 0.85
const FADE_OUT: float = 0.6
const ARROW: Texture2D = preload("res://assets/ui/pixel/arrow.png")
const ARROW_BLANK: Texture2D = preload("res://assets/ui/pixel/arrow_blank.png")

@onready var _panel: CenterContainer = $LanguagePanel
@onready var _buttons: VBoxContainer = $LanguagePanel/VBox/Buttons
@onready var _splash: Control = $StudioSplash

var _choosing: bool = false
var _splash_active: bool = true
var _focus_btn: Button = null


func _ready() -> void:
	GameState.is_transitioning = false
	AudioManager.start_menu_music()
	_choosing = false
	_panel.modulate.a = 0.0
	for lang in Localization.LANGUAGES:
		var code: String = String(lang["code"])
		var btn := Button.new()
		btn.theme_type_variation = &"MenuItem"
		btn.text = String(lang["name"])
		btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.icon = ARROW_BLANK
		btn.expand_icon = false
		# Fixed row height: the Arabic fallback (active while Sorani is previewed) is taller
		# than the pixel font and would otherwise make the list jump.
		btn.custom_minimum_size = Vector2(0, 66)
		if code == "ckb":
			# The pixel font has no Arabic glyphs and Noto Sans Arabic lacks ASCII
			# parentheses, so use the combined fallback font in every language.
			btn.add_theme_font_override("font", Localization.get_arabic_font())
			btn.add_theme_font_size_override("font_size", 30)
		btn.focus_entered.connect(_on_focus.bind(btn, code, true))
		btn.focus_exited.connect(_on_focus.bind(btn, code, false))
		btn.mouse_entered.connect(func() -> void:
			if _choosing:
				btn.grab_focus())
		btn.pressed.connect(_on_chosen.bind(code))
		_buttons.add_child(btn)
		if code == Localization.current_language:
			_focus_btn = btn
	if _focus_btn == null:
		_focus_btn = _buttons.get_child(0) as Button

	get_tree().create_timer(SPLASH_HOLD).timeout.connect(_end_splash)


func _input(event: InputEvent) -> void:
	if not _splash_active:
		return
	var is_skip: bool = false
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		is_skip = true
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		is_skip = true
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		is_skip = true
	if is_skip:
		get_viewport().set_input_as_handled()
		_end_splash()


func _end_splash() -> void:
	if not _splash_active:
		return
	_splash_active = false
	var tw := create_tween().set_parallel(true)
	if is_instance_valid(_splash):
		tw.tween_property(_splash, "modulate:a", 0.0, SPLASH_FADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, FADE_IN).set_delay(0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw.finished
	if not is_inside_tree():
		return
	if is_instance_valid(_splash):
		_splash.queue_free()
	_choosing = true
	if is_instance_valid(_focus_btn):
		_focus_btn.grab_focus()


func _on_focus(btn: Button, code: String, focused: bool) -> void:
	btn.icon = ARROW if focused else ARROW_BLANK
	if focused and _choosing and code != Localization.current_language:
		Localization.apply_language(code)


func _on_chosen(code: String) -> void:
	if not _choosing:
		return
	_choosing = false
	AudioManager.play_choice_chime()
	Localization.apply_language(code)
	GameState.save_settings()
	var tw := create_tween()
	tw.tween_property(_panel, "modulate:a", 0.0, FADE_OUT)
	await tw.finished
	SceneFader.change_scene(MAIN_MENU, SceneFader.DEFAULT_COLOR, 0.05)
