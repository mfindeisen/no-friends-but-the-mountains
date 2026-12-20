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
signal voxel_world_changed(mode: int)
signal game_saved(message: String)
signal cira_holding_changed(holding: bool)
signal cira_covered_changed(covered: bool)
## Notch / Dynamic Island insets changed (e.g. the phone was turned 180° in landscape, which
## moves the island to the other side without changing the viewport size).
signal safe_insets_changed

const SETTINGS_PATH: String = "user://settings.cfg"
const SAVE_PATH: String = "user://savegame.json"

## Test runs: start Godot with `-- --no-save` and neither settings nor the save game are
## written, and an existing save game is ignored (no "Continue"), so every test run starts
## from the beginning and never touches the real player data.
var saving_disabled: bool = OS.get_cmdline_user_args().has("--no-save")

## Story flags: name -> [default, chapter]. A chapter start resets its own flags to the
## defaults; a new game resets all of them.
const STORY_FLAGS: Dictionary = {
	"prologue_choice": ["", "prologue"],
	"prologue_completed": [false, "prologue"],
	"prologue_escort": ["", "prologue"],
	"prologue_waited_for_dapir_gule": [true, "prologue"],
	"talked_to_daye": [false, "chapter1"],
	"talked_to_sirin": [false, "chapter1"],
	"talked_to_rostem": [false, "chapter1"],
	"talked_to_hesen": [false, "chapter1"],
	"shared_with_hesen": [false, "chapter1"],
	"talked_to_gule": [false, "chapter1"],
	"has_wood": [false, "chapter1"],
	"has_water": [false, "chapter1"],
	"has_thyme": [false, "chapter1"],
	"has_tea": [false, "chapter1"],
	"has_tizbi": [false, "chapter1"],
	"has_bread": [false, "chapter1"],
	"fire_restored": [false, "chapter1"],
	"daye_fed": [false, "chapter1"],
	"ridge_dusk_alert": [false, "chapter1"],
	"father_answer": ["", "chapter1"],
	"chapter1_completed": [false, "chapter1"],
	"helped_daye_trail": [false, "chapter2"],
	"found_cairn": [false, "chapter2"],
	"cave_fire_lit": [false, "chapter2"],
	"chapter2_choice": ["", "chapter2"],
	"chapter2_completed": [false, "chapter2"],
	"visited_gule_cave": [false, "chapter2"],
	"sat_with_sirin_cave": [false, "chapter2"],
	"gave_tizbi": [false, "chapter2"],
	"daye_in_cave": [false, "chapter2"],
	"gave_kelim": [false, "chapter2"],
	"carried_azad": [false, "chapter2"],
	"pass_stage": [0, "chapter3"],
	"found_red_scarf": [false, "chapter3"],
	"hevi_scarf_answer": ["", "chapter3"],
	"chapter3_completed": [false, "chapter3"],
}

## 1: flags at the top level of the save file. 2: flags under "flags".
const SAVE_VERSION: int = 2

