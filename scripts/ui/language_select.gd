extends Control
class_name LanguageSelectController

## First screen on launch: pick the language before the title screen.
## Focusing an entry previews it (the heading switches language as you move);
## confirming with click / Enter saves the choice and fades to the title screen.

const MAIN_MENU: String = "res://scenes/ui/MainMenu.tscn"
const FADE_IN: float = 1.0
const FADE_OUT: float = 0.6
const ARROW: Texture2D = preload("res://assets/ui/pixel/arrow.png")
const ARROW_BLANK: Texture2D = preload("res://assets/ui/pixel/arrow_blank.png")

@onready var _panel: CenterContainer = $LanguagePanel
@onready var _buttons: VBoxContainer = $LanguagePanel/VBox/Buttons

var _choosing: bool = false


func _ready() -> void:
	GameState.is_transitioning = false
	AudioManager.start_menu_music()
	_choosing = true
	_panel.modulate.a = 0.0
	var focus_btn: Button = null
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
			# The pixel font has no Arabic glyphs; this entry must render in any language.
			btn.add_theme_font_override("font", Localization.ARABIC_FONT)
			btn.add_theme_font_size_override("font_size", 30)
		btn.focus_entered.connect(_on_focus.bind(btn, code, true))
		btn.focus_exited.connect(_on_focus.bind(btn, code, false))
		btn.mouse_entered.connect(func() -> void:
			if _choosing:
				btn.grab_focus())
		btn.pressed.connect(_on_chosen.bind(code))
		_buttons.add_child(btn)
		if code == Localization.current_language:
			focus_btn = btn
	if focus_btn == null:
		focus_btn = _buttons.get_child(0) as Button
	focus_btn.grab_focus()
	var tw := create_tween()
	tw.tween_property(_panel, "modulate:a", 1.0, FADE_IN)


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
