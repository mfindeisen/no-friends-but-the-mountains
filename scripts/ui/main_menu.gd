extends Control
class_name MainMenuController

## Title screen: key art, dithered scrim and a plain type menu (pixel_theme.tres).
## Mouse hover and keyboard/gamepad focus are unified: hovering an entry focuses it,
## and the focused entry shows the amber pixel arrow.

const ARROW: Texture2D = preload("res://assets/ui/pixel/arrow.png")
const ARROW_BLANK: Texture2D = preload("res://assets/ui/pixel/arrow_blank.png")
const GITHUB_URL: String = "https://github.com/mfindeisen/no-friends-but-the-mountains"

@onready var _bg_art: TextureRect = $BgArt
@onready var _bg_style_filter: ColorRect = $BgStyleFilter
@onready var _fade_veil: ColorRect = $FadeVeil
@onready var _btn_continue: Button = $LeftMargin/VBox/Buttons/BtnContinue
@onready var _continue_info: Label = $LeftMargin/VBox/Buttons/ContinueInfo
@onready var _btn_prologue: Button = $LeftMargin/VBox/Buttons/BtnPrologue
@onready var _btn_chapter1: Button = $LeftMargin/VBox/Buttons/BtnChapter1
@onready var _btn_chapter2: Button = $LeftMargin/VBox/Buttons/BtnChapter2
@onready var _btn_chapter3: Button = $LeftMargin/VBox/Buttons/BtnChapter3
@onready var _btn_settings: Button = $LeftMargin/VBox/Buttons/BtnSettings
@onready var _btn_language: Button = $LeftMargin/VBox/Buttons/BtnLanguage
@onready var _btn_history: Button = $LeftMargin/VBox/Buttons/BtnHistory
@onready var _btn_credits: Button = $LeftMargin/VBox/Buttons/BtnCredits
@onready var _btn_quit: Button = $LeftMargin/VBox/Buttons/BtnQuit
@onready var _content_box: MarginContainer = $LeftMargin
@onready var _title: Label = $LeftMargin/VBox/Title
@onready var _version_label: Label = $VersionLabel
@onready var _history_overlay: ColorRect = $HistoryOverlay
@onready var _btn_close_history: Button = $HistoryOverlay/Center/Panel/VBox/BtnCloseHistory
@onready var _credits_overlay: ColorRect = $CreditsOverlay
@onready var _credits_version: Label = $CreditsOverlay/Center/Panel/VBox/Version
@onready var _btn_github: Button = $CreditsOverlay/Center/Panel/VBox/BtnGitHub
@onready var _btn_close_credits: Button = $CreditsOverlay/Center/Panel/VBox/BtnCloseCredits
@onready var _settings_menu: SettingsPauseMenu = $SettingsMenu

var _t: float = 0.0
var _launching: bool = false


func _ready() -> void:
	GameState.is_dialogue_active = false
	GameState.is_inventory_open = false
	GameState.is_pause_open = false
	GameState.is_transitioning = false

	_btn_continue.pressed.connect(_on_continue_game)
	_btn_prologue.pressed.connect(_on_begin_prologue)
	_btn_chapter1.pressed.connect(_on_begin_chapter1)
	_btn_chapter2.pressed.connect(_on_begin_chapter2)
	_btn_chapter3.pressed.connect(_on_begin_chapter3)
	_btn_settings.pressed.connect(_on_open_settings)
	_btn_language.pressed.connect(_on_cycle_language)
	_btn_history.pressed.connect(_on_open_history)
	_btn_credits.pressed.connect(_on_open_credits)
	_btn_quit.pressed.connect(_on_quit)
	_btn_github.pressed.connect(_on_open_github)
	_btn_close_history.pressed.connect(_on_close_history)
	_btn_close_credits.pressed.connect(_on_close_credits)
	_refresh_version_labels()
	_history_overlay.visible = false
	_credits_overlay.visible = false
	Localization.language_changed.connect(_on_language_changed)
	GameState.pixel_style_changed.connect(_on_pixel_style_changed)
	_on_pixel_style_changed(GameState.pixel_style_mode)

	_refresh_continue_button()
	# Chapters appear in the menu once the player has reached them.
	_btn_chapter1.visible = GameState.is_chapter_unlocked(1)
	_btn_chapter2.visible = GameState.is_chapter_unlocked(2)
	_btn_chapter3.visible = GameState.is_chapter_unlocked(3)
	if GameState.is_mobile():
		_btn_quit.visible = false
		_apply_safe_area()
		get_viewport().size_changed.connect(_apply_safe_area)
		GameState.safe_insets_changed.connect(_apply_safe_area)
	elif OS.has_feature("web"):
		_btn_quit.visible = false
	_refresh_language_button()
	_setup_menu_items()
	AudioManager.start_menu_music()

	# Warm cinematic fade-in
	_fade_veil.visible = true
	_fade_veil.color.a = 1.0
	_content_box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_fade_veil, "color:a", 0.0, 1.3)
	tw.parallel().tween_property(_content_box, "modulate:a", 1.0, 1.5)
	tw.tween_callback(func() -> void: _fade_veil.visible = false)
	_focus_first_item()