## "kind": "keepsake" for what Avîn brought or keeps for herself (kelîm, photograph, tizbî),
## "carried" for what she carries for others or for the way (wood, water, bread, tea, the çira).
const ITEM_CATALOG: Dictionary = {
	"kelim": {
		"kind": "keepsake",
		"name": "Rolled kelîm",
		"kurdish": "kelîm — woven wool rug",
		"model": "res://assets/models/kelim_rolled.glb",
		"cam_dist": 1.45,
		"description": "Two winters on Dayê's loom. It still smells of the room it lay in.",
		"story_note": "Carried from the doorstep."
	},
	"photograph": {
		"kind": "keepsake",
		"name": "Father's photograph",
		"kurdish": "Wêneyê bavê — a paper photograph",
		"model": "res://assets/models/family_photo.glb",
		"cam_dist": 1.02,
		"description": "Father by the courtyard wall in 1981, squinting into the sun. One corner is already soft from her thumb.",
		"story_note": "Under her êlek, against her chest."
	},
	"tizbi": {
		"kind": "keepsake",
		"name": "Olive-wood tizbî",
		"kurdish": "tizbî — prayer beads",
		"model": "res://assets/models/carved_tizbi.glb",
		"cam_dist": 0.85,
		"description": "Thirty-three olive-wood beads on faded red silk, worn smooth by someone else's fingers.",
		"story_note": "Found in the old shepherds' wall."
	},
	"firewood": {
		"kind": "carried",
		"name": "Dry berû wood",
		"kurdish": "êzing — oak firewood",
		"model": "res://assets/models/firewood_bundle.glb",
		"cam_dist": 1.25,
		"description": "Dead oak branches, dry enough to snap. Enough to wake Xaltîka Şîrîn's embers.",
		"story_note": "From under the oaks on the ridge."
	},
	"cold_water": {
		"kind": "carried",
		"name": "Cold water",
		"kurdish": "ava çiyayê — mountain water",
		"model": "res://assets/models/water_vessel.glb",
		"cam_dist": 0.95,
		"description": "The small copper jug, filled at the stream. The cold makes her fingers ache.",
		"story_note": "For Dayê's throat."
	},
	"nane_tiri": {
		"kind": "carried",
		"name": "Warm nanê tîrî",
		"kurdish": "nanê tîrî — thin flatbread",
		"model": "res://assets/models/nane_tiri.glb",
		"cam_dist": 1.05,
		"description": "Thin bread from the revived embers, folded in a cloth to keep it warm.",
		"story_note": "For Dayê."
	},
	"cehter_thyme": {
		"kind": "carried",
		"name": "Wild cehter",
		"kurdish": "cehter — wild thyme",
		"model": "res://assets/models/cehter_thyme_bundle.glb",
		"cam_dist": 0.95,
		"description": "A handful of wild thyme from the far bank. The smell stays on her hands.",
		"story_note": "For Xaltîka Şîrîn's çaydan."
	},
	"mountain_tea": {
		"kind": "carried",
		"name": "Warm çayê çiyayê",
		"kurdish": "çayê çiyayê — mountain tea",
		"model": "res://assets/models/mountain_tea_cup.glb",
		"cam_dist": 1.1,
		"description": "Black tea with cehter in a small îstîkan glass, too hot to hold for long.",
		"story_note": "For Dayê and Bapîr Hesen."
	},
	"cira_lamp": {
		"kind": "carried",
		"name": "Brass çira",
		"kurdish": "çira — oil lamp",
		"model": "res://assets/models/cira_hand_lantern.glb",
		"cam_dist": 0.85,
		"description": "A dented brass lamp with a glass chimney. When the rotors come, it goes under her shawl.",
		"story_note": "For the trail up to the cave."
	},
	"red_scarf": {
		"kind": "keepsake",
		"name": "Nesrîn's red scarf",
		"kurdish": "şalê sor — wool headscarf",
		"model": "res://assets/models/kelim_rolled.glb",
		"cam_dist": 1.25,
		"description": "Dark red wool, torn along the hem and soaked with cold mountain rain.",
		"story_note": "Found on the thorns below the Derbend saddle."
	},
}

