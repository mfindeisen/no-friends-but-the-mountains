extends CanvasLayer
class_name DialogueController

## Data-driven dialogue box with handcrafted pixel-art Kurdish character portraits,
## configurable typewriter reveal speed, and 1-3 narrative choices.
##
## A line or a choice may carry a condition, "if": "flag", "!flag", "flag=value",
## "flag!=value" or "has:item_id", several of them joined with " & " (checked against
## GameState when the node starts), so one node can hold the echoes of earlier choices.

signal node_started(node_id: String)
signal dialogue_finished(node_id: String)
signal choice_selected(choice_id: String)
## A line may carry "cue": "<name>" (a sound or small action the chapter plays as the line
## appears, e.g. Bapîr Hesen starting to hum).
signal line_cue(cue: String)

@export_file("*.json") var dialogue_file: String = "res://dialogue/prologue.json"

const PORTRAIT_MAP: Dictionary = {
	"Avîn": "res://assets/textures/portraits/portrait_avin.png",
	"Dayê": "res://assets/textures/portraits/portrait_daye.png",
	"Xaltîka Şîrîn": "res://assets/textures/portraits/portrait_sirin.png",
	"Mam Rostem": "res://assets/textures/portraits/portrait_rostem.png",
	"Bapîr Hesen": "res://assets/textures/portraits/portrait_hesen.png",
	"Dapîr Gulê": "res://assets/textures/portraits/portrait_gule.png",
	"Hêvî": "res://assets/textures/portraits/portrait_hevi.png",
	"Azad": "res://assets/textures/portraits/portrait_azad.png",
	"Silêman": "res://assets/textures/portraits/portrait_villager.png",
}

## Kurdish cultural terms explained quietly in the dialogue footer the first time they
## appear in a playthrough (longest phrases first so compound terms match before roots).
## The dialogue keeps only forms of address and things without a plain English word;
## everyday things (oak, thyme, cave, lamp, bread, tea) are translated like the rest.
const KURDISH_GLOSSARY: Array[Dictionary] = [
	{"key": "xwede", "gloss": "Xwedê te biparêze — God protect you"},
	{"key": "keca_min", "gloss": "keça min — my daughter"},
	{"key": "xaltik", "extra": "xaltîka", "gloss": "Xaltîk — Auntie (respectful address)"},
	{"key": "caydan", "gloss": "çaydan — stacked teapot"},
	{"key": "tembur", "gloss": "tembûr — long-necked lute"},
	{"key": "kelim", "gloss": "kelîm — hand-woven wool rug"},
	{"key": "tanur", "gloss": "tanûr — clay bread oven"},
	{"key": "tizbi", "gloss": "tizbî — prayer beads"},
	{"key": "lawik", "gloss": "lawik — traditional sung ballad"},
	{"key": "bapir", "gloss": "Bapîr — Grandfather / Elder"},
	{"key": "dapir", "gloss": "Dapîr — Grandmother"},
	{"key": "daye", "gloss": "Dayê — Mother"},
	{"key": "elek", "gloss": "êlek — embroidered vest"},
	{"key": "mam", "gloss": "Mam — Uncle (respectful address)"},
]

const WORD_CHARS: String = "abcdefghijklmnopqrstuvwxyz0123456789îêûşçäöüß"

@onready var _panel: PanelContainer = $Margin/Panel
@onready var _portrait_frame: PanelContainer = $Margin/Panel/MainRow/PortraitFrame
@onready var _portrait_texture: TextureRect = $Margin/Panel/MainRow/PortraitFrame/PortraitTexture
@onready var _accent_bar: ColorRect = $Margin/Panel/MainRow/Content/HeaderRow/AccentBar
@onready var _speaker_label: Label = $Margin/Panel/MainRow/Content/HeaderRow/SpeakerLabel
@onready var _body_label: RichTextLabel = $Margin/Panel/MainRow/Content/BodyLabel
@onready var _choices_box: VBoxContainer = $Margin/Panel/MainRow/Content/ChoicesBox
@onready var _glossary_label: Label = $Margin/Panel/MainRow/Content/BottomRow/GlossaryLabel
@onready var _continue_hint: Label = $Margin/Panel/MainRow/Content/BottomRow/ContinueHint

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


