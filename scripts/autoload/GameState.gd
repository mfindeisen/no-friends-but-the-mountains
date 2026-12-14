extends Node

## Central narrative, inventory, settings, and Save/Load state for "no friends but the mountains".

signal prologue_choice_made(choice: String)
signal objective_changed(text: String)
signal dialogue_state_changed(active: bool)
signal movement_weight_changed(speed_multiplier: float)
signal inventory_changed(items: Array[String])
signal item_collected(item_id: String)
signal inventory_toggled(open: bool)
signal pause_toggled(open: bool)
signal pixel_style_changed(mode: int)
signal audio_settings_changed
signal game_saved(message: String)
signal cira_covered_changed(covered: bool)

const SETTINGS_PATH: String = "user://settings.cfg"
const SAVE_PATH: String = "user://savegame.json"

## Test runs: start Godot with `-- --no-save` and neither settings nor the save game are
## written, and an existing save game is ignored (no "Continue"), so every test run starts
## from the beginning and never touches the real player data.
var saving_disabled: bool = OS.get_cmdline_user_args().has("--no-save")

const ITEM_CATALOG: Dictionary = {
	"kelim": {
		"name": "Rolled kelîm",
		"kurdish": "kelîm — Hand-woven wool rug",
		"model": "res://assets/models/kelim_rolled.glb",
		"cam_dist": 1.45,
		"description": "Two winters at Dayê's loom. Heavy woven wool in crimson, ochre, and faded indigo, carrying the faint scent of cedar smoke and winter rain.",
		"story_note": "Carried uphill from the family doorstep in 1988."
	},
	"photograph": {
		"name": "Father's Photograph",
		"kurdish": "Wêneyê bavê — Vintage paper photograph",
		"model": "res://assets/models/family_photo.glb",
		"cam_dist": 1.02,
		"description": "A worn 1981 paper print of Father standing beside the dry-stone courtyard wall in his olive şal û şapik and checkered cemedanî, before the valley darkened.",
		"story_note": "Tucked safely beneath your êlek through the night."
	},
	"firewood": {
		"name": "Dry berû Firewood",
		"kurdish": "Êzingê berû — Zagros dwarf oak",
		"model": "res://assets/models/firewood_bundle.glb",
		"cam_dist": 1.25,
		"description": "Seasoned branches of gnarled Zagros dwarf oak tied with coarse hemp cord—dry enough to wake Xaltîka Şîrîn's dying embers.",
		"story_note": "Gathered beneath the northern berû oaks on the ridge."
	},
	"cold_water": {
		"name": "Cold Mountain Water",
		"kurdish": "Ava çiyayê — Zagros spring water",
		"model": "res://assets/models/water_vessel.glb",
		"cam_dist": 0.95,
		"description": "Clear snowmelt drawn from the limestone brook. Cold enough to numb your fingers and wash the ash from your throat.",
		"story_note": "Drawn at the clear mountain river above the camp."
	},
	"nane_tiri": {
		"name": "Warm nanê tîrî",
		"kurdish": "nanê tîrî — Traditional thin Kurdish flatbread",
		"model": "res://assets/models/nane_tiri.glb",
		"cam_dist": 1.05,
		"description": "Thin sheets of traditional flatbread baked over Xaltîka Şîrîn's revived embers and folded in clean linen to hold their warmth.",
		"story_note": "Baked at the ridge campfire for Dayê."
	},
	"cehter_thyme": {
		"name": "Wild Zagros cehter",
		"kurdish": "cehter — Wild mountain thyme",
		"model": "res://assets/models/cehter_thyme_bundle.glb",
		"cam_dist": 0.95,
		"description": "A fragrant sprig of silvery mountain thyme with dusty-lavender blossoms, gathered among mossy limestone on the far bank of the snowmelt river.",
		"story_note": "Picked across the shepherd's footbridge for Xaltîka Şîrîn's çaydan."
	},
	"mountain_tea": {
		"name": "Warm çayê çiyayê",
		"kurdish": "çayê çiyayê — Mountain thyme tea",
		"model": "res://assets/models/mountain_tea_cup.glb",
		"cam_dist": 0.72,
		"description": "Glowing amber black tea steeped with fresh Zagros cehter in a waisted îstîkan glass. Its warm herbal steam softens the mountain chill.",
		"story_note": "Brewed over the revived campfire to share with Dayê and Bapîr Hesen."
	},
	"tizbi": {
		"name": "Shepherd's Olive-Wood tizbî",
		"kurdish": "tizbî — 33-bead olive-wood prayer beads",
		"model": "res://assets/models/carved_tizbi.glb",
		"cam_dist": 0.85,
		"description": "Thirty-three hand-turned olive-wood beads polished smooth by decades of thumbprints, strung on worn crimson silk. Left behind in an old stone shelter long before 1988.",
		"story_note": "Found tucked inside the mossy shepherd's ruin on the western terrace."
	},
	"cira_lamp": {
		"name": "Brass çira Oil Lamp",
		"kurdish": "çira — Portable Kurdish kerosene oil lamp",
		"model": "res://assets/models/cira_hand_lantern.glb",
		"cam_dist": 0.85,
		"description": "A dented brass kerosene lamp with a hand-blown hurricane glass chimney. Its warm flame cuts through mountain fog—and must be shielded beneath your shawl when helicopters sweep the ridges.",
		"story_note": "Carried up the Zagros goat trail toward the shepherd's şikeft."
	},
}