# Narrative flags defined in GEMINI.md. Each one is a plain property, so the chapters read and
# write GameState.<flag> directly; STORY_FLAGS lists them all once with their default and
# the chapter that resets them, and saving, loading and the resets go through that table.
var current_chapter: String = "prologue"
var prologue_choice: String = "" # "kelim", "photograph", or "nothing"
var prologue_completed: bool = false
var prologue_escort: String = "" # Dapîr Gulê and her grandchildren: "", "escorting", or "done"
## Did Avîn cross the pass with Dapîr Gulê and the children (they parted at the crest, or
## were close behind her), or leave them behind on the climb? Chapter I can branch on it
## (her later arrival, quieter lines). True when the Prologue was never played.
var prologue_waited_for_dapir_gule: bool = true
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
var father_answer: String = "" # "hope" or "silence": Avîn's answer when Dayê speaks of Father
var chapter1_completed: bool = false
var helped_daye_trail: bool = false
var found_cairn: bool = false
var cave_fire_lit: bool = false
var chapter2_choice: String = "" # "border_pass" or "wait_neighbors"
var chapter2_completed: bool = false
var visited_gule_cave: bool = false
var sat_with_sirin_cave: bool = false
var gave_tizbi: bool = false # the prayer beads went to Xaltîka Şîrîn in the şikeft
var daye_in_cave: bool = false # Dayê has let go of Avîn's arm and sits on her bedding in the şikeft
var gave_kelim: bool = false # Dayê's kelîm went over the sleeping Azad
var carried_azad: bool = false # empty-handed, Avîn carried Azad to the warm stones
var pass_stage: int = 0 # 0 = start, 1 = shelter 1, 2 = shelter 2, 3 = crest
var found_red_scarf: bool = false
var hevi_scarf_answer: String = "" # "hope" or "truth"
var chapter3_completed: bool = false
var is_holding_cira: bool = false
var is_cira_covered: bool = false

# Keepsakes & Supplies inventory
var inventory: Array[String] = []
# Kurdish glossary keys already explained to the player on first mention
var seen_glossary_terms: Array[String] = []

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
const PIXEL_STYLE_COUNT: int = 8
## The look every session starts in: 2 = Cozy Pixel (360p).
const DEFAULT_PIXEL_STYLE: int = 2
var pixel_style_mode: int = DEFAULT_PIXEL_STYLE # 0..7 (see get_pixel_style_name)
var fullscreen_enabled: bool = true
## Voxel test look for the 3D sets (VoxelWorld): 0 off, 1 fine, 2 coarse. Not saved;
## start Godot with `-- --voxel` or `-- --voxel=coarse` to begin in it.
const VOXEL_WORLD_SIZES: Array[float] = [0.0, 0.1, 0.2]
var voxel_world_mode: int = 0
var _fullscreen_user_set: bool = false
var text_speed_mode: int = 1 # 0 = Gentle, 1 = Normal, 2 = Fast
## World render quality: 0 = Auto (CozyStyleOverlay picks by frame rate), 1 = Sharp
## (2 x 2 samples per art pixel), 2 = Fast (one sample per art pixel).
var render_quality_mode: int = 0
## Furthest chapter reached (0 Prologue, 1 Chapter I, 2 Chapter II): the main menu only
## offers the chapters up to it. Kept in settings.cfg, so it survives a new game.
var unlocked_chapter: int = 0

# Save/Load transfer payload
var _pending_load_data: Dictionary = {}


const CURSOR_DEFAULT_PATH: String = "res://assets/ui/cursor_default.png"
const CURSOR_INTERACT_PATH: String = "res://assets/ui/cursor_interact.png"


var _safe_poll_t: float = 0.0
var _last_safe_raw: String = ""


func _process(delta: float) -> void:
	if not OS.has_feature("web") or not is_mobile():
		set_process(false)
		return
	_safe_poll_t += delta
	if _safe_poll_t < 0.4:
		return
	_safe_poll_t = 0.0
	var raw: String = String(JavaScriptBridge.eval("window.__nftmSafeInsets ? window.__nftmSafeInsets() : ''"))
	if raw != _last_safe_raw:
		_last_safe_raw = raw
		safe_insets_changed.emit()


func _ready() -> void:
	_ensure_input_actions()
	_apply_custom_cursors()
	load_settings()
	for arg in OS.get_cmdline_user_args():
		if arg == "--voxel":
			voxel_world_mode = 1
		elif arg == "--voxel=coarse":
			voxel_world_mode = 2
	# Saves from before chapters were unlocked still count as having got that far.
	match String(get_save_summary().get("chapter", "")):
		"chapter1":
			unlocked_chapter = maxi(unlocked_chapter, 1)
		"chapter2":
			unlocked_chapter = maxi(unlocked_chapter, 2)
		"chapter3":
			unlocked_chapter = maxi(unlocked_chapter, 3)


