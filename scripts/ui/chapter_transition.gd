extends CanvasLayer
class_name ChapterTransition

## Atmospheric misty pre-dawn chapter transitions for Prologue & Chapter I.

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
var _auto_timer: SceneTreeTimer = null


func _ready() -> void:
	_veil.color = Color(0.11, 0.145, 0.195, 1.0)
	_center.modulate.a = 0.0
	_footer.visible = false


func play_opening_card(kicker: String = "PROLOGUE", title: String = "THE VILLAGE", subtitle: String = "Zagros Mountains, Iraqi Kurdistan — 1988", veil_color: Color = Color(0.065, 0.08, 0.115, 1.0)) -> void:
	GameState.is_transitioning = true
	_end_mode = ""
	_kicker.text = kicker
	_title.text = title
	_subtitle.text = subtitle
	_footer.visible = false
	_veil.visible = true
	_center.visible = true
	_veil.color = veil_color
	_veil.color.a = 1.0
	_center.modulate.a = 0.0

	var tw := create_tween()
	tw.tween_property(_center, "modulate:a", 1.0, 1.0)
	tw.tween_interval(1.65)
	tw.tween_property(_center, "modulate:a", 0.0, 0.85)
	tw.parallel().tween_property(_veil, "color:a", 0.0, 1.4)
	await tw.finished
	_veil.visible = false
	_center.visible = false
	GameState.is_transitioning = false
	opening_card_finished.emit()


func play_prologue_ending(choice: String) -> void:
	GameState.is_transitioning = true
	GameState.prologue_completed = true
	_kicker.text = "INTO THE ZAGROS MIST"
	_title.text = "DAWN ABOVE THE VALLEY"
	match choice:
		"kelim":
			_subtitle.text = "With her mother's heavy kelîm over her shoulder, Avîn climbed beyond the smoke."
		"photograph":
			_subtitle.text = "With Father's photograph pressed beneath her êlek, Avîn climbed beyond the smoke."
		_:
			_subtitle.text = "Empty-handed but alive, Avîn climbed into the cold dark above the burning roofs."
	_footer.text = "Continuing to Act I — The Ridge...   ([Space / Click] Skip  •  [R] Replay Prologue)"
	_footer.visible = true

	# Soft misty pre-dawn slate-blue dissolve (matches Chapter I's opening mist!)
	_veil.visible = true
	_center.visible = true
	_veil.color = Color(0.145, 0.19, 0.245, 0.0)
	_center.modulate.a = 0.0

	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 1.0, 2.0)
	tw.tween_property(_center, "modulate:a", 1.0, 1.1)
	await tw.finished
	_end_mode = "prologue_end"

	# Smoothly auto-continue into Chapter I after a dignified pause so the flow feels like a film
	_auto_timer = get_tree().create_timer(3.6)
	await _auto_timer.timeout
	if _end_mode == "prologue_end":
		_end_mode = ""
		var out_tw := create_tween()
		out_tw.tween_property(_center, "modulate:a", 0.0, 0.8)
		await out_tw.finished
		continue_requested.emit()


func play_chapter1_ending() -> void:
	GameState.is_transitioning = true
	GameState.chapter1_completed = true
	_kicker.text = "END OF CHAPTER I — THE RIDGE"
	_title.text = "NEXT: THE TRAIL TO THE ŞIKEFT"
	var parts: Array[String] = ["Warm nanê tîrî"]
	if GameState.has_tea:
		parts.append("fragrant çayê çiyayê")
	if GameState.has_water:
		parts.append("cold snowmelt")
	if GameState.shared_with_hesen:
		parts.append("and warmth shared with Bapîr Hesen")
	_subtitle.text = "%s against the gathering Zagros dusk. As truck dust rises below, the group prepares to climb toward the shepherd's cave." % ", ".join(parts)
	_footer.text = "Press [E / Space] to continue to Chapter II — The Trail to the Şikeft   •   [R] Return to Main Menu"
	_footer.visible = true

	_veil.visible = true
	_center.visible = true
	_veil.color = Color(0.11, 0.145, 0.195, 0.0)
	_center.modulate.a = 0.0

	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 1.0, 1.6)
	tw.tween_property(_center, "modulate:a", 1.0, 1.1)
	await tw.finished
	_end_mode = "chapter1_end"


func play_chapter2_ending(choice: String) -> void:
	GameState.is_transitioning = true
	GameState.chapter2_completed = true
	_kicker.text = "END OF ACT I — THE ŞIKEFT"
	_title.text = "NO FRIENDS BUT THE MOUNTAINS"
	if choice == "wait_neighbors":
		_subtitle.text = "Hidden behind ancient limestone, the small hearth holds steady through the night. At dawn you will watch the mist for neighbors before climbing the high pass."
	else:
		_subtitle.text = "Hidden behind ancient limestone, the small hearth holds steady through the night. At first light, together, you will climb over the Derbend pass."
	_footer.text = "Press [E / Space] to stay in the şikeft & inspect keepsakes   •   [R] Return to Main Menu"
	_footer.visible = true

	_veil.visible = true
	_center.visible = true
	_veil.color = Color(0.08, 0.09, 0.13, 0.0)
	_center.modulate.a = 0.0

	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 1.0, 1.7)
	tw.tween_property(_center, "modulate:a", 1.0, 1.1)
	await tw.finished
	_end_mode = "chapter2_end"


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
			continue_requested.emit()
		elif mode == "chapter2_end":
			await fade_out_overlay()
			resume_explore_requested.emit()
