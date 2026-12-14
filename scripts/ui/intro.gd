extends Control
class_name IntroController

## Historical introduction played when a new journey starts, before the prologue.
## Each page fades in; any key, mouse click or gamepad button advances (a press during the
## fade-in finishes the fade first). Esc skips straight to the prologue.
## Text is English message ids, translated through localization/<code>/strings.json.

const NEXT_SCENE: String = "res://scenes/prologue/Prologue.tscn"
const FADE_IN: float = 1.1
const FADE_OUT: float = 0.6

## kicker: small amber line above the text; body: the page text.
const PAGES: Array[Dictionary] = [
	{
		"kicker": "Content note",
		"body": "This game is set during the Anfal campaign, the genocide against the Kurds of Iraq in 1988. It depicts flight, loss and violence against civilians.",
	},
	{
		"kicker": "Iraqi Kurdistan · 1980–1987",
		"body": "Since 1980 Iraq has been at war with Iran. In the mountains of the north, Kurdish families have lived for generations from their fields, orchards and herds.\n\nIn 1987 Saddam Hussein's Ba'ath regime gave Ali Hassan al-Majid command over the entire Kurdish north. Thousands of villages were declared \"prohibited areas\". Any person found there was to be killed.",
	},
	{
		"kicker": "February – September 1988",
		"body": "In eight military offensives the army swept through Kurdish Iraq. The regime named them \"al-Anfal\" – \"the spoils\", after a chapter of the Qur'an.\n\nVillages were bombed, many with poison gas. On 16 March 1988 chemical weapons struck the town of Halabja: around 5,000 people died within a few hours.",
	},
	{
		"kicker": "February – September 1988",
		"body": "Families who did not escape were rounded up and taken to camps. Men and boys were separated from them, driven away and shot in the desert, buried in mass graves. Many women, children and elderly people died as well.\n\nThousands of villages were dynamited and bulldozed so that no one could return.",
	},
	{
		"kicker": "August – September 1988",
		"body": "When the war with Iran ended in August 1988, the army turned its full force on the last Kurdish valleys in the north. Tens of thousands fled on foot across the mountains toward Turkey and Iran.\n\nAccording to Human Rights Watch, between 50,000 and 100,000 people were killed during Anfal. Kurdish sources speak of up to 182,000.",
	},
	{
		"kicker": "Afterwards",
		"body": "In 2007 an Iraqi court convicted Ali Hassan al-Majid of genocide. Many countries, among them Germany in 2023, recognise Anfal as genocide.\n\nMost of the missing have never been found.",
	},
	{
		"kicker": "",
		"body": "Avîn, her family and her village are invented.\nWhat happened to families like hers is not.\n\n\"The Kurds have no friends but the mountains.\"\n– Kurdish saying",
	},
]

@onready var _text_box: VBoxContainer = $Center/VBox
@onready var _kicker: Label = $Center/VBox/Kicker
@onready var _body: Label = $Center/VBox/Body
@onready var _hint: Label = $Hint
var _page: int = -1
var _tween: Tween = null
var _fading_in: bool = false
var _leaving: bool = false


func _ready() -> void:
	GameState.is_transitioning = false
	_text_box.modulate.a = 0.0
	_hint.modulate.a = 0.0
	_show_page(0)


func _show_page(index: int) -> void:
	_page = index
	var page: Dictionary = PAGES[index]
	_kicker.text = String(page["kicker"])
	_kicker.visible = _kicker.text != ""
	_body.text = String(page["body"])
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
	if _page + 1 >= PAGES.size():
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