func _apply_custom_cursors() -> void:
	if is_mobile() or DisplayServer.get_name() == "headless":
		return
	var default_tex: Texture2D = load(CURSOR_DEFAULT_PATH) as Texture2D
	if default_tex != null:
		Input.set_custom_mouse_cursor(default_tex, Input.CURSOR_ARROW, Vector2(2.0, 2.0))
	var interact_tex: Texture2D = load(CURSOR_INTERACT_PATH) as Texture2D
	if interact_tex != null:
		Input.set_custom_mouse_cursor(interact_tex, Input.CURSOR_POINTING_HAND, Vector2(10.0, 2.0))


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
		"toggle_voxel_world": [KEY_V],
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
	var web_build: bool = OS.has_feature("web")
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		fullscreen_enabled = not web_build
		if not web_build:
			_apply_window_mode()
		return
	if cfg.has_section_key("general", "language"):
		Localization.apply_language(String(cfg.get_value("general", "language", "en")))
	master_volume = clampf(float(cfg.get_value("audio", "master", 0.85)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music", 0.80)), 0.0, 1.0)
	ambience_volume = clampf(float(cfg.get_value("audio", "ambience", 0.85)), 0.0, 1.0)
	# Always start in the default visual look (DEFAULT_PIXEL_STYLE); players can still
	# switch styles live during a session with [P] or in Settings.
	pixel_style_mode = DEFAULT_PIXEL_STYLE
	_fullscreen_user_set = bool(cfg.get_value("video", "fullscreen_user_set", false))
	if web_build:
		fullscreen_enabled = false
	else:
		fullscreen_enabled = bool(cfg.get_value("video", "fullscreen", true)) if _fullscreen_user_set else true
	text_speed_mode = clampi(int(cfg.get_value("gameplay", "text_speed_mode", 1)), 0, 2)
	render_quality_mode = clampi(int(cfg.get_value("video", "render_quality", 0)), 0, 2)
	unlocked_chapter = clampi(int(cfg.get_value("progress", "unlocked_chapter", 0)), 0, 3)
	if not web_build:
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
	cfg.set_value("video", "fullscreen_user_set", _fullscreen_user_set)
	cfg.set_value("gameplay", "text_speed_mode", text_speed_mode)
	cfg.set_value("video", "render_quality", render_quality_mode)
	cfg.set_value("general", "language", Localization.current_language)
	cfg.set_value("progress", "unlocked_chapter", unlocked_chapter)
	cfg.save(SETTINGS_PATH)


func set_audio_volumes(master: float, music: float, ambience: float) -> void:
	master_volume = clampf(master, 0.0, 1.0)
	music_volume = clampf(music, 0.0, 1.0)
	ambience_volume = clampf(ambience, 0.0, 1.0)
	audio_settings_changed.emit()
	save_settings()


func set_fullscreen(enabled: bool) -> void:
	fullscreen_enabled = enabled
	_fullscreen_user_set = true
	_apply_window_mode()
	save_settings()


var _cached_mobile: int = -1


func is_mobile() -> bool:
	if _cached_mobile != -1:
		return _cached_mobile == 1
	var mobile: bool = (
		OS.has_feature("mobile")
		or OS.has_feature("ios")
		or OS.has_feature("android")
		or OS.has_feature("web_ios")
		or OS.has_feature("web_android")
	)
	if not mobile and OS.has_feature("web"):
		mobile = bool(JavaScriptBridge.eval("window.__nftmIsMobile ? window.__nftmIsMobile() : false"))
	_cached_mobile = 1 if mobile else 0
	return mobile


## Notch / home-bar insets in viewport units as Vector4(left, top, right, bottom); zero on desktop.
## On the Web, Godot's display safe area mixes screen and window sizes (on iPhones the screen
## stays in portrait even in landscape), which produced negative margins that pushed the HUD
## off-screen. There the shell's CSS env(safe-area-inset-*) values are used instead.
func get_safe_insets(vp_size: Vector2) -> Vector4:
	if not is_mobile() or vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return Vector4.ZERO
	var l: float = 0.0
	var t: float = 0.0
	var r: float = 0.0
	var b: float = 0.0
	if OS.has_feature("web"):
		var raw: Variant = JavaScriptBridge.eval("window.__nftmSafeInsets ? window.__nftmSafeInsets() : ''")
		var parts: PackedStringArray = String(raw).split(",")
		if parts.size() == 6:
			var css_w: float = parts[4].to_float()
			var css_h: float = parts[5].to_float()
			if css_w > 0.0 and css_h > 0.0:
				l = parts[0].to_float() * vp_size.x / css_w
				t = parts[1].to_float() * vp_size.y / css_h
				r = parts[2].to_float() * vp_size.x / css_w
				b = parts[3].to_float() * vp_size.y / css_h
	else:
		var screen_size: Vector2i = DisplayServer.screen_get_size()
		if screen_size.x > 0 and screen_size.y > 0:
			var safe: Rect2i = DisplayServer.get_display_safe_area()
			var sx: float = vp_size.x / float(screen_size.x)
			var sy: float = vp_size.y / float(screen_size.y)
			l = float(safe.position.x) * sx
			t = float(safe.position.y) * sy
			r = float(screen_size.x - safe.end.x) * sx
			b = float(screen_size.y - safe.end.y) * sy
	var max_x: float = vp_size.x * 0.12
	var max_y: float = vp_size.y * 0.12
	return Vector4(
		ceilf(clampf(l, 0.0, max_x)), ceilf(clampf(t, 0.0, max_y)),
		ceilf(clampf(r, 0.0, max_x)), ceilf(clampf(b, 0.0, max_y))
	)


func _apply_window_mode() -> void:
	if is_mobile() or DisplayServer.get_name() == "headless":
		return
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


func cycle_render_quality() -> void:
	render_quality_mode = (render_quality_mode + 1) % 3
	save_settings()


func get_render_quality_name() -> String:
	match render_quality_mode:
		1:
			return "Sharp"
		2:
			return "Fast"
		_:
			return "Auto"


## Samples per art pixel the player fixed in Settings (2 or 1), or 0 for automatic.
func get_fixed_render_scale() -> int:
	return [0, 2, 1][render_quality_mode]


func cycle_pixel_style() -> void:
	pixel_style_mode = (pixel_style_mode + 1) % PIXEL_STYLE_COUNT
	pixel_style_changed.emit(pixel_style_mode)
	save_settings()


func cycle_voxel_world() -> void:
	voxel_world_mode = (voxel_world_mode + 1) % VOXEL_WORLD_SIZES.size()
	voxel_world_changed.emit(voxel_world_mode)


## Edge length of one voxel in metres for the current mode (0 = voxel look off).
func get_voxel_size() -> float:
	return VOXEL_WORLD_SIZES[voxel_world_mode]


func get_voxel_world_name() -> String:
	match voxel_world_mode:
		1:
			return "Voxel (fine)"
		2:
			return "Voxel (coarse)"
		_:
			return "Smooth"


func get_pixel_style_name() -> String:
	match pixel_style_mode:
		0:
			return "PS1 Calm (1988)"
		1:
			return "PS1 / 1988 Dusk"
		2:
			return "Cozy Pixel (360p)"
		3:
			return "Crisp Pixel (480p)"
		4:
			return "Retro Pixel (270p)"
		5:
			return "Ink & Woodcut"
		6:
			return "1988 Archival Film"
		_:
			return "Soft Miniature (HD)"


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
	elif chap == "chapter3":
		label = "Act II · The Derbend Pass"
	return {
		"chapter": chap,
		"label": label,
		"timestamp": String(d.get("timestamp", "")),
	}


func build_save_payload(player_pos: Vector3, player_yaw: float = 0.0) -> Dictionary:
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var stamp: String = "%04d-%02d-%02d %02d:%02d" % [
		int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1)),
		int(dt.get("hour", 0)), int(dt.get("minute", 0))
	]
	var flags: Dictionary = {}
	for flag_name: String in STORY_FLAGS:
		flags[flag_name] = get(flag_name)
	return {
		"version": SAVE_VERSION,
		"chapter": current_chapter,
		"timestamp": stamp,
		"player_pos": [player_pos.x, player_pos.y, player_pos.z],
		"player_yaw": player_yaw,
		"flags": flags,
		"inventory": inventory.duplicate(),
		"seen_glossary_terms": seen_glossary_terms.duplicate(),
		"current_objective": current_objective,
	}