# Narrative flags defined in GEMINI.md
var current_chapter: String = "prologue"
var prologue_choice: String = "" # "kelim", "photograph", or "nothing"
var prologue_completed: bool = false
var prologue_escort: String = "" # Dapîr Gulê and her grandchildren: "", "escorting", or "done"
var talked_to_daye: bool = false
var talked_to_sirin: bool = false
var talked_to_rostem: bool = false
var talked_to_hesen: bool = false
var shared_with_hesen: bool = false
var talked_to_gule: bool = false # Dapîr Gulê and her grandchildren, on the ridge
var has_wood: bool = false
var has_water: bool = false
var has_thyme: bool = false
var has_tea: bool = false
var has_tizbi: bool = false
var has_bread: bool = false
var fire_restored: bool = false
var daye_fed: bool = false
var ridge_dusk_alert: bool = false
var chapter1_completed: bool = false
var helped_daye_trail: bool = false
var found_cairn: bool = false
var cave_fire_lit: bool = false
var chapter2_choice: String = "" # "border_pass" or "wait_neighbors"
var chapter2_completed: bool = false
var is_cira_covered: bool = false
var visited_gule_cave: bool = false
var sat_with_sirin_cave: bool = false
var gave_tizbi: bool = false # the prayer beads went to Xaltîka Şîrîn in the şikeft

# Keepsakes & Supplies inventory
var inventory: Array[String] = []

# Runtime UI / control state
var is_dialogue_active: bool = false
var is_inventory_open: bool = false
var is_pause_open: bool = false
var is_transitioning: bool = false
var current_objective: String = ""
var player_speed_multiplier: float = 1.0

# Persistent User Settings (saved to user://settings.cfg)
var master_volume: float = 0.85
var music_volume: float = 0.80
var ambience_volume: float = 0.85
var pixel_style_mode: int = 0 # 0 = Cozy Pixel 360p, 1 = Retro 270p, 2 = Soft Miniature HD
var fullscreen_enabled: bool = false
var text_speed_mode: int = 1 # 0 = Gentle, 1 = Normal, 2 = Fast

# Save/Load transfer payload
var _pending_load_data: Dictionary = {}


func _ready() -> void:
	_ensure_input_actions()
	load_settings()


func _ensure_input_actions() -> void:
	var bindings: Dictionary = {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E, KEY_SPACE, KEY_ENTER],
		"choice_1": [KEY_1],
		"choice_2": [KEY_2],
		"choice_3": [KEY_3],
		"inventory": [KEY_I, KEY_TAB],
		"sprint": [KEY_SHIFT],
		"toggle_pixel_style": [KEY_P],
		"toggle_cira": [KEY_F],
	}
	for action_name in bindings.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var keys: Array = bindings[action_name]
		for k in keys:
			var key_code: Key = k as Key
			var ev_phys := InputEventKey.new()
			ev_phys.physical_keycode = key_code
			if not InputMap.action_has_event(action_name, ev_phys):
				InputMap.action_add_event(action_name, ev_phys)
			var ev_log := InputEventKey.new()
			ev_log.keycode = key_code
			if not InputMap.action_has_event(action_name, ev_log):
				InputMap.action_add_event(action_name, ev_log)


