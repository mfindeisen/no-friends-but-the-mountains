extends CanvasLayer
class_name DialogueController

## Data-driven dialogue box with cozy handcrafted pixel-art Kurdish character portraits,
## configurable typewriter reveal speed, and 1-3 narrative choices.

signal dialogue_finished(node_id: String)
signal choice_selected(choice_id: String)

@export_file("*.json") var dialogue_file: String = "res://dialogue/prologue.json"

const PORTRAIT_MAP: Dictionary = {
	"Avîn": "res://assets/textures/portraits/portrait_avin.png",
	"Dayê": "res://assets/textures/portraits/portrait_daye.png",
	"Xaltîka Şîrîn": "res://assets/textures/portraits/portrait_sirin.png",
	"Mam Rostem": "res://assets/textures/portraits/portrait_rostem.png",
	"Bapîr Hesen": "res://assets/textures/portraits/portrait_hesen.png",
	"Fleeing Villager": "res://assets/textures/portraits/portrait_villager.png",
}

@onready var _panel: PanelContainer = $Margin/Panel
@onready var _portrait_frame: PanelContainer = $Margin/Panel/MainRow/PortraitFrame
@onready var _portrait_texture: TextureRect = $Margin/Panel/MainRow/PortraitFrame/PortraitTexture
@onready var _accent_bar: ColorRect = $Margin/Panel/MainRow/Content/HeaderRow/AccentBar
@onready var _speaker_label: Label = $Margin/Panel/MainRow/Content/HeaderRow/SpeakerLabel
@onready var _body_label: RichTextLabel = $Margin/Panel/MainRow/Content/BodyLabel
@onready var _choices_box: VBoxContainer = $Margin/Panel/MainRow/Content/ChoicesBox
@onready var _continue_hint: Label = $Margin/Panel/MainRow/Content/ContinueHint

var _data: Dictionary = {}
var _current_node_id: String = ""
var _current_portrait_speaker: String = ""
var _portrait_cache: Dictionary = {}
var _lines: Array = []
var _line_index: int = 0
var _choices: Array = []
var _is_open: bool = false
var _showing_choices: bool = false
var _reveal_progress: float = 0.0
var _reveal_speed: float = 48.0


func _ready() -> void:
	_load_dialogue_file()
	_panel.visible = false
	_choices_box.visible = false


func _load_dialogue_file() -> void:
	if not FileAccess.file_exists(dialogue_file):
		push_error("Dialogue file not found: " + dialogue_file)
		return
	var raw: String = FileAccess.get_file_as_string(dialogue_file)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_data = parsed
	else:
		push_error("Failed to parse dialogue JSON: " + dialogue_file)


func start_dialogue(node_id: String) -> void:
	if not _data.has(node_id):
		push_warning("Dialogue node missing: " + node_id)
		return
	var entry: Dictionary = _data[node_id]
	_current_node_id = node_id
	_lines = entry.get("lines", [])
	_choices = entry.get("choices", [])
	_line_index = 0
	_showing_choices = false
	_is_open = true
	_panel.visible = true
	_choices_box.visible = false
	GameState.set_dialogue_active(true)
	_show_current_line()


func _update_portrait(speaker: String) -> void:
	if speaker == _current_portrait_speaker:
		return
	_current_portrait_speaker = speaker

	if not PORTRAIT_MAP.has(speaker):
		_portrait_frame.visible = false
		return

	var tex_path: String = String(PORTRAIT_MAP[speaker])
	var tex: Texture2D = null
	if _portrait_cache.has(tex_path):
		tex = _portrait_cache[tex_path] as Texture2D
	elif ResourceLoader.exists(tex_path):
		tex = load(tex_path) as Texture2D
		if tex != null:
			_portrait_cache[tex_path] = tex

	if tex == null:
		_portrait_frame.visible = false
		return

	_portrait_texture.texture = tex
	_portrait_frame.visible = true
	_portrait_texture.modulate.a = 0.45
	var tw := create_tween()
	tw.tween_property(_portrait_texture, "modulate:a", 1.0, 0.16)


