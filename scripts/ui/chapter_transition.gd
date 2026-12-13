extends CanvasLayer
class_name ChapterTransition

## Full-screen atmospheric chapter card for Prologue and Chapter I transitions.

signal opening_card_finished
signal continue_requested
signal replay_requested
signal resume_explore_requested

@onready var _veil: ColorRect = $Veil
@onready var _center: CenterContainer = $Center
@onready var _kicker: Label = $Center/VBox/KickerLabel
@onready var _title: Label = $Center/VBox/TitleLabel
@onready var _subtitle: Label = $Center/VBox/SubtitleLabel
@onready var _footer: Label = $Center/VBox/FooterLabel

var _end_mode: String = "" # "", "prologue_end", "chapter1_end"


func _ready() -> void:
	_veil.color = Color(0.055, 0.07, 0.10, 1.0)
	_center.modulate.a = 0.0
	_footer.visible = false


func play_opening_card(kicker: String = "PROLOGUE", title: String = "THE VILLAGE", subtitle: String = "Zagros Mountains, Iraqi Kurdistan — 1988") -> void:
	GameState.is_transitioning = true
	_end_mode = ""
	_kicker.text = kicker
	_title.text = title
	_subtitle.text = subtitle
	_footer.visible = false
	_veil.visible = true
	_center.visible = true
	_veil.color.a = 1.0
	_center.modulate.a = 0.0

	var tw := create_tween()
	tw.tween_property(_center, "modulate:a", 1.0, 1.0)
	tw.tween_interval(1.7)
	tw.tween_property(_center, "modulate:a", 0.0, 0.85)
	tw.parallel().tween_property(_veil, "color:a", 0.0, 1.3)
	await tw.finished
	_veil.visible = false
	_center.visible = false
	GameState.is_transitioning = false
	opening_card_finished.emit()


func play_prologue_ending(choice: String) -> void:
	GameState.is_transitioning = true
	GameState.prologue_completed = true
	_kicker.text = "END OF PROLOGUE"
	_title.text = "ACT I — THE RIDGE"
	match choice:
		"kelim":
			_subtitle.text = "Avîn carried her mother's rolled kelîm into the high Zagros mist."
		"photograph":
			_subtitle.text = "Avîn kept her father's photograph safe beneath her êlek."
		_:
			_subtitle.text = "Avîn fled empty-handed into the cold dark above the burning roofs."
	_footer.text = "Press [Enter / Space / Click] to begin Act I — The Ridge   •   [R] Replay Prologue"
	_footer.visible = true

	_veil.visible = true
	_center.visible = true
	_veil.color.a = 0.0
	_center.modulate.a = 0.0

	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 1.0, 1.5)
	tw.tween_property(_center, "modulate:a", 1.0, 1.0)
	await tw.finished
	_end_mode = "prologue_end"


func play_chapter1_ending() -> void:
	GameState.is_transitioning = true
	GameState.chapter1_completed = true
	_kicker.text = "END OF ACT I — THE RIDGE"
	_title.text = "NO FRIENDS BUT THE MOUNTAINS"
	if GameState.has_water:
		_subtitle.text = "Warm nanê tîrî, cold snowmelt, and a steady fire against the Zagros mist. Morning holds—for now."
	else:
		_subtitle.text = "Warm nanê tîrî and a steady fire against the Zagros mist. Morning holds—for now."
	_footer.text = "Press [E / Space] to stay on the ridge & inspect keepsakes   •   [R] Replay from Prologue"
	_footer.visible = true

	_veil.visible = true
	_center.visible = true
	_veil.color.a = 0.0
	_center.modulate.a = 0.0

	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 1.0, 1.6)
	tw.tween_property(_center, "modulate:a", 1.0, 1.1)
	await tw.finished
	_end_mode = "chapter1_end"


func fade_out_overlay() -> void:
	_end_mode = ""
	var tw := create_tween()
	tw.tween_property(_center, "modulate:a", 0.0, 0.5)
	tw.parallel().tween_property(_veil, "color:a", 0.0, 0.8)
	await tw.finished
	_veil.visible = false
	_center.visible = false
	GameState.is_transitioning = false


func _input(event: InputEvent) -> void:
	if _end_mode == "":
		return

	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.physical_keycode == KEY_R:
			_end_mode = ""
			get_viewport().set_input_as_handled()
			replay_requested.emit()
			return

	var proceed: bool = event.is_action_pressed("interact")
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			proceed = true

	if proceed:
		var mode: String = _end_mode
		_end_mode = ""
		get_viewport().set_input_as_handled()
		if mode == "prologue_end":
			continue_requested.emit()
		elif mode == "chapter1_end":
			await fade_out_overlay()
			resume_explore_requested.emit()