# ------------------------------------------------------------------
# PERSISTENT SETTINGS (Audio, Display, Style, Text Speed)
# ------------------------------------------------------------------
func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	if cfg.has_section_key("general", "language"):
		Localization.apply_language(String(cfg.get_value("general", "language", "en")))
	master_volume = clampf(float(cfg.get_value("audio", "master", 0.85)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music", 0.80)), 0.0, 1.0)
	ambience_volume = clampf(float(cfg.get_value("audio", "ambience", 0.85)), 0.0, 1.0)
	pixel_style_mode = clampi(int(cfg.get_value("video", "pixel_style_mode", 0)), 0, 2)
	fullscreen_enabled = bool(cfg.get_value("video", "fullscreen", false))
	text_speed_mode = clampi(int(cfg.get_value("gameplay", "text_speed_mode", 1)), 0, 2)
	_apply_window_mode()
	audio_settings_changed.emit()


func save_settings() -> void:
	if saving_disabled:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "ambience", ambience_volume)
	cfg.set_value("video", "pixel_style_mode", pixel_style_mode)
	cfg.set_value("video", "fullscreen", fullscreen_enabled)
	cfg.set_value("gameplay", "text_speed_mode", text_speed_mode)
	cfg.set_value("general", "language", Localization.current_language)
	cfg.save(SETTINGS_PATH)


func set_audio_volumes(master: float, music: float, ambience: float) -> void:
	master_volume = clampf(master, 0.0, 1.0)
	music_volume = clampf(music, 0.0, 1.0)
	ambience_volume = clampf(ambience, 0.0, 1.0)
	audio_settings_changed.emit()
	save_settings()


func set_fullscreen(enabled: bool) -> void:
	fullscreen_enabled = enabled
	_apply_window_mode()
	save_settings()


func _apply_window_mode() -> void:
	var mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen_enabled else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


func cycle_text_speed() -> void:
	text_speed_mode = (text_speed_mode + 1) % 3
	save_settings()


func get_text_speed_cps() -> float:
	match text_speed_mode:
		0:
			return 30.0
		2:
			return 86.0
		_:
			return 48.0


func get_text_speed_name() -> String:
	match text_speed_mode:
		0:
			return "Gentle"
		2:
			return "Fast"
		_:
			return "Normal"


func cycle_pixel_style() -> void:
	pixel_style_mode = (pixel_style_mode + 1) % 3
	pixel_style_changed.emit(pixel_style_mode)
	save_settings()


func get_pixel_style_name() -> String:
	match pixel_style_mode:
		0:
			return "Cozy Pixel"
		1:
			return "Retro Pixel"
		_:
			return "Soft Miniature"


# ------------------------------------------------------------------
# SAVE & LOAD GAME (user://savegame.json)
# ------------------------------------------------------------------
func has_save_game() -> bool:
	# Test runs ignore the real save game, so every run starts fresh from the beginning.
	if saving_disabled:
		return false
	return FileAccess.file_exists(SAVE_PATH)


func get_save_summary() -> Dictionary:
	if not has_save_game():
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (parsed is Dictionary):
		return {}
	var d: Dictionary = parsed
	var chap: String = String(d.get("chapter", "prologue"))
	var label: String = "Prologue · The Village"
	if chap == "chapter1":
		label = "Act I · The Ridge"
	elif chap == "chapter2":
		label = "Act I · The Trail to the Şikeft"
	return {
		"chapter": chap,
		"label": label,
		"timestamp": String(d.get("timestamp", "")),
	}


func save_game(player_pos: Vector3, player_yaw: float = 0.0, silent: bool = false) -> bool:
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var stamp: String = "%04d-%02d-%02d %02d:%02d" % [
		int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1)),
		int(dt.get("hour", 0)), int(dt.get("minute", 0))
	]
	var payload: Dictionary = {
		"version": 1,
		"chapter": current_chapter,
		"timestamp": stamp,
		"player_pos": [player_pos.x, player_pos.y, player_pos.z],
		"player_yaw": player_yaw,
		"prologue_choice": prologue_choice,
		"prologue_completed": prologue_completed,
		"prologue_escort": prologue_escort,
		"talked_to_daye": talked_to_daye,
		"talked_to_sirin": talked_to_sirin,
		"talked_to_rostem": talked_to_rostem,
		"talked_to_hesen": talked_to_hesen,
		"shared_with_hesen": shared_with_hesen,
		"talked_to_gule": talked_to_gule,
		"has_wood": has_wood,
		"has_water": has_water,
		"has_thyme": has_thyme,
		"has_tea": has_tea,
		"has_tizbi": has_tizbi,
		"has_bread": has_bread,
		"fire_restored": fire_restored,
		"daye_fed": daye_fed,
		"ridge_dusk_alert": ridge_dusk_alert,
		"chapter1_completed": chapter1_completed,
		"helped_daye_trail": helped_daye_trail,
		"found_cairn": found_cairn,
		"cave_fire_lit": cave_fire_lit,
		"chapter2_choice": chapter2_choice,
		"chapter2_completed": chapter2_completed,
		"visited_gule_cave": visited_gule_cave,
		"sat_with_sirin_cave": sat_with_sirin_cave,
		"gave_tizbi": gave_tizbi,
		"inventory": inventory.duplicate(),
		"current_objective": current_objective,
	}
	if saving_disabled:
		print("[no-save] skipped writing ", SAVE_PATH)
		return true
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("Failed to open save file for writing: " + SAVE_PATH)
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	if not silent:
		game_saved.emit(tr("Game saved  (%s)") % stamp)
	return true