func _on_language_changed(_code: String) -> void:
	_refresh_language_button()
	_refresh_version_labels()


func _game_version() -> String:
	return "v" + String(ProjectSettings.get_setting("application/config/version", "0.4.0"))


func _refresh_version_labels() -> void:
	var ver: String = _game_version()
	_version_label.text = ver
	_credits_version.text = tr("Version %s") % ver


func _on_pixel_style_changed(mode: int) -> void:
	if _bg_style_filter != null and _bg_style_filter.material is ShaderMaterial:
		CozyStyleOverlay.apply_mode_to_material(_bg_style_filter.material as ShaderMaterial, mode)


func _menu_items() -> Array[Button]:
	return [_btn_continue, _btn_prologue, _btn_chapter1, _btn_chapter2, _btn_chapter3, _btn_settings, _btn_language, _btn_history, _btn_credits, _btn_quit]


func _setup_menu_items() -> void:
	for btn in _menu_items():
		btn.icon = ARROW_BLANK
		btn.expand_icon = false
		btn.focus_entered.connect(_on_item_focus.bind(btn, true))
		btn.focus_exited.connect(_on_item_focus.bind(btn, false))
		btn.mouse_entered.connect(func() -> void:
			if not _launching and not _settings_menu_open():
				btn.grab_focus())
	_settings_menu.closed.connect(_focus_first_item)


func _on_item_focus(btn: Button, focused: bool) -> void:
	btn.icon = ARROW if focused else ARROW_BLANK


func _focus_first_item() -> void:
	for btn in _menu_items():
		if btn.visible:
			btn.grab_focus()
			return


func _settings_menu_open() -> bool:
	return _settings_menu.is_open() or _history_overlay.visible or _credits_overlay.visible


func _refresh_continue_button() -> void:
	var summary: Dictionary = GameState.get_save_summary()
	var has_save: bool = not summary.is_empty()
	_btn_continue.visible = has_save
	_continue_info.visible = has_save
	if has_save:
		_continue_info.text = String(summary.get("label", "")).replace(" — ", " · ")


func _refresh_language_button() -> void:
	_btn_language.text = tr("Language  ‹ %s ›") % Localization.get_language_name()
	_apply_script_sizes()


## Arabic-script glyphs are much taller than the pixel font at the same size, so the
## Sorani title and entries are set smaller to keep the whole column on screen.
func _apply_script_sizes() -> void:
	var arabic: bool = Localization.current_language == "ckb"
	_title.add_theme_font_size_override("font_size", 50 if arabic else 72)
	_title.add_theme_constant_override("line_spacing", -22 if arabic else -10)
	for btn in [_btn_continue, _btn_prologue, _btn_settings, _btn_language, _btn_history, _btn_credits, _btn_quit]:
		if arabic:
			btn.add_theme_font_size_override("font_size", 28)
		else:
			btn.remove_theme_font_size_override("font_size")


