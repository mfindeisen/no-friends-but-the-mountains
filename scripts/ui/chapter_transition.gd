extends CanvasLayer
class_name ChapterTransition

## Chapter title cards and end-of-chapter screens.

signal opening_card_finished
signal continue_requested
signal resume_explore_requested

## Background of every title and end card: warm soot black (#14110F), matching
## SceneFader.DEFAULT_COLOR so scene changes fade through the same colour.
const VEIL_COLOR := Color(0.0784, 0.0667, 0.0588, 1.0)

@onready var _veil: ColorRect = $Veil
@onready var _center: CenterContainer = $Center
@onready var _kicker: Label = $Center/VBox/KickerLabel
@onready var _title: Label = $Center/VBox/TitleLabel
@onready var _subtitle: Label = $Center/VBox/SubtitleLabel
@onready var _footer: Label = $Center/VBox/FooterLabel

## Shown on every end-of-chapter card: the card waits for the player, nothing else.
const FOOTER_CONTINUE: String = "Click or press any key to continue"

var _end_mode: String = "" # "", "prologue_end", "chapter1_end", "chapter2_end"


func _ready() -> void:
	_veil.color = VEIL_COLOR
	_center.modulate.a = 0.0
	_footer.visible = false


func play_opening_card(kicker: String = "Prologue", title: String = "The Village", subtitle: String = "Zagros, 1988", veil_color: Color = VEIL_COLOR) -> void:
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
	_kicker.text = "Into the mist"
	_title.text = "Dawn above the Valley"
	match choice:
		"kelim":
			_subtitle.text = "With her mother's heavy kelîm over her shoulder, Avîn climbed beyond the smoke."
		"photograph":
			_subtitle.text = "With Father's photograph pressed beneath her êlek, Avîn climbed beyond the smoke."
		_:
			_subtitle.text = "Empty-handed but alive, Avîn climbed into the cold dark above the burning roofs."
	_footer.text = FOOTER_CONTINUE
	_footer.visible = true

	_veil.visible = true
	_center.visible = true
	_veil.color = Color(VEIL_COLOR, 0.0)
	_center.modulate.a = 0.0

	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 1.0, 2.0)
	tw.tween_property(_center, "modulate:a", 1.0, 1.1)
	await tw.finished
	_end_mode = "prologue_end"


func play_chapter1_ending() -> void:
	GameState.is_transitioning = true
	GameState.chapter1_completed = true
	_kicker.text = "End of Chapter I"
	_title.text = "The Ridge"
	var parts: Array[String] = [tr("Warm nanê tîrî")]
	if GameState.has_tea:
		parts.append(tr("fragrant çayê çiyayê"))
	if GameState.has_water:
		parts.append(tr("cold snowmelt"))
	if GameState.shared_with_hesen:
		parts.append(tr("and warmth shared with Bapîr Hesen"))
	_subtitle.text = tr("%s against the gathering Zagros dusk. As truck dust rises below, the group prepares to climb toward the shepherd's cave.") % ("، " if Localization.current_language == "ckb" else ", ").join(parts)
	_footer.text = FOOTER_CONTINUE
	_footer.visible = true

	_veil.visible = true
	_center.visible = true
	_veil.color = Color(VEIL_COLOR, 0.0)
	_center.modulate.a = 0.0

	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 1.0, 1.6)
	tw.tween_property(_center, "modulate:a", 1.0, 1.1)
	await tw.finished
	_end_mode = "chapter1_end"


func play_chapter2_ending(choice: String) -> void:
	GameState.is_transitioning = true
	GameState.chapter2_completed = true
	_kicker.text = "End of Act I"
	_title.text = "No Friends but the Mountains"
	if choice == "wait_neighbors":
		_subtitle.text = "Behind the bend in the rock, the small fire held through the night. At first light they watched the fog for a red scarf—and for anyone else still on the road."
	else:
		_subtitle.text = "Behind the bend in the rock, the small fire held through the night. Before first light they left a cairn with red wool at the cave mouth and a full çaydan on the hearth, and climbed into the cloud toward the Derbend pass."
	_footer.text = FOOTER_CONTINUE
	_footer.visible = true

	_veil.visible = true
	_center.visible = true
	_veil.color = Color(VEIL_COLOR, 0.0)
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

	# Any key, click or pad button carries on.
	var proceed: bool = false
	if event is InputEventKey:
		var ke := event as InputEventKey
		proceed = ke.pressed and not ke.echo
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		proceed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventJoypadButton:
		proceed = (event as InputEventJoypadButton).pressed

	if proceed:
		var mode: String = _end_mode
		_end_mode = ""
		get_viewport().set_input_as_handled()
		if mode == "prologue_end":
			var out_tw := create_tween()
			out_tw.tween_property(_center, "modulate:a", 0.0, 0.8)
			await out_tw.finished
			continue_requested.emit()
		elif mode == "chapter1_end":
			continue_requested.emit()
		elif mode == "chapter2_end":
			await fade_out_overlay()
			resume_explore_requested.emit()