func save_game(player_pos: Vector3, player_yaw: float = 0.0, silent: bool = false) -> bool:
	var payload: Dictionary = build_save_payload(player_pos, player_yaw)
	var stamp: String = String(payload.get("timestamp", ""))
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


func apply_save_payload(d: Dictionary) -> String:
	current_chapter = String(d.get("chapter", "prologue"))
	# Version 1 kept the flags at the top level; version 2 under "flags".
	var saved_flags: Variant = d.get("flags", d) if int(d.get("version", 1)) >= 2 else d
	_reset_flags([])
	if saved_flags is Dictionary:
		for flag_name: String in STORY_FLAGS:
			if (saved_flags as Dictionary).has(flag_name):
				set(flag_name, _flag_value((saved_flags as Dictionary)[flag_name], STORY_FLAGS[flag_name][0]))
	is_cira_covered = false
	current_objective = String(d.get("current_objective", ""))

	inventory.clear()
	var saved_inv: Variant = d.get("inventory", [])
	if saved_inv is Array:
		for item in saved_inv:
			var s_id: String = String(item)
			if ITEM_CATALOG.has(s_id) and not inventory.has(s_id):
				inventory.append(s_id)

	seen_glossary_terms.clear()
	var saved_gloss: Variant = d.get("seen_glossary_terms", [])
	if saved_gloss is Array:
		for term in saved_gloss:
			var tk: String = String(term)
			if tk != "" and not seen_glossary_terms.has(tk):
				seen_glossary_terms.append(tk)

	is_dialogue_active = false
	is_inventory_open = false
	is_pause_open = false
	is_transitioning = false
	if current_chapter == "prologue" and prologue_choice == "kelim":
		player_speed_multiplier = 0.76
	elif current_chapter == "chapter2":
		update_chapter2_movement_weight()
	else:
		player_speed_multiplier = 1.0

	_pending_load_data = d
	inventory_changed.emit(inventory)

	var target_scene: String = "res://scenes/prologue/Prologue.tscn"
	if current_chapter == "chapter1":
		target_scene = "res://scenes/chapter1/Chapter1.tscn"
	elif current_chapter == "chapter2":
		target_scene = "res://scenes/chapter2/Chapter2.tscn"
	elif current_chapter == "chapter3":
		target_scene = "res://scenes/chapter3/Chapter3.tscn"
	return target_scene