func load_saved_game() -> bool:
	if not has_save_game():
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed

	current_chapter = String(d.get("chapter", "prologue"))
	prologue_choice = String(d.get("prologue_choice", ""))
	prologue_completed = bool(d.get("prologue_completed", false))
	prologue_escort = String(d.get("prologue_escort", ""))
	talked_to_daye = bool(d.get("talked_to_daye", false))
	talked_to_sirin = bool(d.get("talked_to_sirin", false))
	talked_to_rostem = bool(d.get("talked_to_rostem", false))
	talked_to_hesen = bool(d.get("talked_to_hesen", false))
	shared_with_hesen = bool(d.get("shared_with_hesen", false))
	talked_to_gule = bool(d.get("talked_to_gule", false))
	has_wood = bool(d.get("has_wood", false))
	has_water = bool(d.get("has_water", false))
	has_thyme = bool(d.get("has_thyme", false))
	has_tea = bool(d.get("has_tea", false))
	has_tizbi = bool(d.get("has_tizbi", false))
	has_bread = bool(d.get("has_bread", false))
	fire_restored = bool(d.get("fire_restored", false))
	daye_fed = bool(d.get("daye_fed", false))
	ridge_dusk_alert = bool(d.get("ridge_dusk_alert", false))
	chapter1_completed = bool(d.get("chapter1_completed", false))
	helped_daye_trail = bool(d.get("helped_daye_trail", false))
	found_cairn = bool(d.get("found_cairn", false))
	cave_fire_lit = bool(d.get("cave_fire_lit", false))
	chapter2_choice = String(d.get("chapter2_choice", ""))
	chapter2_completed = bool(d.get("chapter2_completed", false))
	visited_gule_cave = bool(d.get("visited_gule_cave", false))
	sat_with_sirin_cave = bool(d.get("sat_with_sirin_cave", false))
	gave_tizbi = bool(d.get("gave_tizbi", false))
	is_cira_covered = false
	current_objective = String(d.get("current_objective", ""))

	inventory.clear()
	var saved_inv: Variant = d.get("inventory", [])
	if saved_inv is Array:
		for item in saved_inv:
			var s_id: String = String(item)
			if ITEM_CATALOG.has(s_id) and not inventory.has(s_id):
				inventory.append(s_id)

	is_dialogue_active = false
	is_inventory_open = false
	is_pause_open = false
	is_transitioning = false
	if current_chapter == "prologue" and prologue_choice == "kelim":
		player_speed_multiplier = 0.76
	else:
		player_speed_multiplier = 1.0

	_pending_load_data = d
	inventory_changed.emit(inventory)

	var target_scene: String = "res://scenes/prologue/Prologue.tscn"
	if current_chapter == "chapter1":
		target_scene = "res://scenes/chapter1/Chapter1.tscn"
	elif current_chapter == "chapter2":
		target_scene = "res://scenes/chapter2/Chapter2.tscn"
	SceneFader.change_scene(target_scene)
	return true


func has_pending_load() -> bool:
	return not _pending_load_data.is_empty()


func consume_pending_load() -> Dictionary:
	var copy: Dictionary = _pending_load_data.duplicate(true)
	_pending_load_data.clear()
	return copy


# ------------------------------------------------------------------
# CHAPTER STATE & INVENTORY
# ------------------------------------------------------------------
func reset_prologue() -> void:
	current_chapter = "prologue"
	_pending_load_data.clear()
	prologue_choice = ""
	prologue_completed = false
	prologue_escort = ""
	talked_to_daye = false
	talked_to_sirin = false
	talked_to_rostem = false
	talked_to_hesen = false
	shared_with_hesen = false
	talked_to_gule = false
	has_wood = false
	has_water = false
	has_thyme = false
	has_tea = false
	has_tizbi = false
	has_bread = false
	fire_restored = false
	daye_fed = false
	ridge_dusk_alert = false
	chapter1_completed = false
	helped_daye_trail = false
	found_cairn = false
	cave_fire_lit = false
	chapter2_choice = ""
	chapter2_completed = false
	visited_gule_cave = false
	sat_with_sirin_cave = false
	gave_tizbi = false
	is_cira_covered = false
	inventory.clear()
	is_dialogue_active = false
	is_inventory_open = false
	is_pause_open = false
	is_transitioning = false
	player_speed_multiplier = 1.0
	inventory_changed.emit(inventory)
	set_objective("Pause at the family doorstep — or flee uphill.")


