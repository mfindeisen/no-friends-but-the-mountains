extends CanvasLayer
class_name GameHUD

## Minimalist atmospheric HUD: quiet objective line, clickable Carried & Pause/Settings badges,
## pickup/save toast, non-blocking running whispers, interaction prompt, and control hints.

@onready var _top_left: MarginContainer = $TopLeft
@onready var _objective_label: Label = $TopLeft/VBox/ObjectiveLabel
@onready var _toast_label: Label = $TopLeft/VBox/ToastLabel
@onready var _top_right: MarginContainer = $TopRight
@onready var _top_right_row: HBoxContainer = $TopRight/Row
@onready var _lamp_btn: Button = $TopRight/Row/LampButton
@onready var _inventory_btn: Button = $TopRight/Row/InventoryButton
@onready var _menu_btn: Button = $TopRight/Row/MenuButton
@onready var _bottom_whisper: MarginContainer = $BottomWhisper
@onready var _whisper_panel: PanelContainer = $BottomWhisper/WhisperPanel
@onready var _whisper_speaker: Label = $BottomWhisper/WhisperPanel/VBox/WhisperSpeaker
@onready var _whisper_text: Label = $BottomWhisper/WhisperPanel/VBox/WhisperText
@onready var _bottom_center: MarginContainer = $BottomCenter
@onready var _prompt_panel: PanelContainer = $BottomCenter/PromptPanel
@onready var _prompt_label: Label = $BottomCenter/PromptPanel/PromptLabel
@onready var _bottom_right: MarginContainer = $BottomRight
@onready var _controls_label: Label = $BottomRight/ControlsLabel

var _whisper_tween: Tween = null
var _toast_tween: Tween = null
## Whispers that arrive while a dialogue, the inventory or the menu is open wait here and
## play, one after the other, once the way is clear. Each entry: [speaker, accent, text, duration].
var _whisper_queue: Array = []
var _whisper_current: Array = []
const WHISPER_QUEUE_MAX: int = 3
## The key hints in the corner go once the player has talked to someone (for the rest of
## the session, across chapters): after that they only take attention from the scene.
static var _controls_learned: bool = false
var _top_left_tween: Tween = null


func _ready() -> void:
	_prompt_panel.visible = false
	_toast_label.visible = false
	# The prompt doubles as a button: clicking it is the same as pressing E.
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_prompt_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_prompt_panel.gui_input.connect(_on_prompt_gui_input)
	_whisper_panel.visible = false

	_lamp_btn.pressed.connect(func() -> void:
		if not GameState.is_dialogue_active and not GameState.is_transitioning:
			get_tree().call_group("player", "toggle_cira_cover")
	)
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
	GameState.cira_holding_changed.connect(_on_cira_state_changed)
	GameState.cira_covered_changed.connect(_on_cira_state_changed)
	Localization.language_changed.connect(_on_language_changed)
	get_viewport().size_changed.connect(_apply_safe_area)
	GameState.safe_insets_changed.connect(_apply_safe_area)

	_refresh_static_labels()
	_on_inventory_changed(GameState.inventory)
	_on_cira_state_changed(GameState.is_cira_covered)
	_controls_label.visible = not _controls_learned
	_apply_safe_area()
	if GameState.current_objective != "":
		_on_objective_changed(GameState.current_objective)


func _on_language_changed(_code: String) -> void:
	_on_inventory_changed(GameState.inventory)
	_refresh_static_labels()


func _refresh_static_labels() -> void:
	var mobile: bool = GameState.is_mobile()
	_menu_btn.text = tr("Menu") if mobile else tr("Esc  Menu")
	_controls_label.text = tr("Tap  move & interact     Double-tap  run") if mobile else tr("WASD  move     Shift  run     E  interact")
	_on_cira_state_changed(GameState.is_cira_covered)


func _on_cira_state_changed(_val: bool) -> void:
	_lamp_btn.visible = GameState.is_holding_cira
	var mobile: bool = GameState.is_mobile()
	if GameState.is_cira_covered:
		_lamp_btn.text = tr("Uncover lamp") if mobile else tr("F  Uncover lamp")
	else:
		_lamp_btn.text = tr("Cover lamp") if mobile else tr("F  Cover lamp")


func _apply_safe_area() -> void:
	if not GameState.is_mobile():
		return
	var insets: Vector4 = GameState.get_safe_insets(get_viewport().get_visible_rect().size)
	var inset_left: int = int(insets.x)
	var inset_top: int = int(insets.y)
	var inset_right: int = int(insets.z)
	var inset_bottom: int = int(insets.w)
	# The Web shell's fullscreen button sits in the bottom-right corner: keep the hint clear of it.
	var fs_button_gap: int = 96 if OS.has_feature("web") else 0
	_top_left.add_theme_constant_override("margin_left", 28 + inset_left)
	_top_left.add_theme_constant_override("margin_top", 24 + inset_top)
	_top_right.add_theme_constant_override("margin_right", 24 + inset_right)
	_top_right.add_theme_constant_override("margin_top", 20 + inset_top)
	_bottom_center.add_theme_constant_override("margin_bottom", 60 + inset_bottom)
	_bottom_right.add_theme_constant_override("margin_right", 24 + inset_right + fs_button_gap)
	_bottom_right.add_theme_constant_override("margin_bottom", 14 + inset_bottom)
	_bottom_whisper.add_theme_constant_override("margin_bottom", inset_bottom)


