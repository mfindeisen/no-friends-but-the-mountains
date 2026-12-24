extends Node

## Language selection. English text in scenes, scripts and dialogue/*.json is the message id;
## res://localization/<code>/*.json maps each English string to its translation.
## Labels, Buttons and RichTextLabels translate their text automatically, so code may keep
## assigning English strings; only "%s" templates and joined fragments need an explicit tr().
## The chosen language is persisted by GameState in user://settings.cfg.

signal language_changed(code: String)

const LOCALIZATION_DIR: String = "res://localization"
## Arabic-script fallback for Sorani. Only attached while Sorani is active: its tall line
## metrics would otherwise make every label in the pixel UI taller.
const ARABIC_FONT: FontFile = preload("res://assets/fonts/NotoSansArabic-Medium.ttf")
## Noto's line gap is built for dots and marks far above/below the line; trim it so Sorani
## lines stay close to the pixel font's rhythm.
const ARABIC_SPACING_TOP: int = -11
const ARABIC_SPACING_BOTTOM: int = -10

var _arabic_fallback: FontVariation = null
var _pixel_font: Font = null

## Order of the in-game language cycle. Names are always shown in their own language.
const LANGUAGES: Array[Dictionary] = [
	{"code": "en", "name": "English"},
	{"code": "de", "name": "Deutsch"},
	{"code": "ku", "name": "Kurdî (Kurmancî)"},
	{"code": "ckb", "name": "کوردی (سۆرانی)"},
]

var current_language: String = "en"


func _ready() -> void:
	for lang in LANGUAGES:
		_register_translation(String(lang["code"]))
	# Keep the hand-placed UI layout left-to-right in every language (Godot would otherwise
	# mirror it for "ku"). Sorani paragraphs are still shaped and read right-to-left.
	get_tree().root.set_layout_direction(Window.LAYOUT_DIRECTION_LTR)
	apply_language(_default_language(), false)


func _register_translation(code: String) -> void:
	var file_path: String = LOCALIZATION_DIR.path_join(code).path_join("strings.json")
	if not FileAccess.file_exists(file_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file_path))
	if not (parsed is Dictionary):
		push_error("Localization: could not parse " + file_path)
		return
	var translation := Translation.new()
	translation.locale = code
	var messages: Dictionary = parsed
	for key in messages:
		translation.add_message(String(key), String(messages[key]))
		# A CRLF checkout turns multi-line scene strings into "\r\n" keys; match those too.
		if String(key).contains("\n"):
			translation.add_message(String(key).replace("\n", "\r\n"), String(messages[key]))
	TranslationServer.add_translation(translation)


func _default_language() -> String:
	var os_lang: String = OS.get_locale_language()
	for lang in LANGUAGES:
		if String(lang["code"]) == os_lang:
			return os_lang
	return "en"


func is_supported(code: String) -> bool:
	for lang in LANGUAGES:
		if String(lang["code"]) == code:
			return true
	return false


func apply_language(code: String, notify: bool = true) -> void:
	if not is_supported(code):
		code = "en"
	current_language = code
	TranslationServer.set_locale(code)
	_update_font_fallback(code == "ckb")
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__nftmSetLang && window.__nftmSetLang('%s')" % code)
	if notify:
		language_changed.emit(code)


func get_arabic_font() -> Font:
	if _pixel_font == null:
		var theme: Theme = ThemeDB.get_project_theme()
		if theme != null:
			_pixel_font = theme.default_font
	if _arabic_fallback == null:
		# Arabic face first so its (trimmed) metrics set the line height; the pixel font
		# still draws Latin key hints, punctuation and digits it lacks.
		_arabic_fallback = FontVariation.new()
		_arabic_fallback.base_font = ARABIC_FONT
		_arabic_fallback.spacing_top = ARABIC_SPACING_TOP
		_arabic_fallback.spacing_bottom = ARABIC_SPACING_BOTTOM
		if _pixel_font != null:
			_arabic_fallback.fallbacks = [_pixel_font]
	return _arabic_fallback


func _update_font_fallback(needs_arabic: bool) -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	if theme == null:
		return
	if _pixel_font == null:
		_pixel_font = theme.default_font
	if needs_arabic:
		theme.default_font = get_arabic_font()
	else:
		theme.default_font = _pixel_font


func cycle_language() -> void:
	var idx: int = 0
	for i in range(LANGUAGES.size()):
		if String(LANGUAGES[i]["code"]) == current_language:
			idx = i
	apply_language(String(LANGUAGES[(idx + 1) % LANGUAGES.size()]["code"]))


func get_language_name(code: String = "") -> String:
	if code == "":
		code = current_language
	for lang in LANGUAGES:
		if String(lang["code"]) == code:
			return String(lang["name"])
	return code