func _on_cycle_language() -> void:
	if _launching:
		return
	AudioManager.play_choice_chime()
	Localization.cycle_language()
	GameState.save_settings()


## BgArt is linearly filtered (texture_filter in the scene): with nearest sampling this
## slow sub-pixel zoom made pixel columns pop in and out, so the art seemed to wobble.
func _process(delta: float) -> void:
	_t += delta
	var s: float = 1.025 + 0.012 * sin(_t * 0.16)
	_bg_art.scale = Vector2(s, s)
	_bg_art.pivot_offset = _bg_art.size * 0.5


func _input(event: InputEvent) -> void:
	if _launching:
		return
	if _history_overlay.visible and event.is_action_pressed("ui_cancel"):
		_on_close_history()
		get_viewport().set_input_as_handled()
		return
	if _credits_overlay.visible and event.is_action_pressed("ui_cancel"):
		_on_close_credits()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_pixel_style"):
		AudioManager.play_choice_chime()
		GameState.cycle_pixel_style()
		get_viewport().set_input_as_handled()


func _on_open_settings() -> void:
	AudioManager.play_choice_chime()
	_settings_menu.open_menu()


func _on_open_history() -> void:
	AudioManager.play_choice_chime()
	_history_overlay.visible = true
	_btn_close_history.grab_focus()


func _on_close_history() -> void:
	AudioManager.play_choice_chime()
	_history_overlay.visible = false
	_btn_history.grab_focus()


func _on_open_credits() -> void:
	AudioManager.play_choice_chime()
	_credits_overlay.visible = true
	_btn_close_credits.grab_focus()


func _on_close_credits() -> void:
	AudioManager.play_choice_chime()
	_credits_overlay.visible = false
	_btn_credits.grab_focus()


func _on_open_github() -> void:
	AudioManager.play_choice_chime()
	OS.shell_open(GITHUB_URL)


func _on_continue_game() -> void:
	if _launching or not GameState.has_save_game():
		return
	_launching = true
	AudioManager.play_choice_chime()
	_fade_veil.visible = true
	_fade_veil.color.a = 0.0
	var tw := create_tween()
	tw.tween_property(_fade_veil, "color:a", 1.0, 0.85)
	await tw.finished
	GameState.load_saved_game(0.05)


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
	# The historical introduction plays first and then hands over to the prologue.
	_transition_to("res://scenes/ui/Intro.tscn")


## Starting a chapter from the menu without having played what came before (in this
## session): the doorstep choice falls back to the kelîm.
func _on_begin_chapter1() -> void:
	if GameState.prologue_choice == "":
		GameState.prologue_choice = "kelim"
	_transition_to("res://scenes/chapter1/Chapter1.tscn")


func _on_begin_chapter2() -> void:
	if GameState.prologue_choice == "":
		GameState.prologue_choice = "kelim"
	_transition_to("res://scenes/chapter2/Chapter2.tscn")


func _on_begin_chapter3() -> void:
	if GameState.prologue_choice == "":
		GameState.prologue_choice = "kelim"
	if GameState.chapter2_choice == "":
		GameState.chapter2_choice = "border_pass"
	_transition_to("res://scenes/chapter3/Chapter3.tscn")


func _apply_safe_area() -> void:
	var insets: Vector4 = GameState.get_safe_insets(get_viewport().get_visible_rect().size)
	# The left column holds the title and buttons: keep it clear of a notch / Dynamic Island
	# on the left; the version label in the bottom-right corner clears the right one.
	_content_box.add_theme_constant_override("margin_left", 72 + int(insets.x))
	_content_box.add_theme_constant_override("margin_top", 64 + int(insets.y))
	_content_box.add_theme_constant_override("margin_bottom", 40 + int(insets.w))
	_version_label.offset_right = -32.0 - insets.z
	_version_label.offset_left = -160.0 - insets.z
	_version_label.offset_bottom = -20.0 - insets.w
	_version_label.offset_top = -48.0 - insets.w


func _on_quit() -> void:
	get_tree().quit()