func show_interact_prompt(label_text: String) -> void:
	if GameState.is_dialogue_active or GameState.is_inventory_open or GameState.is_pause_open or GameState.is_transitioning:
		_prompt_panel.visible = false
		return
	_prompt_label.text = tr(label_text) if GameState.is_mobile() else ("E   " + tr(label_text))
	_prompt_panel.visible = true


func hide_interact_prompt() -> void:
	_prompt_panel.visible = false


func _on_prompt_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_prompt_panel.accept_event()
			get_tree().call_group("player", "interact_with_current")


## `wait_turn`: let a whisper that is still showing finish first instead of replacing it.
func show_whisper(speaker: String, accent_hex: String, text: String, duration: float = 5.5, wait_turn: bool = false) -> void:
	var entry: Array = [speaker, accent_hex, text, duration]
	if _ui_blocked() or (wait_turn and not _whisper_current.is_empty()):
		_queue_whisper(entry, false)
		return
	_play_whisper(entry)


func _ui_blocked() -> bool:
	return GameState.is_dialogue_active or GameState.is_inventory_open or GameState.is_pause_open


func _queue_whisper(entry: Array, front: bool) -> void:
	for queued: Array in _whisper_queue:
		if queued[2] == entry[2]:
			return
	if front:
		_whisper_queue.push_front(entry)
	else:
		_whisper_queue.append(entry)
	while _whisper_queue.size() > WHISPER_QUEUE_MAX:
		_whisper_queue.pop_front()


func _play_next_whisper() -> void:
	if _ui_blocked() or _whisper_queue.is_empty():
		return
	_play_whisper(_whisper_queue.pop_front())


func _play_whisper(entry: Array) -> void:
	var speaker: String = entry[0]
	var accent_hex: String = entry[1]
	var text: String = entry[2]
	var duration: float = entry[3]
	if _whisper_tween != null and _whisper_tween.is_valid():
		_whisper_tween.kill()
	_whisper_current = entry
	_whisper_speaker.text = speaker
	_whisper_speaker.add_theme_color_override("font_color", Color(accent_hex))
	_whisper_text.text = text
	_whisper_panel.visible = true
	_whisper_panel.modulate.a = 0.0
	_whisper_tween = create_tween()
	_whisper_tween.tween_property(_whisper_panel, "modulate:a", 1.0, 0.4)
	_whisper_tween.tween_interval(duration)
	_whisper_tween.tween_property(_whisper_panel, "modulate:a", 0.0, 0.7)
	_whisper_tween.tween_callback(func() -> void:
		_whisper_panel.visible = false
		_whisper_current = []
		_play_next_whisper()
	)


func _on_objective_changed(text: String) -> void:
	_objective_label.text = text
	var tw := create_tween()
	_objective_label.modulate.a = 0.0
	tw.tween_property(_objective_label, "modulate:a", 1.0, 0.65)


func _on_inventory_changed(items: Array[String]) -> void:
	var count: int = items.size()
	_inventory_btn.text = (tr("Carried  %d") if GameState.is_mobile() else tr("I  Carried  %d")) % count


func _on_item_collected(item_id: String) -> void:
	var info: Dictionary = GameState.get_item_info(item_id)
	var item_name: String = String(info.get("name", item_id))
	if GameState.is_keepsake(item_id):
		_show_toast(tr("%s  added to keepsakes") % tr(item_name))
	else:
		_show_toast(tr("Carrying  %s") % tr(item_name))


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
		if _whisper_panel.visible and not _whisper_current.is_empty():
			# Cut off mid-way: it plays again from the start afterwards.
			if _whisper_tween != null and _whisper_tween.is_valid():
				_whisper_tween.kill()
			_queue_whisper(_whisper_current, true)
			_whisper_current = []
		_whisper_panel.visible = false
	else:
		_play_next_whisper.call_deferred()
	if GameState.is_dialogue_active:
		_controls_learned = true
	_controls_label.visible = not blocked and not _controls_learned
	_top_right_row.visible = not GameState.is_dialogue_active and not GameState.is_pause_open
	# The objective line steps back while people talk (the conversation shot fills the frame).
	if _top_left_tween != null and _top_left_tween.is_valid():
		_top_left_tween.kill()
	_top_left_tween = create_tween()
	_top_left_tween.tween_property(_top_left, "modulate:a", 0.0 if GameState.is_dialogue_active else 1.0, 0.5)
