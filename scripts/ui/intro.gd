extends Control
class_name IntroController

## Historical introduction played when a new game starts, before the prologue.
## Each page fades in; any key, mouse click or gamepad button advances (a press during the
## fade-in finishes the fade first). Esc skips straight to the prologue.
## Text is English message ids, translated through localization/<code>/strings.json.

const NEXT_SCENE: String = "res://scenes/prologue/Prologue.tscn"
const FADE_IN: float = 1.1
const FADE_OUT: float = 0.6

## The pages live in dialogue/intro.json: {"pages": [{"kicker", "body"}, ...]}.
## kicker: small amber line above the text (may be empty); body: the page text.
const PAGES_FILE: String = "res://dialogue/intro.json"

@onready var _text_box: VBoxContainer = $Center/VBox
@onready var _kicker: Label = $Center/VBox/Kicker
@onready var _body: Label = $Center/VBox/Body
@onready var _hint: Label = $Hint
var _pages: Array = []
var _page: int = -1
var _tween: Tween = null
var _fading_in: bool = false
var _leaving: bool = false


func _ready() -> void:
	GameState.is_transitioning = false
	_text_box.modulate.a = 0.0
	_hint.modulate.a = 0.0
	_pages = _load_pages()
	if _pages.is_empty():
		_leave()
		return
	SceneFader.prewarm_scene(NEXT_SCENE)
	_show_page(0)


func _load_pages() -> Array:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PAGES_FILE))
	if parsed is Dictionary and (parsed as Dictionary).get("pages") is Array:
		return (parsed as Dictionary)["pages"]
	push_error("Intro pages missing or invalid: " + PAGES_FILE)
	return []


func _show_page(index: int) -> void:
	_page = index
	var page: Dictionary = _pages[index]
	_kicker.text = String(page.get("kicker", ""))
	_kicker.visible = _kicker.text != ""
	_body.text = String(page.get("body", ""))
	_fading_in = true
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(_text_box, "modulate:a", 1.0, FADE_IN)
	_tween.parallel().tween_property(_hint, "modulate:a", 0.55, FADE_IN * 1.6)
	_tween.tween_callback(func() -> void: _fading_in = false)


func _advance() -> void:
	if _leaving:
		return
	if _fading_in:
		# First press only completes the fade so nobody skips a page by accident.
		_kill_tween()
		_text_box.modulate.a = 1.0
		_hint.modulate.a = 0.55
		_fading_in = false
		return
	if _page + 1 >= _pages.size():
		_leave()
		return
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(_text_box, "modulate:a", 0.0, FADE_OUT)
	_tween.tween_callback(_show_page.bind(_page + 1))


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	_kill_tween()
	var tw := create_tween()
	tw.tween_property(_text_box, "modulate:a", 0.0, FADE_OUT)
	tw.parallel().tween_property(_hint, "modulate:a", 0.0, FADE_OUT)
	await tw.finished
	SceneFader.change_scene(NEXT_SCENE, SceneFader.DEFAULT_COLOR, 0.05)


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null


func _input(event: InputEvent) -> void:
	if _leaving:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		get_viewport().set_input_as_handled()
		if ke.keycode == KEY_ESCAPE:
			_leave()
		else:
			_advance()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			get_viewport().set_input_as_handled()
			_advance()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			get_viewport().set_input_as_handled()
			if jb.button_index == JOY_BUTTON_START:
				_leave()
			else:
				_advance()
