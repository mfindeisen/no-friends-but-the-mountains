extends Control
class_name MainMenuController

## Dignified atmospheric Main Menu for "no friends but the mountains".
## Displays the Zagros mountain key art with subtle living drift, plays the
## Maqam Kurd theme, and transitions cleanly into Prologue or Chapter I.

@onready var _bg_art: TextureRect = $BgArt
@onready var _fade_veil: ColorRect = $FadeVeil
@onready var _btn_prologue: Button = $LeftMargin/VBox/Buttons/BtnPrologue
@onready var _btn_chapter1: Button = $LeftMargin/VBox/Buttons/BtnChapter1
@onready var _btn_quit: Button = $LeftMargin/VBox/Buttons/BtnQuit
@onready var _content_box: MarginContainer = $LeftMargin

var _t: float = 0.0
var _launching: bool = false


func _ready() -> void:
	GameState.is_dialogue_active = false
	GameState.is_inventory_open = false
	GameState.is_transitioning = false

	_btn_prologue.pressed.connect(_on_begin_prologue)
	_btn_chapter1.pressed.connect(_on_begin_chapter1)
	_btn_quit.pressed.connect(_on_quit)

	AudioManager.start_menu_music()

	# Gentle cinematic fade-in
	_fade_veil.visible = true
	_fade_veil.color.a = 1.0
	_content_box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_fade_veil, "color:a", 0.0, 1.4)
	tw.parallel().tween_property(_content_box, "modulate:a", 1.0, 1.6)
	tw.tween_callback(func() -> void: _fade_veil.visible = false)


func _process(delta: float) -> void:
	_t += delta
	# Subtle slow breathing Ken-Burns drift on the Zagros artwork
	var s: float = 1.03 + 0.015 * sin(_t * 0.14)
	_bg_art.scale = Vector2(s, s)
	_bg_art.pivot_offset = _bg_art.size * 0.5


func _transition_to(scene_path: String) -> void:
	if _launching:
		return
	_launching = true
	AudioManager.play_choice_chime()
	_fade_veil.visible = true
	_fade_veil.color.a = 0.0
	var tw := create_tween()
	tw.tween_property(_fade_veil, "color:a", 1.0, 1.0)
	await tw.finished
	get_tree().change_scene_to_file(scene_path)


func _on_begin_prologue() -> void:
	GameState.reset_prologue()
	_transition_to("res://scenes/prologue/Prologue.tscn")


func _on_begin_chapter1() -> void:
	# Default to kelim carried if jumping straight into Act I so the player can inspect it too
	if GameState.prologue_choice == "":
		GameState.prologue_choice = "kelim"
	_transition_to("res://scenes/chapter1/Chapter1.tscn")


func _on_quit() -> void:
	get_tree().quit()
