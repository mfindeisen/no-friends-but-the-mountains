extends CanvasLayer
class_name ChapterTransition

## Chapter title cards and end-of-chapter screens.

signal opening_card_finished
signal continue_requested
signal resume_explore_requested

## Background of every title and end card: pure black (#000000), matching
## SceneFader.DEFAULT_COLOR so scene changes fade through the same colour.
const VEIL_COLOR := Color(0.0, 0.0, 0.0, 1.0)

@onready var _veil: ColorRect = $Veil
@onready var _center: CenterContainer = $Center
@onready var _kicker: Label = $Center/VBox/KickerLabel
@onready var _title: Label = $Center/VBox/TitleLabel
@onready var _subtitle: Label = $Center/VBox/SubtitleLabel
@onready var _footer: Label = $Center/VBox/FooterLabel

## Shown on every end-of-chapter card: the card waits for the player, nothing else.
const FOOTER_CONTINUE: String = "Click or press any key to continue"

## Historical afterword shown after the last chapter's end card (moved out of the intro so the
## intro runs straight toward August 1988, and this lands after the player has lost people).
const AFTERWORD_KICKER: String = "Afterwards"
## The first paragraph follows from the choice in the border yard. Source: Human Rights Watch,
## "Genocide in Iraq: The Anfal Campaign Against the Kurds" (1993), chapters 11 and 12.
const AFTERWORD_BODY: String = "Many who had fled came back under the amnesty of 6 September 1988. According to Human Rights Watch, they were assigned to settlements and had to sign that they would face the death penalty if they moved away without permission. Some who gave themselves up under the amnesty were killed all the same.\n\nIraq did not build its poison-gas arsenal alone. Western companies, many of them from West Germany, supplied equipment and chemical precursors. German firms helped equip the plants near Samarra that made mustard gas and nerve agents.\n\nIn 1996 a German court gave three businessmen from these firms suspended sentences for breaking export law. In 2007 an Iraqi court convicted Ali Hassan al-Majid of genocide. The parliaments of Sweden, Norway and the United Kingdom have recognised Anfal as genocide. The Bundestag has not.\n\nMost of the disappeared have never been found."

var _end_mode: String = "" # "", "prologue_end", "chapter1_end", "chapter2_end", "chapter3_end", "chapter4_end", "act1_afterword"


func get_end_mode() -> String:
	return _end_mode


## Opening title card metadata for each playable chapter scene, or {} for non-chapter scenes.
## Single source of truth shared by SceneFader (immediate loading card) and fallback opening cards.
static func card_info_for_scene(scene_path: String) -> Dictionary:
	match scene_path:
		"res://scenes/prologue/Prologue.tscn":
			return {
				"kicker": "Prologue",
				"title": "The Village",
				"subtitle": "Kurdistan, 1988",
			}
		"res://scenes/chapter1/Chapter1.tscn":
			return {
				"kicker": "Chapter I",
				"title": "The Ridge",
				"subtitle": "The ledge above the valley, next morning",
			}
		"res://scenes/chapter2/Chapter2.tscn":
			return {
				"kicker": "Chapter II",
				"title": "The Trail to the Cave",
				"subtitle": "The goat path, at dusk",
			}
		"res://scenes/chapter3/Chapter3.tscn":
			var sub: String = "The high pass, under lifted cloud" if GameState.chapter2_choice == "wait_neighbors" else "The high pass, at first light"
			return {
				"kicker": "Chapter III",
				"title": "The Derbend Pass",
				"subtitle": sub,
			}
		"res://scenes/chapter4/Chapter4.tscn":
			return {
				"kicker": "Chapter IV",
				"title": "The Border Valley",
				"subtitle": "The other side of the pass, late summer 1988",
			}
		_:
			return {}


func emit_opening_card_finished() -> void:
	opening_card_finished.emit()


func _ready() -> void:
	_veil.color = VEIL_COLOR
	_center.modulate.a = 0.0
	_footer.visible = false
	if SceneFader.is_loading_chapter():
		# SceneFader owns the black veil and opening title card during chapter loads.
		_veil.visible = false
		_center.visible = false
		return
	# A loaded save starts without an opening card, so nothing else would lift the veil.
	if GameState.has_pending_load():
		_center.visible = false
		var tw := create_tween()
		tw.tween_property(_veil, "color:a", 0.0, 0.9)
		tw.tween_callback(func() -> void: _veil.visible = false)