func start_chapter1_state() -> void:
	current_chapter = "chapter1"
	talked_to_daye = false
	talked_to_sirin = false
	talked_to_rostem = false
	talked_to_hesen = false
	shared_with_hesen = false
	talked_to_gule = false
	has_wood = false
	has_water = false
	has_thyme = false
	has_tea = false
	has_tizbi = false
	has_bread = false
	fire_restored = false
	daye_fed = false
	ridge_dusk_alert = false
	chapter1_completed = false
	is_dialogue_active = false
	is_inventory_open = false
	is_pause_open = false
	is_transitioning = false
	set_movement_weight(1.0)
	if prologue_choice == "kelim" and not has_item("kelim"):
		add_item("kelim")
	elif prologue_choice == "photograph" and not has_item("photograph"):
		add_item("photograph")
	inventory_changed.emit(inventory)
	# Replace the previous chapter's objective immediately so it never lingers on the new HUD.
	set_objective("Speak with Dayê under the makeshift shelter.")


func start_chapter2_state() -> void:
	current_chapter = "chapter2"
	helped_daye_trail = false
	found_cairn = false
	cave_fire_lit = false
	chapter2_choice = ""
	chapter2_completed = false
	visited_gule_cave = false
	sat_with_sirin_cave = false
	gave_tizbi = false
	is_cira_covered = false
	is_dialogue_active = false
	is_inventory_open = false
	is_pause_open = false
	is_transitioning = false
	set_movement_weight(0.95)
	if prologue_choice == "kelim" and not has_item("kelim"):
		add_item("kelim")
	elif prologue_choice == "photograph" and not has_item("photograph"):
		add_item("photograph")
	if not has_item("cira_lamp"):
		add_item("cira_lamp")
	inventory_changed.emit(inventory)
	# Replace Chapter I's objective immediately so it never lingers on the new HUD.
	set_objective("Lead Dayê up the Zagros goat trail toward the şikeft. Press F to cover your çira.")


func set_cira_covered(covered: bool) -> void:
	if is_cira_covered == covered:
		return
	is_cira_covered = covered
	set_movement_weight(0.68 if covered else 0.95)
	cira_covered_changed.emit(covered)


func set_prologue_choice(choice: String) -> void:
	prologue_choice = choice
	if choice == "kelim":
		set_movement_weight(0.76)
		add_item("kelim")
	elif choice == "photograph":
		set_movement_weight(1.0)
		add_item("photograph")
	else:
		set_movement_weight(1.0)
	prologue_choice_made.emit(choice)


func add_item(item_id: String) -> void:
	if not ITEM_CATALOG.has(item_id):
		push_warning("Unknown inventory item: " + item_id)
		return
	if not inventory.has(item_id):
		inventory.append(item_id)
		inventory_changed.emit(inventory)
		item_collected.emit(item_id)


func remove_item(item_id: String) -> void:
	if inventory.has(item_id):
		inventory.erase(item_id)
		inventory_changed.emit(inventory)


func has_item(item_id: String) -> bool:
	return inventory.has(item_id)


func get_item_info(item_id: String) -> Dictionary:
	return ITEM_CATALOG.get(item_id, {})


func set_movement_weight(multiplier: float) -> void:
	player_speed_multiplier = clampf(multiplier, 0.5, 1.2)
	movement_weight_changed.emit(player_speed_multiplier)


func set_dialogue_active(active: bool) -> void:
	if is_dialogue_active == active:
		return
	is_dialogue_active = active
	if active:
		if is_inventory_open:
			set_inventory_open(false)
		if is_pause_open:
			set_pause_open(false)
	dialogue_state_changed.emit(active)


func set_inventory_open(open: bool) -> void:
	if is_inventory_open == open:
		return
	is_inventory_open = open
	if open and is_pause_open:
		set_pause_open(false)
	inventory_toggled.emit(open)


func set_pause_open(open: bool) -> void:
	if is_pause_open == open:
		return
	is_pause_open = open
	if open and is_inventory_open:
		set_inventory_open(false)
	pause_toggled.emit(open)


func set_objective(text: String) -> void:
	current_objective = text
	objective_changed.emit(text)


func can_player_move() -> bool:
	return not is_dialogue_active and not is_inventory_open and not is_pause_open and not is_transitioning
