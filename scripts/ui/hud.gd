extends CanvasLayer
class_name GameHUD

## Minimalist atmospheric HUD: quiet objective line, clickable Keepsakes & Pause/Settings badges,
## pickup/save toast, non-blocking running whispers, interaction prompt, and control hints.

@onready var _objective_label: Label = $TopLeft/VBox/ObjectiveLabel
@onready var _toast_label: Label = $TopLeft/VBox/ToastLabel
@onready var _top_right_row: HBoxContainer = $TopRight/Row
@onready var _inventory_btn: Button = $TopRight/Row/InventoryButton
@onready var _menu_btn: Button = $TopRight/Row/MenuButton
@onready var _whisper_panel: PanelContainer = $BottomWhisper/WhisperPanel
@onready var _whisper_speaker: Label = $BottomWhisper/WhisperPanel/VBox/WhisperSpeaker
@onready var _whisper_text: Label = $BottomWhisper/WhisperPanel/VBox/WhisperText
@onready var _prompt_panel: PanelContainer = $BottomCenter/PromptPanel
@onready var _prompt_label: Label = $BottomCenter/PromptPanel/PromptLabel
@onready var _controls_label: Label = $BottomRight/ControlsLabel

var _whisper_tween: Tween = null
var _toast_tween: Tween = null


func _ready() -> void:
	_prompt_panel.visible = false
	_toast_label.visible = false
	_whisper_panel.visible = false

	_inventory_btn.pressed.connect(func() -> void:
		if not GameState.is_dialogue_active and not GameState.is_transitioning:
			GameState.set_inventory_open(not GameState.is_inventory_open)
	)
	_menu_btn.pressed.connect(func() -> void:
		if not GameState.is_dialogue_active and not GameState.is_transitioning:
			GameState.set_pause_open(not GameState.is_pause_open)
	)

	GameState.objective_changed.connect(_on_objective_changed)
	GameState.inventory_changed.connect(_on_inventory_changed)
	GameState.item_collected.connect(_on_item_collected)
	GameState.pixel_style_changed.connect(_on_pixel_style_changed)
	GameState.game_saved.connect(_show_toast)
	GameState.dialogue_state_changed.connect(_on_ui_state_changed)
	GameState.inventory_toggled.connect(_on_ui_state_changed)
	GameState.pause_toggled.connect(_on_ui_state_changed)
	Localization.language_changed.connect(func(_c: String) -> void: _on_inventory_changed(GameState.inventory))

	_on_inventory_changed(GameState.inventory)
	if GameState.current_objective != "":
		_on_objective_changed(GameState.current_objective)


func show_interact_prompt(label_text: String) -> void:
	if GameState.is_dialogue_active or GameState.is_inventory_open or GameState.is_pause_open or GameState.is_transitioning:
		_prompt_panel.visible = false
		return
	_prompt_label.text = "E   " + tr(label_text)
	_prompt_panel.visible = true


func hide_interact_prompt() -> void:
	_prompt_panel.visible = false


func show_whisper(speaker: String, accent_hex: String, text: String, duration: float = 5.5) -> void:
	if GameState.is_dialogue_active or GameState.is_inventory_open or GameState.is_pause_open:
		return
	if _whisper_tween != null and _whisper_tween.is_valid():
		_whisper_tween.kill()
	_whisper_speaker.text = speaker
	_whisper_speaker.add_theme_color_override("font_color", Color(accent_hex))
	_whisper_text.text = text
	_whisper_panel.visible = true
	_whisper_panel.modulate.a = 0.0
	_whisper_tween = create_tween()
	_whisper_tween.tween_property(_whisper_panel, "modulate:a", 1.0, 0.4)
	_whisper_tween.tween_interval(duration)
	_whisper_tween.tween_property(_whisper_panel, "modulate:a", 0.0, 0.7)
	_whisper_tween.tween_callback(func() -> void: _whisper_panel.visible = false)


func _on_objective_changed(text: String) -> void:
	_objective_label.text = text
	var tw := create_tween()
	_objective_label.modulate.a = 0.0
	tw.tween_property(_objective_label, "modulate:a", 1.0, 0.65)


func _on_inventory_changed(items: Array[String]) -> void:
	var count: int = items.size()
	_inventory_btn.text = tr("I  Keepsakes  %d") % count


func _on_item_collected(item_id: String) -> void:
	var info: Dictionary = GameState.get_item_info(item_id)
	var item_name: String = String(info.get("name", item_id))
	_show_toast(tr("%s  added to keepsakes") % tr(item_name))


func _on_pixel_style_changed(_mode: int) -> void:
	_show_toast(tr("Style  %s") % tr(GameState.get_pixel_style_name()))


func _show_toast(msg: String) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.text = msg
	_toast_label.visible = true
	_toast_label.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_label, "modulate:a", 1.0, 0.35)
	_toast_tween.tween_interval(3.6)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.65)
	_toast_tween.tween_callback(func() -> void: _toast_label.visible = false)


func _on_ui_state_changed(_active: bool) -> void:
	var blocked: bool = GameState.is_dialogue_active or GameState.is_inventory_open or GameState.is_pause_open
	if blocked:
		_prompt_panel.visible = false
		_whisper_panel.visible = false
	_controls_label.visible = not blocked
	_top_right_row.visible = not GameState.is_dialogue_active and not GameState.is_pause_open