func play_opening_card(kicker: String = "Prologue", title: String = "The Village", subtitle: String = "Kurdistan, 1988", veil_color: Color = VEIL_COLOR) -> void:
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
	SceneFader.prewarm_scene("res://scenes/chapter1/Chapter1.tscn")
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
	SceneFader.prewarm_scene("res://scenes/chapter2/Chapter2.tscn")
	_kicker.text = "End of Chapter I"
	_title.text = "The Ridge"
	# One image, not a list of what was gathered; it only follows what came up from the doorstep.
	match GameState.prologue_choice:
		"kelim":
			_subtitle.text = "Dayê folded her kelîm small and tied it up for the climb. Below, dust rose behind the trucks; after dark they would climb to the shepherds' cave."
		"photograph":
			_subtitle.text = "Dayê held Father's photograph to the last of the light. Below, dust rose behind the trucks; after dark they would climb to the shepherds' cave."
		_:
			_subtitle.text = "Dayê ate the warm bread slowly, as if there were time. Below, dust rose behind the trucks; after dark they would climb to the shepherds' cave."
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
	SceneFader.prewarm_scene("res://scenes/chapter3/Chapter3.tscn")
	_kicker.text = "End of Chapter II"
	_title.text = "The Trail to the Cave"
	if choice == "wait_neighbors":
		_subtitle.text = "Behind the bend in the rock, the small fire held through the night. Nobody came up out of the fog but a shepherd's boy. When the cloud lifted they covered the embers and set out for the pass, under an open sky."
	else:
		_subtitle.text = "Behind the bend in the rock, the small fire held through the night. Before first light they left a cairn with red wool at the cave mouth and a full çaydan on the hearth, and climbed into the cloud towards the Derbend pass."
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


func play_chapter3_ending(scarf_answer: String) -> void:
	GameState.is_transitioning = true
	GameState.chapter3_completed = true
	SceneFader.prewarm_scene("res://scenes/chapter4/Chapter4.tscn")
	_kicker.text = "End of Chapter III"
	_title.text = "The Derbend Pass"
	if scarf_answer == "hope":
		_subtitle.text = "Hêvî wore the red scarf around her collar and walked ahead of everyone, down towards the border valley."
	else:
		_subtitle.text = "Hêvî tied the red wool around Azad's wrist so the wind couldn't take it again. Together they crossed the line of stones and started down the other side."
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
	_end_mode = "chapter3_end"


func play_chapter4_ending(choice: String) -> void:
	GameState.is_transitioning = true
	GameState.chapter4_completed = true
	_kicker.text = "End of Chapter IV"
	_title.text = "The Border Valley"
	if choice == "cross_back":
		_subtitle.text = "Before dawn they folded their bundles and joined the families on the road. At the first bend Dayê turned round once. Nobody at the wire wrote down how many went."
	else:
		_subtitle.text = "They stayed behind the wire, counted each morning as guests. At dusk the trucks drove past the gate and nobody wrote down the missing names."
	_footer.text = FOOTER_CONTINUE
	_footer.visible = true

	_veil.visible = true
	_center.visible = true
	_veil.color = Color(VEIL_COLOR, 0.0)
	_center.modulate.a = 0.0

	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 1.0, 1.8)
	tw.tween_property(_center, "modulate:a", 1.0, 1.1)
	await tw.finished
	_end_mode = "chapter4_end"


## Cross-fades the last end card into the historical afterword (same veil, no title).
func _show_act1_afterword() -> void:
	var tw := create_tween()
	tw.tween_property(_center, "modulate:a", 0.0, 0.8)
	await tw.finished
	_kicker.text = AFTERWORD_KICKER
	_title.visible = false
	_subtitle.text = AFTERWORD_BODY
	await _fit_card()
	tw = create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(_center, "modulate:a", 1.0, 1.4)
	await tw.finished
	_end_mode = "act1_afterword"


## The afterword is the longest card, and in Soranî every line of it stands taller: it would
## run off the top and bottom of the screen. Until it fits, widens the column, then closes
## up the lines, then takes a smaller letter. Called while the card is faded out.
func _fit_card() -> void:
	var column := _subtitle.get_parent() as VBoxContainer
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var width: float = column.custom_minimum_size.x
	var wide: float = maxf(width, minf(1080.0, screen.x - 80.0))
	var spacing: int = _subtitle.get_theme_constant("line_spacing")
	var letter: int = _subtitle.get_theme_font_size("font_size")
	for step: Array in [[width, 0, 0], [wide, 0, 0], [wide, 6, 0], [wide, 10, 2], [wide, 12, 4]]:
		column.custom_minimum_size.x = float(step[0])
		_subtitle.add_theme_constant_override("line_spacing", spacing - int(step[1]))
		_subtitle.add_theme_font_size_override("font_size", letter - int(step[2]))
		await get_tree().process_frame
		await get_tree().process_frame
		if column.get_combined_minimum_size().y <= screen.y - 64.0:
			return


func fade_out_overlay() -> void:
	_end_mode = ""
	var tw := create_tween()
	tw.tween_property(_center, "modulate:a", 0.0, 0.5)
	tw.parallel().tween_property(_veil, "color:a", 0.0, 0.8)
	await tw.finished
	_veil.visible = false
	_center.visible = false
	_title.visible = true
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
			continue_requested.emit()
		elif mode == "chapter3_end":
			continue_requested.emit()
		elif mode == "chapter4_end":
			_show_act1_afterword()
		elif mode == "act1_afterword":
			await fade_out_overlay()
			resume_explore_requested.emit()