func is_open() -> bool:
	return _is_open


func is_showing_choices() -> bool:
	return _showing_choices


## Returns the first applicable line dictionary for a dialogue node (useful for HUD whispers).
func get_first_line(node_id: String) -> Dictionary:
	if not _data.has(node_id):
		return {}
	var entry: Dictionary = _data[node_id]
	var lines: Array = (entry.get("lines", []) as Array).filter(_applies)
	if lines.is_empty() or not (lines[0] is Dictionary):
		return {}
	return lines[0] as Dictionary


## Advances the current line (or completes the typewriter reveal if still typing).
func advance_line() -> void:
	if not _is_open or _showing_choices:
		return
	var total_chars: int = _body_label.get_total_character_count()
	if _body_label.visible_characters >= 0 and _body_label.visible_characters < total_chars:
		_body_label.visible_characters = total_chars
		_on_line_fully_revealed()
	else:
		_line_index += 1
		_show_current_line()


## The open node's camera wish: "wide" keeps the follow view (no conversation shot,
## no zoom), e.g. a chapter's first lines right after its title card.
func current_camera() -> String:
	if _current_node_id == "" or not _data.has(_current_node_id):
		return ""
	return String((_data[_current_node_id] as Dictionary).get("camera", ""))


## Who speaks in the node that is open (display names, each once, in order).
func current_speakers() -> PackedStringArray:
	var out := PackedStringArray()
	for line in _lines:
		if line is Dictionary:
			var sp: String = String((line as Dictionary).get("speaker", ""))
			if sp != "" and not out.has(sp):
				out.append(sp)
	return out


func pick_choice(index: int) -> void:
	_pick_choice(index)


func start_dialogue(node_id: String) -> void:
	if not _data.has(node_id):
		push_warning("Dialogue node missing: " + node_id)
		return
	var entry: Dictionary = _data[node_id]
	_current_node_id = node_id
	_lines = (entry.get("lines", []) as Array).filter(_applies)
	_choices = (entry.get("choices", []) as Array).filter(_applies)
	_line_index = 0
	_showing_choices = false
	_is_open = true
	_panel.visible = true
	_choices_box.visible = false
	GameState.set_dialogue_active(true)
	node_started.emit(node_id)
	_show_current_line()


func _applies(entry: Variant) -> bool:
	return not (entry is Dictionary) or condition_holds(String((entry as Dictionary).get("if", "")))


func condition_holds(cond: String) -> bool:
	cond = cond.strip_edges()
	if cond == "":
		return true
	if cond.contains(" & "):
		for part in cond.split(" & "):
			if not condition_holds(part):
				return false
		return true
	if cond.begins_with("has:"):
		return GameState.has_item(cond.substr(4))
	if cond.begins_with("!"):
		return not _truthy(_flag(cond.substr(1)))
	var neq: int = cond.find("!=")
	if neq > 0:
		return str(_flag(cond.substr(0, neq))) != cond.substr(neq + 2)
	var eq: int = cond.find("=")
	if eq > 0:
		return str(_flag(cond.substr(0, eq))) == cond.substr(eq + 1)
	return _truthy(_flag(cond))


func _flag(flag_name: String) -> Variant:
	if not GameState.STORY_FLAGS.has(flag_name):
		push_warning("Dialogue condition names an unknown flag: " + flag_name)
		return null
	return GameState.get(flag_name)


