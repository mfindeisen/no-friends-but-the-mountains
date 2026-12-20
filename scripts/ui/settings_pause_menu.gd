extends CanvasLayer
class_name SettingsPauseMenu

## Unified Audio, Display & Save/Load Settings/Pause Menu.
## Works both in the Main Menu (in_game_mode = false) and over live gameplay ([Esc]).

signal save_requested
signal closed

@export var in_game_mode: bool = true

@onready var _backdrop: ColorRect = $Backdrop
@onready var _panel: PanelContainer = $Center/Panel
@onready var _title_label: Label = $Center/Panel/VBox/HeaderRow/TitleLabel
@onready var _close_btn: Button = $Center/Panel/VBox/HeaderRow/CloseButton
@onready var _game_col: VBoxContainer = $Center/Panel/VBox/Columns/GameCol
@onready var _btn_resume: Button = $Center/Panel/VBox/Columns/GameCol/BtnResume
@onready var _btn_save: Button = $Center/Panel/VBox/Columns/GameCol/BtnSave
@onready var _btn_load: Button = $Center/Panel/VBox/Columns/GameCol/BtnLoad
@onready var _save_info_label: Label = $Center/Panel/VBox/Columns/GameCol/SaveInfoLabel
@onready var _btn_main_menu: Button = $Center/Panel/VBox/Columns/GameCol/BtnMainMenu
@onready var _btn_quit: Button = $Center/Panel/VBox/Columns/GameCol/BtnQuit

@onready var _master_slider: HSlider = $Center/Panel/VBox/Columns/SettingsCol/MasterRow/MasterSlider
@onready var _master_val: Label = $Center/Panel/VBox/Columns/SettingsCol/MasterRow/MasterVal
@onready var _music_slider: HSlider = $Center/Panel/VBox/Columns/SettingsCol/MusicRow/MusicSlider
@onready var _music_val: Label = $Center/Panel/VBox/Columns/SettingsCol/MusicRow/MusicVal
@onready var _ambience_slider: HSlider = $Center/Panel/VBox/Columns/SettingsCol/AmbienceRow/AmbienceSlider
@onready var _ambience_val: Label = $Center/Panel/VBox/Columns/SettingsCol/AmbienceRow/AmbienceVal
@onready var _btn_style: Button = $Center/Panel/VBox/Columns/SettingsCol/BtnStyle
@onready var _btn_voxel: Button = $Center/Panel/VBox/Columns/SettingsCol/BtnVoxel
@onready var _btn_quality: Button = $Center/Panel/VBox/Columns/SettingsCol/BtnQuality
@onready var _btn_fullscreen: Button = $Center/Panel/VBox/Columns/SettingsCol/BtnFullscreen
@onready var _btn_text_speed: Button = $Center/Panel/VBox/Columns/SettingsCol/BtnTextSpeed
@onready var _btn_language: Button = $Center/Panel/VBox/Columns/SettingsCol/BtnLanguage

var _is_open: bool = false
var _syncing: bool = false


func _ready() -> void:
	_set_vis(false)
	_game_col.visible = in_game_mode
	_panel.custom_minimum_size = Vector2(760, 460) if in_game_mode else Vector2(560, 410)
	var mobile: bool = GameState.is_mobile()
	_title_label.text = "Paused" if in_game_mode else "Settings"
	if mobile:
		_close_btn.text = "Resume" if in_game_mode else "Back"
		_btn_quit.visible = false
		_btn_fullscreen.visible = false
	else:
		_close_btn.text = "Resume  Esc" if in_game_mode else "Back  Esc"
		if OS.has_feature("web"):
			_btn_quit.visible = false

	_close_btn.pressed.connect(close_menu)
	_btn_resume.pressed.connect(close_menu)
	_btn_save.pressed.connect(_on_save_pressed)
	_btn_load.pressed.connect(_on_load_pressed)
	_btn_main_menu.pressed.connect(_on_main_menu_pressed)
	_btn_quit.pressed.connect(func() -> void: get_tree().quit())

	_master_slider.value_changed.connect(_on_slider_changed)
	_music_slider.value_changed.connect(_on_slider_changed)
	_ambience_slider.value_changed.connect(_on_slider_changed)
	_btn_style.pressed.connect(_on_style_pressed)
	_btn_voxel.pressed.connect(_on_voxel_pressed)
	_btn_quality.pressed.connect(_on_quality_pressed)
	_btn_fullscreen.pressed.connect(_on_fullscreen_pressed)
	_btn_text_speed.pressed.connect(_on_text_speed_pressed)
	_btn_language.pressed.connect(_on_language_pressed)

	GameState.pause_toggled.connect(_on_pause_toggled)
	GameState.pixel_style_changed.connect(_on_pixel_style_changed)
	Localization.language_changed.connect(_on_language_changed)