func _show_current_line() -> void:
	if _line_index >= _lines.size():
		if _choices.size() > 0:
			_present_choices()
		else:
			_close_dialogue()
		return

	var line: Dictionary = _lines[_line_index]
	var speaker: String = String(line.get("speaker", ""))
	var accent_hex: String = String(line.get("accent", "#E5A94C"))
	var text: String = String(line.get("text", ""))

	_speaker_label.text = speaker
	_accent_bar.color = Color(accent_hex)
	_update_portrait(speaker)
	_body_label.text = text
	_reveal_speed = GameState.get_text_speed_cps()
	_reveal_progress = 0.0
	_continue_hint.visible = false
	_choices_box.visible = false

	if _reveal_speed <= 0.0:
		_body_label.visible_characters = -1
		_on_line_fully_revealed()
	else:
		_body_label.visible_characters = 0


func _process(delta: float) -> void:
	if not _is_open or _showing_choices:
		return
	if _reveal_speed <= 0.0:
		return
	var total_chars: int = _body_label.get_total_character_count()
	if _body_label.visible_characters >= 0 and _body_label.visible_characters < total_chars:
		_reveal_progress += delta * _reveal_speed
		_body_label.visible_characters = mini(int(_reveal_progress), total_chars)
		if _body_label.visible_characters >= total_chars:
			_on_line_fully_revealed()


func _on_line_fully_revealed() -> void:
	var is_last_line: bool = _line_index >= _lines.size() - 1
	if is_last_line and _choices.size() > 0:
		_present_choices()
	else:
		_continue_hint.visible = true


func _present_choices() -> void:
	_showing_choices = true
	_continue_hint.visible = false
	for child in _choices_box.get_children():
		child.queue_free()

	for i in range(_choices.size()):
		var choice: Dictionary = _choices[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "[%d]  %s" % [i + 1, String(choice.get("label", ""))]
		btn.add_theme_font_size_override("font_size", 16)
		btn.add_theme_color_override("font_color", Color("#F5EFE4"))
		btn.add_theme_color_override("font_hover_color", Color("#FFD27D"))
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.16, 0.14, 0.21, 0.90)
		style.border_color = Color(0.90, 0.68, 0.34, 0.48)
		style.set_border_width_all(1)
		style.set_corner_radius_all(8)
		style.content_margin_left = 14
		style.content_margin_right = 14
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		btn.add_theme_stylebox_override("normal", style)
		var hover := style.duplicate() as StyleBoxFlat
		hover.bg_color = Color(0.26, 0.19, 0.22, 0.96)
		hover.border_color = Color("#FFCE6E")
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("focus", hover)
		var idx: int = i
		btn.pressed.connect(func() -> void: _pick_choice(idx))
		_choices_box.add_child(btn)

	_choices_box.visible = true


func _pick_choice(index: int) -> void:
	if index < 0 or index >= _choices.size():
		return
	var choice: Dictionary = _choices[index]
	var choice_id: String = String(choice.get("id", ""))
	var next_node: String = String(choice.get("next", ""))
	AudioManager.play_choice_chime()
	_showing_choices = false
	_choices_box.visible = false
	choice_selected.emit(choice_id)
	if next_node != "" and _data.has(next_node):
		start_dialogue(next_node)
	else:
		_close_dialogue()


func _input(event: InputEvent) -> void:
	if not _is_open:
		return

	if _showing_choices:
		if event.is_action_pressed("choice_1"):
			_pick_choice(0)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("choice_2"):
			_pick_choice(1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("choice_3"):
			_pick_choice(2)
			get_viewport().set_input_as_handled()
		return

	var advance_pressed: bool = event.is_action_pressed("interact")
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			advance_pressed = true

	if advance_pressed:
		get_viewport().set_input_as_handled()
		var total_chars: int = _body_label.get_total_character_count()
		if _body_label.visible_characters >= 0 and _body_label.visible_characters < total_chars:
			_body_label.visible_characters = total_chars
			_on_line_fully_revealed()
		else:
			_line_index += 1
			_show_current_line()


func _close_dialogue() -> void:
	var finished_id: String = _current_node_id
	_is_open = false
	_showing_choices = false
	_panel.visible = false
	_choices_box.visible = false
	GameState.set_dialogue_active(false)
	dialogue_finished.emit(finished_id)