func load_saved_game(fade_in: float = 0.45) -> bool:
	if not has_save_game():
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (parsed is Dictionary):
		return false
	var target_scene: String = apply_save_payload(parsed as Dictionary)
	SceneFader.change_scene(target_scene, SceneFader.DEFAULT_COLOR, fade_in)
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
## Sets the story flags of the given chapters (all of them for an empty list) to their defaults.
func _reset_flags(chapters: Array) -> void:
	for flag_name: String in STORY_FLAGS:
		var spec: Array = STORY_FLAGS[flag_name]
		if chapters.is_empty() or chapters.has(spec[1]):
			set(flag_name, spec[0])


## A saved value, converted to the type of the flag's default.
func _flag_value(value: Variant, default: Variant) -> Variant:
	if default is bool:
		return bool(value)
	if default is int:
		return int(value)
	if default is String:
		return String(value) if value != null else ""
	return value


func reset_prologue() -> void:
	current_chapter = "prologue"
	_pending_load_data.clear()
	_reset_flags([])
	is_cira_covered = false
	inventory.clear()
	seen_glossary_terms.clear()
	is_dialogue_active = false
	is_inventory_open = false
	is_pause_open = false
	is_transitioning = false
	player_speed_multiplier = 1.0
	inventory_changed.emit(inventory)
	set_objective("Pause at the family doorstep — or flee uphill.")