func _truthy(v: Variant) -> bool:
	if v is String:
		return v != ""
	return v != null and bool(v)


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
			return
		# A node may hand over to another one without a choice ("next"): the
		# conversation just carries on, and only the last node reports finished.
		var follow: String = String((_data[_current_node_id] as Dictionary).get("next", ""))
		if follow != "" and _data.has(follow):
			start_dialogue(follow)
		else:
			_close_dialogue()
		return

	var line: Dictionary = _lines[_line_index]
	var speaker: String = String(line.get("speaker", ""))
	var accent_hex: String = String(line.get("accent", "#E5A94C"))
	var text: String = String(line.get("text", ""))

	_speaker_label.text = speaker
	_accent_bar.color = Color(accent_hex)
	var cue: String = String(line.get("cue", ""))
	if cue != "":
		line_cue.emit(cue)
	_update_portrait(speaker)
	_body_label.text = text
	_update_glossary_footer(speaker + " " + text)
	_reveal_speed = GameState.get_text_speed_cps()
	_reveal_progress = 0.0
	_continue_hint.visible = true
	_continue_hint.modulate.a = 0.0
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
		_continue_hint.modulate.a = 1.0


func _present_choices() -> void:
	_showing_choices = true
	_continue_hint.visible = false
	_continue_hint.modulate.a = 0.0
	for child in _choices_box.get_children():
		child.queue_free()

	var choice_texts: PackedStringArray = PackedStringArray()
	for i in range(_choices.size()):
		var choice: Dictionary = _choices[i]
		choice_texts.append(String(choice.get("label", "")))
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%d   %s" % [i + 1, tr(String(choice.get("label", "")))]
		var idx: int = i
		btn.pressed.connect(func() -> void: _pick_choice(idx))
		_choices_box.add_child(btn)

	_choices_box.visible = true
	_update_glossary_footer(" ".join(choice_texts), true)


func _update_glossary_footer(source_text: String, keep_existing: bool = false) -> void:
	if _glossary_label == null:
		return
	# Kurdish locales already understand Kurdish terms natively.
	if Localization.current_language == "ku" or Localization.current_language == "ckb":
		_glossary_label.text = ""
		_glossary_label.modulate.a = 0.0
		return

	var work: String = source_text.to_lower()
	var fresh: PackedStringArray = PackedStringArray()
	if keep_existing and _glossary_label.text != "":
		fresh.append(_glossary_label.text)

	for entry in KURDISH_GLOSSARY:
		var key: String = String(entry["key"])
		var gloss: String = String(entry["gloss"])
		var pats: Array[String] = []
		var extra: String = String(entry.get("extra", ""))
		if extra != "":
			pats.append(extra)
		pats.append(gloss.split(" — ")[0].to_lower())
		var matched: bool = false
		for pat in pats:
			var res: Array = _mask_whole_word(work, pat)
			if bool(res[0]):
				work = String(res[1])
				matched = true
		if matched and GameState.mark_glossary_seen(key):
			fresh.append(tr(gloss))

	if fresh.is_empty():
		_glossary_label.text = ""
		_glossary_label.modulate.a = 0.0
	else:
		_glossary_label.text = "  ·  ".join(fresh)
		_glossary_label.modulate.a = 1.0


func _mask_whole_word(haystack: String, needle: String) -> Array:
	var found_any: bool = false
	var nlen: int = needle.length()
	var hlen: int = haystack.length()
	var pos: int = haystack.find(needle, 0)
	var out: String = haystack
	while pos != -1:
		var before_ok: bool = (pos == 0) or (WORD_CHARS.find(out.substr(pos - 1, 1)) == -1)
		var after_pos: int = pos + nlen
		var after_ok: bool = (after_pos >= hlen) or (WORD_CHARS.find(out.substr(after_pos, 1)) == -1)
		if before_ok and after_ok:
			found_any = true
			out = out.substr(0, pos) + " ".repeat(nlen) + out.substr(after_pos)
		pos = out.find(needle, after_pos)
	return [found_any, out]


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
		advance_line()


func _close_dialogue() -> void:
	var finished_id: String = _current_node_id
	_is_open = false
	_showing_choices = false
	_panel.visible = false
	_choices_box.visible = false
	GameState.set_dialogue_active(false)
	dialogue_finished.emit(finished_id)
