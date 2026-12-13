extends Control
class_name MainMenuController

## Warm Cozy Pixel-Miniatur Main Menu for "no friends but the mountains".
## Features the Cozy Pixel-Miniatur key art, floating dusk fireflies,
## Maqam Kurd theme, Continue Journey (Save/Load), and Audio & Settings modal.

@onready var _bg_art: TextureRect = $BgArt
@onready var _fade_veil: ColorRect = $FadeVeil
@onready var _btn_continue: Button = $LeftMargin/VBox/Buttons/BtnContinue
@onready var _btn_prologue: Button = $LeftMargin/VBox/Buttons/BtnPrologue
@onready var _btn_chapter1: Button = $LeftMargin/VBox/Buttons/BtnChapter1
@onready var _btn_chapter2: Button = $LeftMargin/VBox/Buttons/BtnChapter2
@onready var _btn_settings: Button = $LeftMargin/VBox/Buttons/BtnSettings
@onready var _btn_quit: Button = $LeftMargin/VBox/Buttons/BtnQuit
@onready var _content_box: MarginContainer = $LeftMargin
@onready var _settings_menu: SettingsPauseMenu = $SettingsMenu

var _t: float = 0.0
var _launching: bool = false


func _ready() -> void:
	GameState.is_dialogue_active = false
	GameState.is_inventory_open = false
	GameState.is_pause_open = false
	GameState.is_transitioning = false

	_btn_continue.pressed.connect(_on_continue_journey)
	_btn_prologue.pressed.connect(_on_begin_prologue)
	_btn_chapter1.pressed.connect(_on_begin_chapter1)
	_btn_chapter2.pressed.connect(_on_begin_chapter2)
	_btn_settings.pressed.connect(_on_open_settings)
	_btn_quit.pressed.connect(_on_quit)

	_refresh_continue_button()
	AudioManager.start_menu_music()

	# Warm cinematic fade-in
	_fade_veil.visible = true
	_fade_veil.color.a = 1.0
	_content_box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_fade_veil, "color:a", 0.0, 1.3)
	tw.parallel().tween_property(_content_box, "modulate:a", 1.0, 1.5)
	tw.tween_callback(func() -> void: _fade_veil.visible = false)


func _refresh_continue_button() -> void:
	var summary: Dictionary = GameState.get_save_summary()
	if summary.is_empty():
		_btn_continue.visible = false
	else:
		_btn_continue.visible = true
		_btn_continue.text = "Continue Journey  —  %s" % String(summary.get("label", ""))


func _process(delta: float) -> void:
	_t += delta
	var s: float = 1.025 + 0.012 * sin(_t * 0.16)
	_bg_art.scale = Vector2(s, s)
	_bg_art.pivot_offset = _bg_art.size * 0.5


func _input(event: InputEvent) -> void:
	if _launching:
		return
	if event.is_action_pressed("toggle_pixel_style"):
		AudioManager.play_choice_chime()
		GameState.cycle_pixel_style()
		get_viewport().set_input_as_handled()


func _on_open_settings() -> void:
	AudioManager.play_choice_chime()
	_settings_menu.open_menu()


func _on_continue_journey() -> void:
	if _launching or not GameState.has_save_game():
		return
	_launching = true
	AudioManager.play_choice_chime()
	_fade_veil.visible = true
	_fade_veil.color.a = 0.0
	var tw := create_tween()
	tw.tween_property(_fade_veil, "color:a", 1.0, 0.85)
	await tw.finished
	GameState.load_saved_game()


func _transition_to(scene_path: String) -> void:
	if _launching:
		return
	_launching = true
	AudioManager.play_choice_chime()
	_fade_veil.visible = true
	_fade_veil.color.a = 0.0
	var tw := create_tween()
	tw.tween_property(_fade_veil, "color:a", 1.0, 0.95)
	await tw.finished
	# The menu veil already covers the screen, so the persistent fader only needs to snap on.
	SceneFader.change_scene(scene_path, SceneFader.DEFAULT_COLOR, 0.05)


func _on_begin_prologue() -> void:
	GameState.reset_prologue()
	_transition_to("res://scenes/prologue/Prologue.tscn")


func _on_begin_chapter1() -> void:
	if GameState.prologue_choice == "":
		GameState.prologue_choice = "kelim"
	_transition_to("res://scenes/chapter1/Chapter1.tscn")


func _on_begin_chapter2() -> void:
	if GameState.prologue_choice == "":
		GameState.prologue_choice = "kelim"
	_transition_to("res://scenes/chapter2/Chapter2.tscn")


func _on_quit() -> void:
	get_tree().quit()