func _on_pixel_style_changed(_mode: int) -> void:
	_refresh_controls()


func _on_language_changed(_code: String) -> void:
	_refresh_controls()


func open_menu() -> void:
	if in_game_mode:
		if GameState.is_dialogue_active or GameState.is_transitioning:
			return
		GameState.set_pause_open(true)
	else:
		_is_open = true
		_set_vis(true)
		_refresh_controls()
		_master_slider.grab_focus()


func is_open() -> bool:
	return _is_open


func close_menu() -> void:
	if in_game_mode:
		GameState.set_pause_open(false)
	else:
		_is_open = false
		_set_vis(false)
		closed.emit()


func _on_pause_toggled(open: bool) -> void:
	if not in_game_mode:
		return
	_is_open = open
	_set_vis(open)
	if open:
		_refresh_controls()
		_btn_resume.grab_focus()


func _set_vis(vis: bool) -> void:
	_backdrop.visible = vis
	_panel.visible = vis


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo or ke.physical_keycode != KEY_ESCAPE:
		return

	if in_game_mode:
		# Let Inventory close itself on Escape first if it is open
		if GameState.is_inventory_open or GameState.is_dialogue_active or GameState.is_transitioning:
			return
		if _is_open:
			close_menu()
		else:
			open_menu()
		get_viewport().set_input_as_handled()
	else:
		if _is_open:
			close_menu()
			get_viewport().set_input_as_handled()


func _refresh_controls() -> void:
	_syncing = true
	_master_slider.value = roundf(GameState.master_volume * 100.0)
	_music_slider.value = roundf(GameState.music_volume * 100.0)
	_ambience_slider.value = roundf(GameState.ambience_volume * 100.0)
	_update_volume_labels()
	_syncing = false

	_btn_style.text = tr("Style     ‹ %s ›") % tr(GameState.get_pixel_style_name())
	_btn_voxel.text = tr("World     ‹ %s ›") % tr(GameState.get_voxel_world_name())
	_btn_quality.text = tr("Graphics  ‹ %s ›") % tr(GameState.get_render_quality_name())
	_btn_fullscreen.text = tr("Window    ‹ %s ›") % tr("Fullscreen" if GameState.fullscreen_enabled else "Windowed")
	_btn_text_speed.text = tr("Text Speed  ‹ %s ›") % tr(GameState.get_text_speed_name())
	_btn_language.text = tr("Language  ‹ %s ›") % Localization.get_language_name()

	if in_game_mode:
		var summary: Dictionary = GameState.get_save_summary()
		if summary.is_empty():
			_btn_load.disabled = true
			_save_info_label.text = "No save file yet."
		else:
			_btn_load.disabled = false
			_save_info_label.text = tr("Last saved\n%s\n%s") % [tr(String(summary.get("label", ""))), String(summary.get("timestamp", ""))]


func _update_volume_labels() -> void:
	_master_val.text = "%d%%" % int(_master_slider.value)
	_music_val.text = "%d%%" % int(_music_slider.value)
	_ambience_val.text = "%d%%" % int(_ambience_slider.value)


func _on_slider_changed(_val: float) -> void:
	if _syncing:
		return
	_update_volume_labels()
	GameState.set_audio_volumes(
		_master_slider.value / 100.0,
		_music_slider.value / 100.0,
		_ambience_slider.value / 100.0
	)


func _on_style_pressed() -> void:
	AudioManager.play_choice_chime()
	GameState.cycle_pixel_style()
	_refresh_controls()


func _on_quality_pressed() -> void:
	AudioManager.play_choice_chime()
	GameState.cycle_render_quality()
	_refresh_controls()


func _on_voxel_pressed() -> void:
	AudioManager.play_choice_chime()
	GameState.cycle_voxel_world()
	_refresh_controls()


func _on_fullscreen_pressed() -> void:
	AudioManager.play_choice_chime()
	GameState.set_fullscreen(not GameState.fullscreen_enabled)
	_refresh_controls()


func _on_text_speed_pressed() -> void:
	AudioManager.play_choice_chime()
	GameState.cycle_text_speed()
	_refresh_controls()


func _on_language_pressed() -> void:
	AudioManager.play_choice_chime()
	Localization.cycle_language()
	GameState.save_settings()
	_refresh_controls()


func _on_save_pressed() -> void:
	AudioManager.play_choice_chime()
	save_requested.emit()
	_refresh_controls()


func _on_load_pressed() -> void:
	if not GameState.has_save_game():
		return
	AudioManager.play_choice_chime()
	GameState.set_pause_open(false)
	GameState.load_saved_game()


func _on_main_menu_pressed() -> void:
	AudioManager.play_choice_chime()
	GameState.set_pause_open(false)
	SceneFader.change_scene("res://scenes/ui/MainMenu.tscn")