## True once the player has reached chapter `n` (1 or 2), or in a test run (--no-save).
func is_chapter_unlocked(n: int) -> bool:
	return saving_disabled or unlocked_chapter >= n


func unlock_chapter(n: int) -> void:
	if n > unlocked_chapter:
		unlocked_chapter = n
		save_settings()


func start_chapter1_state() -> void:
	current_chapter = "chapter1"
	unlock_chapter(1)
	_reset_flags(["chapter1"])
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
	unlock_chapter(2)
	_reset_flags(["chapter2"])
	is_holding_cira = false
	is_cira_covered = false
	is_dialogue_active = false
	is_inventory_open = false
	is_pause_open = false
	is_transitioning = false
	update_chapter2_movement_weight()
	if prologue_choice == "kelim" and not has_item("kelim"):
		add_item("kelim")
	elif prologue_choice == "photograph" and not has_item("photograph"):
		add_item("photograph")
	if not has_item("cira_lamp"):
		add_item("cira_lamp")
	inventory_changed.emit(inventory)
	# Replace Chapter I's objective immediately so it never lingers on the new HUD.
	set_objective("Lead Dayê up the goat trail toward the şikeft. Press F to cover your çira.")


func start_chapter3_state() -> void:
	current_chapter = "chapter3"
	unlock_chapter(3)
	_reset_flags(["chapter3"])
	is_holding_cira = false
	is_cira_covered = false
	is_dialogue_active = false
	is_inventory_open = false
	is_pause_open = false
	is_transitioning = false
	set_movement_weight(0.92)
	if chapter2_choice == "":
		chapter2_choice = "border_pass"
	if prologue_choice == "kelim" and not has_item("kelim") and not gave_kelim:
		add_item("kelim")
	elif prologue_choice == "photograph" and not has_item("photograph"):
		add_item("photograph")
	inventory_changed.emit(inventory)
	set_objective("Scout ahead to the first shelter rock on the Derbend pass.")


func set_holding_cira(holding: bool) -> void:
	if is_holding_cira == holding:
		return
	is_holding_cira = holding
	cira_holding_changed.emit(holding)


func set_cira_covered(covered: bool) -> void:
	if is_cira_covered == covered:
		return
	is_cira_covered = covered
	update_chapter2_movement_weight()
	cira_covered_changed.emit(covered)


## Chapter II pace: slow and steady while supporting Dayê uphill (even slower when covering
## the çira), returning to normal walking speed once Dayê sits down in the şikeft.
func update_chapter2_movement_weight() -> void:
	if current_chapter != "chapter2":
		return
	if daye_in_cave:
		set_movement_weight(0.68 if is_cira_covered else 0.95)
	else:
		set_movement_weight(0.42 if is_cira_covered else 0.52)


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


func mark_glossary_seen(term_key: String) -> bool:
	if seen_glossary_terms.has(term_key):
		return false
	seen_glossary_terms.append(term_key)
	return true


func get_item_info(item_id: String) -> Dictionary:
	return ITEM_CATALOG.get(item_id, {})


func is_keepsake(item_id: String) -> bool:
	return String(ITEM_CATALOG.get(item_id, {}).get("kind", "carried")) == "keepsake"


func set_movement_weight(multiplier: float) -> void:
	player_speed_multiplier = clampf(multiplier, 0.35, 1.2)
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
