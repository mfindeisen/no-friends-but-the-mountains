extends Node

## Automated headless smoke & narrative test suite for "no friends but the mountains".
## Run with:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . res://tools/run_tests.tscn -- --no-save

var _failures: Array[String] = []
var _checks: int = 0


func _ready() -> void:
	if not GameState.saving_disabled:
		push_error("Run automated tests with `-- --no-save` so real player saves are never touched.")
		get_tree().quit(1)
		return
	Engine.time_scale = 16.0
	_run_all.call_deferred()


func _assert(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)
		push_error("FAIL: " + msg)


func _run_all() -> void:
	print("=== Automated Test Suite: no friends but the mountains ===")
	_test_dialogue_integrity()
	_test_localization_and_audio_integrity()
	await _test_prologue_flow()
	await _test_chapter1_flow()
	await _test_chapter2_flow()
	await _test_chapter3_flow()
	await _test_chapter4_flow()
	await _test_pass_in_the_cloud()
	await _test_render_batching()
	await _test_click_pathfinding()
	await _test_save_load_roundtrip()

	Engine.time_scale = 1.0
	if _failures.is_empty():
		print("PASS: All %d assertions passed." % _checks)
		get_tree().quit(0)
	else:
		print("FAIL: %d/%d assertions failed:" % [_failures.size(), _checks])
		for f in _failures:
			print("  - " + f)
		get_tree().quit(1)


func _load_chapter(scene_path: String) -> Node:
	var packed := load(scene_path) as PackedScene
	_assert(packed != null, "Failed to load scene: " + scene_path)
	if packed == null:
		return null
	var inst := packed.instantiate()
	add_child(inst)
	await get_tree().process_frame
	await get_tree().process_frame
	return inst


## Puts Avîn down somewhere else in the chapter.
func avin_to(chapter: ChapterBase, at: Vector3) -> void:
	var y: float = chapter._ground.height(at.x, at.z) if chapter._ground != null and chapter._ground.contains(at.x, at.z) else at.y
	chapter.avin.velocity = Vector3.ZERO
	chapter.avin.global_position = Vector3(at.x, y + 0.12, at.z)


## Dapîr Gulê and the children look the same wherever they are met: the colours that their
## seeds give them, not an undyed copy of Avîn's model.
func _assert_family_look(chapter: Node, where: String) -> void:
	for who: String in ["gule", "hevi", "azad"]:
		var walker := chapter.find_child(who.capitalize(), true, false) as TrailCompanion
		_assert(walker != null, "%s: %s is there" % [where, who])
		if walker == null:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = GuleFamily._seed_of(who)
		var known: Node3D = VillagerLook.build(GuleFamily._kind_of(who), rng)
		known.visible = false
		chapter.add_child(known) # freed with the chapter
		_assert(not _cloth_colours(known).is_empty() and _cloth_colours(walker) == _cloth_colours(known), "%s: %s wears the same clothes as in the Prologue" % [where, who])


## A character's own model needs the cast shader, or it shows up as bare white cloth.
func _wears_cast_material(figure: Node) -> bool:
	var meshes: Array[Node] = figure.find_children("*", "MeshInstance3D", true, false)
	for n in meshes:
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.mesh.surface_get_material(0) == null or mi.mesh.surface_get_material(0).resource_name != "Mat_CastAtlas":
			continue
		var mat := mi.get_surface_override_material(0) as ShaderMaterial
		return mat != null and mat.shader == WorldStyle.CHAR_ATLAS_SHADER
	return false


## The dyed cloth colours of a figure: one row of pixels per character (VillagerLook), or
## nothing at all for an undyed model.
func _cloth_colours(model: Node) -> PackedByteArray:
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_surface_override_material(i) as ShaderMaterial
			if mat == null:
				continue
			var tex := mat.get_shader_parameter("palette_tex") as Texture2D
			if tex != null:
				return tex.get_image().get_data()
	return PackedByteArray()


func _unload_chapter(node: Node) -> void:
	if is_instance_valid(node):
		node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _wait_until(pred: Callable, timeout_real_sec: float = 4.0) -> bool:
	var start_ms: int = Time.get_ticks_msec()
	while not bool(pred.call()):
		if float(Time.get_ticks_msec() - start_ms) / 1000.0 > timeout_real_sec:
			return false
		await get_tree().process_frame
	return true


func _finish_dialogue(dlg: DialogueController, choices: Array[int] = []) -> void:
	var ok := await _wait_until(func() -> bool: return dlg.is_open(), 2.0)
	if not ok:
		return
	var choice_cursor: int = 0
	var guard: int = 0
	while dlg.is_open() and guard < 80:
		guard += 1
		if dlg.is_showing_choices():
			var idx: int = choices[choice_cursor] if choice_cursor < choices.size() else 0
			choice_cursor += 1
			dlg.pick_choice(idx)
		else:
			dlg.advance_line()
		await get_tree().process_frame


# ------------------------------------------------------------------
# 0. Static dialogue ID & condition integrity
# ------------------------------------------------------------------
func _test_dialogue_integrity() -> void:
	print("[0] Checking dialogue JSONs, conditions, and script references...")
	var chapter_pairs: Array[Dictionary] = [
		{"json": "res://dialogue/prologue.json", "script": "res://scripts/prologue/prologue_controller.gd"},
		{"json": "res://dialogue/chapter1.json", "script": "res://scripts/chapter1/chapter1_controller.gd"},
		{"json": "res://dialogue/chapter2.json", "script": "res://scripts/chapter2/chapter2_controller.gd"},
		{"json": "res://dialogue/chapter3.json", "script": "res://scripts/chapter3/chapter3_controller.gd"},
		{"json": "res://dialogue/chapter4.json", "script": "res://scripts/chapter4/chapter4_controller.gd"},
	]
	var re := RegEx.new()
	re.compile("start_dialogue\\(\"([a-zA-Z0-9_]+)\"\\)")

	for pair in chapter_pairs:
		var json_path: String = pair["json"]
		var raw: String = FileAccess.get_file_as_string(json_path)
		var parsed: Variant = JSON.parse_string(raw)
		_assert(parsed is Dictionary, "Valid JSON dictionary: " + json_path)
		if not (parsed is Dictionary):
			continue
		var data: Dictionary = parsed
		for node_id: String in data.keys():
			var entry: Dictionary = data[node_id]
			var follow: String = String(entry.get("next", ""))
			if follow != "":
				_assert(data.has(follow), "%s:%s -> missing 'next' node '%s'" % [json_path, node_id, follow])
			for line in entry.get("lines", []):
				if line is Dictionary:
					_check_condition(String(line.get("if", "")), "%s:%s" % [json_path, node_id])
			for ch in entry.get("choices", []):
				if ch is Dictionary:
					_check_condition(String(ch.get("if", "")), "%s:%s" % [json_path, node_id])
					var ch_next: String = String(ch.get("next", ""))
					if ch_next != "":
						_assert(data.has(ch_next), "%s:%s choice -> missing 'next' node '%s'" % [json_path, node_id, ch_next])

		var src: String = FileAccess.get_file_as_string(pair["script"])
		for m in re.search_all(src):
			var target_id: String = m.get_string(1)
			_assert(data.has(target_id), "%s calls missing dialogue node '%s'" % [pair["script"], target_id])

	var intro_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://dialogue/intro.json"))
	_assert(intro_parsed is Dictionary and (intro_parsed as Dictionary).get("pages", []).size() >= 4, "intro.json has pages")


func _test_localization_and_audio_integrity() -> void:
	print("[0b] Checking localization JSONs and AudioManager buses...")
	var base_keys: Array[String] = []
	for lang in Localization.LANGUAGES:
		var code: String = String(lang["code"])
		if code == "en":
			continue
		var path: String = "res://localization/%s/strings.json" % code
		_assert(FileAccess.file_exists(path), "Localization file exists: " + path)
		if not FileAccess.file_exists(path):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		_assert(parsed is Dictionary, "Valid localization JSON: " + path)
		if not (parsed is Dictionary):
			continue
		var dict: Dictionary = parsed
		_assert(dict.size() > 0, "Non-empty localization dictionary: " + code)
		if base_keys.is_empty():
			for k in dict.keys():
				base_keys.append(String(k))
		else:
			for k in base_keys:
				_assert(dict.has(k), "Localization '%s' missing key: %s" % [code, k])

	_assert(AudioServer.get_bus_index(AudioManager.MUSIC_BUS) != -1, "Audio bus exists: Music")
	_assert(AudioServer.get_bus_index(AudioManager.AMBIENCE_BUS) != -1, "Audio bus exists: Ambience")
	_assert(AudioServer.get_bus_index(AudioManager.SFX_BUS) != -1, "Audio bus exists: SFX")
	_assert(FileAccess.file_exists(AudioManager.UI_CHIME_PATH), "UI chime WAV exists")


func _check_condition(cond: String, where: String) -> void:
	cond = cond.strip_edges()
	if cond == "":
		return
	if cond.contains(" & "):
		for part in cond.split(" & "):
			_check_condition(part, where)
		return
	if cond.begins_with("has:"):
		var item_id: String = cond.substr(4)
		_assert(GameState.ITEM_CATALOG.has(item_id), "%s unknown item in condition '%s'" % [where, cond])
		return
	var flag_name: String = cond
	if flag_name.begins_with("!"):
		flag_name = flag_name.substr(1)
	var neq: int = flag_name.find("!=")
	if neq > 0:
		flag_name = flag_name.substr(0, neq)
	else:
		var eq: int = flag_name.find("=")
		if eq > 0:
			flag_name = flag_name.substr(0, eq)
	_assert(GameState.STORY_FLAGS.has(flag_name), "%s unknown flag in condition '%s'" % [where, cond])


# ------------------------------------------------------------------
# 1. Prologue end-to-end
# ------------------------------------------------------------------
func _test_prologue_flow() -> void:
	print("[1] Running Prologue end-to-end...")
	var p := await _load_chapter("res://scenes/prologue/Prologue.tscn") as PrologueController
	if p == null:
		return

	# Wait for opening card to finish and opening dialogue to appear
	await _wait_until(func() -> bool: return not GameState.is_transitioning, 3.0)
	await _finish_dialogue(p.dialogue_box)
	_assert(not GameState.is_dialogue_active, "Prologue opening dialogue closed")

	# The winding escape route stays walkable between the compounds, orchards and rocks:
	# courtyard -> pass mouth, and with the wide capsule from Dapîr Gulê's wall to the
	# farewell below the crest.
	await _wait_until(func() -> bool: return p.avin.nav_grid != null and p.avin.nav_grid.baked, 8.0)
	var pg: NavGrid = p.avin.nav_grid
	_assert(pg != null and pg.baked, "NavGrid: Prologue grid is baked after load")
	if pg != null and pg.baked:
		var route_pt := func(z: float) -> Vector3:
			return Vector3(PrologueController.path_x(z), PrologueController.slope_y(z) + 0.15, z)
		for leg in [[8.0, -84.0, false], [-16.0, -62.0, true], [-6.0, -36.0, false]]:
			var res: Dictionary = pg.find_path(route_pt.call(leg[0]), route_pt.call(leg[1]), leg[2])
			_assert(not res.is_empty() and bool(res["reached"]), "Prologue route walkable from z %.0f to z %.0f%s" % [leg[0], leg[1], " (wide)" if leg[2] else ""])

	# Doorstep interaction -> pick kelîm (index 0)
	p._doorstep_zone.trigger_interact()
	await _finish_dialogue(p.dialogue_box, [0])
	_assert(GameState.prologue_choice == "kelim", "Prologue choice recorded as kelim")
	_assert(GameState.has_item("kelim"), "Kelîm added to inventory")
	_assert(GameState.seen_glossary_terms.has("daye") and GameState.seen_glossary_terms.has("kelim"), "Prologue first-mention glossary tracked daye and kelim")
	_assert(not p._doorstep_zone.available, "Doorstep zone disabled after taking kelîm")

	# Alley collapse behind Avîn
	p._close_the_way_back(false)
	_assert(p._way_back_closed, "Prologue alley closed behind Avîn")

	# Dapîr Gulê plea & escort
	p._on_grandmother_plea()
	await _finish_dialogue(p.dialogue_box)
	await _wait_until(func() -> bool: return GameState.prologue_escort == "escorting", 2.0)
	_assert(GameState.prologue_escort == "escorting", "Dapîr Gulê escort started")
	# Free movement: no arm-in-arm lock, Avîn may run ahead.
	_assert(not p.avin.is_supporting(), "Escort: Avîn is not tethered to Dapîr Gulê")
	_assert(is_equal_approx(GameState.player_speed_multiplier, 0.76), "Escort: Avîn keeps her own pace (kelîm weight only)")
	_assert(p._escort.route.size() >= 4, "Escort: Dapîr Gulê has her own route up to the pass")
	_assert(p._escort.is_climbing(), "Escort: Dapîr Gulê is climbing on her own")
	# The pass-exit flag: far ahead counts as leaving them behind, close by as waiting.
	var gule_at: Vector3 = p._escort._gran.global_position
	p.avin.global_position = Vector3(PrologueController.path_x(-74.0), PrologueController.slope_y(-74.0) + 0.15, -74.0)
	_assert(not p._crossing_with_gule(), "Exit flag: crossing far ahead of Dapîr Gulê = left behind")
	p.avin.global_position = gule_at + Vector3(0.0, 0.15, -1.5)
	_assert(p._crossing_with_gule(), "Exit flag: crossing with Dapîr Gulê close behind = waited")
	_assert(p._escort.pause_for_breath(), "Escort: Dapîr Gulê stops once to catch her breath")
	_assert(not p._escort.pause_for_breath(), "Escort: the breath pause happens only once")

	# Farewell below the crest
	p._part_from_grandmother()
	await _finish_dialogue(p.dialogue_box)
	_assert(GameState.prologue_escort == "done", "Dapîr Gulê escort completed")
	_assert(p._crossing_with_gule(), "Exit flag: parting below the crest counts as waiting")

	# Mountain pass exit -> end card
	p._begin_cinematic_pass_exit()
	await _finish_dialogue(p.dialogue_box)
	await _wait_until(func() -> bool: return p.chapter_transition.get_end_mode() == "prologue_end", 3.0)
	_assert(GameState.prologue_completed, "Prologue completed flag set")
	_assert(p.chapter_transition.get_end_mode() == "prologue_end", "Prologue end card reached")

	await _unload_chapter(p)


# ------------------------------------------------------------------
# 2. Chapter I end-to-end
# ------------------------------------------------------------------
func _test_chapter1_flow() -> void:
	print("[2] Running Chapter I end-to-end...")
	GameState.prologue_choice = "kelim"
	var c1 := await _load_chapter("res://scenes/chapter1/Chapter1.tscn") as Chapter1Controller
	if c1 == null:
		return

	await _wait_until(func() -> bool: return not GameState.is_transitioning, 3.0)
	await _finish_dialogue(c1.dialogue_box)

	# Dayê first talk
	c1._daye_zone.trigger_interact()
	await _finish_dialogue(c1.dialogue_box)
	_assert(GameState.talked_to_daye, "Chapter I: talked_to_daye set")

	# Dapîr Gulê remembers whether Avîn stayed with them in the burning village.
	var waited: bool = GameState.prologue_waited_for_dapir_gule
	GameState.prologue_waited_for_dapir_gule = true
	_assert(String(c1.dialogue_box.get_first_line("gule_ridge_first").get("text", "")).begins_with("Keça min!"), "Chapter I: Gulê greets the girl who walked with her")
	_assert(c1.dialogue_box.condition_holds("prologue_waited_for_dapir_gule & !talked_to_gule"), "Dialogue: both joined conditions hold")
	GameState.prologue_waited_for_dapir_gule = false
	_assert(String(c1.dialogue_box.get_first_line("gule_ridge_first").get("text", "")).begins_with("You got us on our feet"), "Chapter I: Gulê remembers that Avîn went on")
	_assert(not c1.dialogue_box.condition_holds("prologue_waited_for_dapir_gule & !talked_to_gule"), "Dialogue: one joined condition fails, so all do")
	GameState.prologue_waited_for_dapir_gule = waited

	# (sets Hêvî's promise flag)
	c1._gule_zone.trigger_interact()
	await _finish_dialogue(c1.dialogue_box)
	_assert(GameState.talked_to_gule, "Chapter I: talked_to_gule set")

	# Bapîr Hesen
	c1._hesen_zone.trigger_interact()
	await _finish_dialogue(c1.dialogue_box, [0])
	_assert(GameState.talked_to_hesen, "Chapter I: talked_to_hesen set")

	# Gather firewood, cehter, tizbî, water
	c1._firewood_zone.trigger_interact()
	await _wait_until(func() -> bool: return GameState.has_wood, 2.0)
	await _finish_dialogue(c1.dialogue_box)
	_assert(GameState.has_wood and GameState.has_item("firewood"), "Chapter I: firewood gathered")

	c1._cehter_zone.trigger_interact()
	await _wait_until(func() -> bool: return GameState.has_thyme, 2.0)
	await _finish_dialogue(c1.dialogue_box)
	_assert(GameState.has_thyme and GameState.has_item("cehter_thyme"), "Chapter I: cehter gathered")

	c1._tizbi_zone.trigger_interact()
	await _wait_until(func() -> bool: return GameState.has_tizbi, 2.0)
	await _finish_dialogue(c1.dialogue_box)
	_assert(GameState.has_tizbi and GameState.has_item("tizbi"), "Chapter I: tizbî found")

	c1._stream_zone.trigger_interact()
	await _wait_until(func() -> bool: return GameState.has_water, 2.0)
	await _finish_dialogue(c1.dialogue_box)
	_assert(GameState.has_water and GameState.has_item("cold_water"), "Chapter I: stream water collected")

	# Return to Xaltîka Şîrîn -> fire restored + bread + tea
	c1._sirin_zone.trigger_interact()
	await _wait_until(func() -> bool: return GameState.fire_restored, 2.0)
	await _finish_dialogue(c1.dialogue_box)
	_assert(GameState.fire_restored, "Chapter I: campfire restored")
	_assert(GameState.has_bread and GameState.has_tea, "Chapter I: bread and mountain tea received")

	# Bring bread & tea to Dayê -> chains into daye_father -> pick silence (index 1)
	c1._daye_zone.trigger_interact()
	await _finish_dialogue(c1.dialogue_box, [1])
	_assert(GameState.daye_fed, "Chapter I: daye_fed set")
	_assert(GameState.father_answer == "silence", "Chapter I: father_answer recorded as silence")
	_assert(GameState.ridge_dusk_alert, "Chapter I: dusk alert triggered after father talk")

	# Mam Rostem dusk warning -> end card
	c1._rostem_zone.trigger_interact()
	await _finish_dialogue(c1.dialogue_box, [0])
	await _wait_until(func() -> bool: return c1.chapter_transition.get_end_mode() == "chapter1_end", 3.0)
	_assert(GameState.chapter1_completed, "Chapter I: chapter1_completed flag set")
	_assert(c1.chapter_transition.get_end_mode() == "chapter1_end", "Chapter I: end card reached")

	await _unload_chapter(c1)


# ------------------------------------------------------------------
# 3. Chapter II end-to-end
# ------------------------------------------------------------------
func _test_chapter2_flow() -> void:
	print("[3] Running Chapter II end-to-end...")
	# Carry over kelîm, tizbî, talked_to_gule, father_answer="silence" from Chapter I
	var c2 := await _load_chapter("res://scenes/chapter2/Chapter2.tscn") as Chapter2Controller
	if c2 == null:
		return

	await _wait_until(func() -> bool: return not GameState.is_transitioning, 3.0)
	await _finish_dialogue(c2.dialogue_box)
	_assert(GameState.has_item("cira_lamp"), "Chapter II: cira_lamp in inventory")

	# Rock step with Dayê
	c2._begin_daye_step()
	await _wait_until(func() -> bool: return c2.dialogue_box.is_open(), 2.0)
	await _finish_dialogue(c2.dialogue_box)
	await _wait_until(func() -> bool: return GameState.helped_daye_trail, 2.0)
	_assert(GameState.helped_daye_trail, "Chapter II: helped_daye_trail set")

	# Mam Rostem scout
	c2._rostem_scout_zone.trigger_interact()
	await _finish_dialogue(c2.dialogue_box)

	# Cairn memory
	c2._cairn_zone.trigger_interact()
	await _finish_dialogue(c2.dialogue_box)
	_assert(GameState.found_cairn, "Chapter II: found_cairn set")

	# Seat Dayê in cave & light cave hearth
	c2._seat_daye_in_cave()
	_assert(GameState.daye_in_cave, "Chapter II: daye_in_cave set")
	c2._cave_hearth_zone.trigger_interact()
	await _wait_until(func() -> bool: return GameState.cave_fire_lit, 2.0)
	await _finish_dialogue(c2.dialogue_box)
	_assert(GameState.cave_fire_lit, "Chapter II: cave_fire_lit set")
	_assert(_wears_cast_material(c2._sirin_cave_node) and _wears_cast_material(c2._rostem_cave_node), "Chapter II: the people by the fire wear their own clothes")

	# Sit with Xaltîka Şîrîn (hands over tizbî)
	c2._sirin_cave_zone.trigger_interact()
	await _finish_dialogue(c2.dialogue_box)
	_assert(GameState.sat_with_sirin_cave and GameState.gave_tizbi, "Chapter II: tizbî given to Şîrîn")
	_assert(not GameState.has_item("tizbi"), "Chapter II: tizbî removed from inventory")

	# Sit with Dapîr Gulê
	c2._gule_cave_zone.trigger_interact()
	await _finish_dialogue(c2.dialogue_box)
	_assert(GameState.visited_gule_cave, "Chapter II: visited_gule_cave set")

	# Lay Dayê's kelîm over Azad
	_assert(c2._azad_zone.available, "Chapter II: Azad zone available for kelîm")
	c2._azad_zone.trigger_interact()
	await _wait_until(func() -> bool: return GameState.gave_kelim, 2.0)
	await _finish_dialogue(c2.dialogue_box)
	_assert(GameState.gave_kelim, "Chapter II: gave_kelim set")
	_assert(not GameState.has_item("kelim"), "Chapter II: kelîm removed from inventory")

	# Cave council -> wait_neighbors (index 1) -> the morning of waiting
	c2._rostem_cave_zone.trigger_interact()
	await _finish_dialogue(c2.dialogue_box, [1])
	await _wait_until(func() -> bool: return GameState.cave_morning and not GameState.is_transitioning, 3.0)
	_assert(GameState.chapter2_choice == "wait_neighbors", "Chapter II: council choice recorded")
	_assert(GameState.cave_morning and not GameState.chapter2_completed, "Chapter II: the waiting morning is played, not told")
	_assert(not c2._rostem_cave_zone.available and c2._morning_embers_zone.available and c2._morning_hevi_zone.available, "Chapter II: morning has its own two things to do")

	# Save and load in the middle of the morning
	var morning_payload: Dictionary = JSON.parse_string(JSON.stringify(GameState.build_save_payload(Vector3(0.1, 9.75, -56.3), 0.0)))
	await _unload_chapter(c2)
	c2 = await _load_chapter(GameState.apply_save_payload(morning_payload)) as Chapter2Controller
	if c2 == null:
		return
	_assert(GameState.cave_morning and c2._morning_embers_zone.available and not c2._rostem_cave_zone.available, "Chapter II restore: still the morning of waiting")

	c2._morning_embers_zone.trigger_interact()
	await _wait_until(func() -> bool: return c2.dialogue_box.is_open(), 2.0)
	await _finish_dialogue(c2.dialogue_box)
	_assert(c2._shepherd_boy == null, "Chapter II: nobody comes before Avîn has sat with Hêvî")
	c2._morning_hevi_zone.trigger_interact()
	await _finish_dialogue(c2.dialogue_box)
	await _wait_until(func() -> bool: return c2.dialogue_box.is_open(), 4.0)
	_assert(c2._shepherd_boy != null, "Chapter II: the shepherd's boy comes up out of the fog")
	await _finish_dialogue(c2.dialogue_box)
	await _wait_until(func() -> bool: return c2.chapter_transition.get_end_mode() == "chapter2_end", 3.0)
	_assert(GameState.chapter2_completed, "Chapter II: chapter2_completed set")
	_assert(c2.chapter_transition.get_end_mode() == "chapter2_end", "Chapter II: end card reached")

	await _unload_chapter(c2)


# ------------------------------------------------------------------
# 4. Chapter III end-to-end
# ------------------------------------------------------------------
func _test_chapter3_flow() -> void:
	print("[4] Running Chapter III end-to-end...")
	# Carries over chapter2_choice="wait_neighbors", gave_tizbi, gave_kelim, father_answer="silence"
	var c3 := await _load_chapter("res://scenes/chapter3/Chapter3.tscn") as Chapter3Controller
	if c3 == null:
		return

	await _wait_until(func() -> bool: return not GameState.is_transitioning, 3.0)
	await _finish_dialogue(c3.dialogue_box)
	_assert(not GameState.is_dialogue_active, "Chapter III: opening dialogue closed")
	_assert(c3.env_root.find_child("PassMountainRain", true, false) == null, "Chapter III: no rain under the open sky they waited for")
	_assert(not AudioManager._bed_gains().has("rain"), "Chapter III: no rain sound under the open sky")
	_assert_family_look(c3, "Chapter III")

	# Shelter 1 regroup: Avîn stays free to move while the others walk
	avin_to(c3, Vector3(Chapter3Controller.pass_center_x(-16.0) + 1.0, 0.0, -16.6))
	c3._shelter1_zone.trigger_interact()
	_assert(not GameState.is_transitioning, "Chapter III: Avîn may move while the group crosses")
	await _wait_until(func() -> bool: return c3.dialogue_box.is_open(), 4.0)
	await _finish_dialogue(c3.dialogue_box)
	_assert(GameState.pass_stage == 1, "Chapter III: shelter 1 reached")

	# Rotor flyover (open sky because wait_neighbors): standing in the open, Mam Rostem
	# has to run out and pull her down.
	avin_to(c3, Vector3(Chapter3Controller.pass_center_x(-25.6), 0.0, -25.6))
	_assert(not c3._behind_cover(), "Chapter III: the middle of the path is no cover")
	await _wait_until(func() -> bool: return c3._flyover_done, 2.0)
	_assert(c3._flyover_done and c3._flyover_active, "Chapter III: stepping out onto the open stretch brings the rotors")
	_assert(not c3._shelter2_zone.available, "Chapter III: nobody is waved across under the rotors")
	await _wait_until(func() -> bool: return GameState.is_transitioning, 3.0)
	_assert(c3._rostem.global_position.distance_to(c3.avin.global_position) < 1.6, "Chapter III: Rostem ran out to her")
	await _wait_until(func() -> bool: return not c3._flyover_active, 3.0)
	_assert(not GameState.is_transitioning and c3._shelter2_zone.available, "Chapter III: rotor flyover completed")

	# Once more, this time behind a stone: he stays where he is.
	var stone: Vector3 = Chapter3Controller.COVER_STONES[1]
	await _wait_until(func() -> bool: return c3._rostem.state == TrailCompanion.State.IDLE, 3.0)
	var rostem_at: Vector3 = c3._rostem.global_position
	avin_to(c3, Vector3(Chapter3Controller.pass_center_x(stone.z) + stone.x + 1.6, 0.0, stone.z))
	c3._flyover_done = false
	c3._on_pass_rotor_trigger()
	await _wait_until(func() -> bool: return not c3._flyover_active, 3.0)
	_assert(c3._rostem.global_position.distance_to(rostem_at) < 0.5, "Chapter III: in cover Avîn needs nobody to pull her down")

	# Shelter 2 regroup
	avin_to(c3, Vector3(Chapter3Controller.pass_center_x(-36.0) - 1.0, 0.0, -36.6))
	c3._shelter2_zone.trigger_interact()
	await _wait_until(func() -> bool: return c3.dialogue_box.is_open(), 4.0)
	await _finish_dialogue(c3.dialogue_box)
	_assert(GameState.pass_stage == 2, "Chapter III: shelter 2 reached")
	await _wait_until(func() -> bool: return c3._hesen_praying != null, 3.0)
	_assert(c3._hesen_praying != null and not c3._hesen.visible, "Chapter III: Bapîr Hesen prays while Avîn goes ahead")
	_assert(_wears_cast_material(c3._hesen_praying), "Chapter III: Bapîr Hesen prays in his own clothes")

	# Find Nesrîn's red scarf on the thorn bush
	_assert(c3._scarf_zone.available, "Chapter III: red scarf zone available after shelter 2")
	c3._scarf_zone.trigger_interact()
	await _wait_until(func() -> bool: return GameState.found_red_scarf, 2.0)
	await _finish_dialogue(c3.dialogue_box)
	_assert(GameState.found_red_scarf and GameState.has_item("red_scarf"), "Chapter III: red scarf collected")

	# Hêvî's promise -> pick honest truth (index 1)
	_assert(c3._hevi_zone.available, "Chapter III: Hêvî scarf zone available")
	c3._hevi_zone.trigger_interact()
	await _finish_dialogue(c3.dialogue_box, [1])
	_assert(GameState.hevi_scarf_answer == "truth", "Chapter III: Hêvî answer recorded as truth")
	_assert(not GameState.has_item("red_scarf"), "Chapter III: red scarf handed to Hêvî")
	_assert(c3._azad.find_child("WristWool", true, false) != null, "Chapter III: the wool is round Azad's wrist")
	_assert(c3._hesen_praying == null and c3._hesen.visible, "Chapter III: Bapîr Hesen walks on with the others")

	# Crest farewell -> Chapter III end card (no more waving: they follow on their own)
	_assert(not c3._crest_zone.available, "Chapter III: the look back waits until everyone is up there")
	await _wait_until(func() -> bool: return c3._crest_zone.available, 4.0)
	_assert(c3._crest_zone.available, "Chapter III: crest zone unlocked once the group has followed")
	c3._crest_zone.trigger_interact()
	await _wait_until(func() -> bool: return c3.dialogue_box.is_open(), 3.0)
	await _finish_dialogue(c3.dialogue_box)
	await _wait_until(func() -> bool: return c3.chapter_transition.get_end_mode() == "chapter3_end", 3.0)
	_assert(GameState.chapter3_completed, "Chapter III: chapter3_completed set")
	_assert(c3.chapter_transition.get_end_mode() == "chapter3_end", "Chapter III: end card reached")

	await _unload_chapter(c3)


# ------------------------------------------------------------------
# 4c. Chapter IV end-to-end
# ------------------------------------------------------------------
func _test_chapter4_flow() -> void:
	print("[4c] Running Chapter IV end-to-end...")
	# Carries over chapter2_choice, hevi_scarf_answer="truth", gave_kelim, gave_tizbi, father_answer
	var c4 := await _load_chapter("res://scenes/chapter4/Chapter4.tscn") as Chapter4Controller
	if c4 == null:
		return

	await _wait_until(func() -> bool: return not GameState.is_transitioning, 3.0)
	await _finish_dialogue(c4.dialogue_box)
	_assert(not GameState.is_dialogue_active, "Chapter IV: opening dialogue closed")
	_assert(not GameState.border_cleared, "Chapter IV: starts before checkpoint clearance")
	_assert(not c4._list_zone.available and not c4._amnesty_zone.available, "Chapter IV: yard zones locked until border cleared")

	_assert_family_look(c4, "Chapter IV")

	# Checkpoint barrier -> Avîn says seven, the guard counts eight -> gate opens
	c4._checkpoint_zone.trigger_interact()
	await _finish_dialogue(c4.dialogue_box)
	_assert(GameState.border_cleared, "Chapter IV: border_cleared set")
	_assert(c4._list_zone.available and c4._nazdar_zone.available, "Chapter IV: yard zones unlocked after clearance")
	_assert(not c4._amnesty_zone.available, "Chapter IV: amnesty zone waits for name list check")

	# Pinned name list board -> Hêvî comes over and asks -> evening
	await _wait_until(func() -> bool: return c4._hevi.state == TrailCompanion.State.IDLE, 4.0)
	var day_sun: float = c4.valley_sun.light_energy
	avin_to(c4, Vector3(-6.0, 0.0, -7.4))
	c4._list_zone.trigger_interact()
	await _finish_dialogue(c4.dialogue_box)
	_assert(not GameState.checked_name_list, "Chapter IV: Hêvî's question belongs to the lists")
	await _wait_until(func() -> bool: return c4.dialogue_box.is_open(), 4.0)
	_assert(c4._hevi.global_position.distance_to(c4.avin.global_position) < 1.8, "Chapter IV: Hêvî stands beside Avîn at the board")
	await _finish_dialogue(c4.dialogue_box)
	_assert(GameState.checked_name_list, "Chapter IV: checked_name_list set")
	_assert(not c4._amnesty_zone.available, "Chapter IV: the news waits until Avîn has sat with her people")
	await _wait_until(func() -> bool: return c4.valley_sun.light_energy < day_sun * 0.6, 4.0)
	_assert(c4.valley_sun.light_energy < day_sun * 0.6 and c4._evening_fire.visible, "Chapter IV: evening falls after the lists")

	# Local Kurdish woman Nazdar passes bread under the wire
	c4._nazdar_zone.trigger_interact()
	await _finish_dialogue(c4.dialogue_box)
	_assert(GameState.met_nazdar and GameState.got_border_bread and GameState.has_item("border_bread"), "Chapter IV: Nazdar bread received")
	_assert(not c4._bread_bundle_node.visible, "Chapter IV: bread bundle hidden after pickup")

	# Xaltîka Şîrîn takes the wrapped flatbread
	c4._sirin_zone.trigger_interact()
	await _finish_dialogue(c4.dialogue_box)
	_assert(GameState.talked_sirin_camp and not GameState.has_item("border_bread"), "Chapter IV: Şîrîn shared the flatbread")
	_assert(c4._amnesty_zone.available, "Chapter IV: two talks in the yard bring the news from the radio")
	await _wait_until(func() -> bool: return c4.env_root.find_child("Voice_infant", true, false) != null, 3.0)
	_assert(c4._infant_heard, "Chapter IV: an infant cries between the tents")

	# Dapîr Gulê & Hêvî, Bapîr Hesen
	c4._gule_zone.trigger_interact()
	await _finish_dialogue(c4.dialogue_box)
	_assert(GameState.talked_gule_camp, "Chapter IV: talked_gule_camp set")

	c4._hesen_zone.trigger_interact()
	await _finish_dialogue(c4.dialogue_box)
	_assert(GameState.talked_hesen_camp, "Chapter IV: talked_hesen_camp set")

	# Save/load round-trip inside Chapter IV (verifies open gate + camp state restore)
	var mid_payload: Dictionary = GameState.build_save_payload(Vector3(0.5, 0.15, -18.0), 0.2)
	var mid_parsed: Dictionary = JSON.parse_string(JSON.stringify(mid_payload))
	await _unload_chapter(c4)
	var target: String = GameState.apply_save_payload(mid_parsed)
	_assert(target == "res://scenes/chapter4/Chapter4.tscn", "Chapter IV save targets Chapter4.tscn")
	c4 = await _load_chapter(target) as Chapter4Controller
	if c4 == null:
		return
	_assert(GameState.border_cleared and GameState.checked_name_list, "Chapter IV restore preserved flags")
	_assert(c4._gate_blocker.collision_layer == CollisionLayers.NONE, "Chapter IV restore keeps gate open")
	_assert(c4._amnesty_zone.available, "Chapter IV restore keeps amnesty zone available")
	_assert(c4.valley_sun.light_energy < 0.4 and c4._evening_fire.visible, "Chapter IV restore keeps the evening")
	_assert(c4._infant_heard, "Chapter IV restore: the crying does not start again")
	_assert(c4._sentry.global_position.distance_to(Chapter4Controller.SENTRY_WIRE_POS) < 0.5, "Chapter IV restore: the young sentry stands at the eastern wire")

	# Amnesty dilemma -> follow families back (index 1) -> Chapter IV end card
	c4._amnesty_zone.trigger_interact()
	await _finish_dialogue(c4.dialogue_box, [1])
	await _wait_until(func() -> bool: return c4.chapter_transition.get_end_mode() == "chapter4_end", 4.0)
	_assert(GameState.chapter4_choice == "cross_back", "Chapter IV: amnesty choice recorded as cross_back")
	_assert(GameState.chapter4_completed, "Chapter IV: chapter4_completed set")
	_assert(c4.chapter_transition.get_end_mode() == "chapter4_end", "Chapter IV: end card reached")

	# Historical afterword follows Chapter IV end card
	var spoken: String = TranslationServer.get_locale()
	TranslationServer.set_locale("ckb") # the tallest lines
	c4.chapter_transition._show_act1_afterword()
	await _wait_until(func() -> bool: return c4.chapter_transition.get_end_mode() == "act1_afterword", 4.0)
	var card: Rect2 = (c4.chapter_transition._subtitle.get_parent() as Control).get_global_rect()
	_assert(card.position.y >= 0.0 and card.end.y <= c4.get_viewport().get_visible_rect().size.y, "Chapter IV: the afterword fits the screen in Soranî")
	TranslationServer.set_locale(spoken)
	_assert(c4.chapter_transition.get_end_mode() == "act1_afterword", "Chapter IV: historical afterword follows end card")

	await _unload_chapter(c4)


# ------------------------------------------------------------------
# 4d. Chapter III, the other way: leaving at first light, inside the cloud
# ------------------------------------------------------------------
func _test_pass_in_the_cloud() -> void:
	print("[4d] Running Chapter III inside the cloud...")
	var kept: Dictionary = {}
	for f: String in ["chapter2_choice", "trail_spotted"]:
		kept[f] = GameState.get(f)
	for spotted: bool in [false, true]:
		var how: String = "seen on the trail" if spotted else "not seen"
		GameState.chapter2_choice = "border_pass"
		GameState.trail_spotted = spotted
		GameState.start_chapter3_state()
		var c3 := await _load_chapter("res://scenes/chapter3/Chapter3.tscn") as Chapter3Controller
		if c3 == null:
			return
		await _wait_until(func() -> bool: return not GameState.is_transitioning, 3.0)
		await _finish_dialogue(c3.dialogue_box)
		_assert(c3.env_root.find_child("PassMountainRain", true, false) != null and AudioManager._bed_gains().has("rain"), "Cloud pass: it rains inside the cloud")
		_assert(c3.world_env.environment.fog_density > 0.03, "Cloud pass: the cloud hides the ridge")

		GameState.pass_stage = 1
		c3._place_group_at_stage(1)
		avin_to(c3, Vector3(Chapter3Controller.pass_center_x(-25.6), 0.0, -25.6))
		await _wait_until(func() -> bool: return c3._flyover_done, 2.0)
		_assert(c3._flyover_done and not c3._flyover_active and not GameState.is_transitioning, "Cloud pass: nobody has to run from rotors above the grey (%s)" % how)
		var second := func() -> bool: return c3.hud._whisper_text.text.contains(tr("He's turned round. The same line again, lower. That's for the light they saw."))
		var came_back: bool = await _wait_until(second, 2.5)
		_assert(came_back == spotted, "Cloud pass: the helicopter comes back only for a lamp it has seen (%s)" % how)
		await _unload_chapter(c3)
	for f: String in kept:
		GameState.set(f, kept[f])


# ------------------------------------------------------------------
# 5. Save / Load round-trip (in-memory JSON, never touches user://savegame.json)
# ------------------------------------------------------------------
# ------------------------------------------------------------------
# Click-to-move pathfinding: routes around props, settles beside blocked targets
# ------------------------------------------------------------------
## The load-time draw-call passes (CharacterBatcher, StaticBatcher) build on top of the
## chapter, follow the animation and step back as soon as the game changes a source.
func _test_render_batching() -> void:
	print("[4a] Running render batching checks...")
	GameState.prologue_choice = "kelim"
	var c1 := await _load_chapter("res://scenes/chapter1/Chapter1.tscn") as Chapter1Controller
	if c1 == null:
		return
	await _wait_until(func() -> bool: return not GameState.is_transitioning, 3.0)
	await get_tree().process_frame

	var native_skels: Array = c1.find_children("*", "Skeleton3D", true, false)
	var cb: CharacterBatcher = c1._character_batcher
	if not native_skels.is_empty() and (cb == null or cb.rig_count() == 0):
		var skel := native_skels[0] as Skeleton3D
		var skinned := skel.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return (m as MeshInstance3D).skin != null)
		_assert(not skinned.is_empty() and skel.get_bone_count() >= 15, "Batching: characters natively skinned from GLB (no CharacterBatcher copy needed)")
	else:
		_assert(cb != null and cb.rig_count() > 0, "Batching: characters drawn as skinned meshes")
	if cb != null and cb.rig_count() > 0:
		var rig: Dictionary = cb._rigs.filter(func(r: Dictionary) -> bool: return r.alive)[0]
		var mi: MeshInstance3D = rig.nodes[0]
		_assert(mi.get_node_or_null(mi.skeleton) == rig.skel, "Batching: skinned mesh bound to its skeleton")
		var skel: Skeleton3D = rig.skel
		var follows: bool = true
		for b in skel.get_bone_count():
			if not skel.get_bone_pose(b).is_equal_approx((rig.bones[b] as Node3D).transform):
				follows = false
		_assert(follows, "Batching: bones follow the rig's pivots")
		var lod_mi: MeshInstance3D = rig.nodes.filter(func(m: MeshInstance3D) -> bool: return m.has_meta(&"_lod_meshes"))[0] if rig.nodes.any(func(m: MeshInstance3D) -> bool: return m.has_meta(&"_lod_meshes")) else null
		_assert(lod_mi != null, "Batching: figures keep a base LOD (fewer vertices to skin)")
		if lod_mi != null:
			var pair: Array = lod_mi.get_meta(&"_lod_meshes")
			var counts: Array[int] = [0, 0]
			for k in 2:
				for si in (pair[k] as Mesh).get_surface_count():
					counts[k] += (pair[k] as Mesh).surface_get_array_len(si)
			_assert(counts[0] < counts[1], "Batching: base LOD has fewer vertices than the full detail")
		var cam3: Camera3D = c1.get_viewport().get_camera_3d()
		if cam3 != null:
			var fr: Array[Plane] = cam3.get_frustum()
			var ahead: Vector3 = cam3.global_position - cam3.global_basis.z * 15.0
			_assert(CharacterBatcher._near_view(fr, ahead) and not CharacterBatcher._near_view(fr, cam3.global_position + cam3.global_basis.z * 50.0), "Batching: figures in view keep posing every frame, those behind the camera rest")
		var before: int = cb.rig_count()
		(rig.parts[0] as Node3D).visible = false
		var dropped: bool = await _wait_until(func() -> bool: return cb.rig_count() < before, 3.0)
		_assert(dropped and not rig.alive, "Batching: hiding a part gives the character its parts back")

	# Particle twins (browser build; built by hand here, the tests run on the desktop renderer).
	var gpus: Array = c1.find_children("*", "GPUParticles3D", true, false).filter(func(n: Node) -> bool: return (n as GPUParticles3D).is_visible_in_tree() and not (n as GPUParticles3D).one_shot)
	_assert(not gpus.is_empty(), "Particle twins: chapter has GPU particles")
	if not gpus.is_empty():
		var tw := ParticleTwins.new()
		c1.add_child(tw)
		var gp: GPUParticles3D = gpus[0]
		var was: bool = gp.emitting
		tw.adopt(gp)
		var twin = gp.get_meta(&"_particle_twin") if gp.has_meta(&"_particle_twin") else null
		_assert(twin is CPUParticles3D and tw.count() == 1 and twin.amount == gp.amount, "Particle twins: a GPU system gets a CPU twin")
		if twin is CPUParticles3D:
			gp.emitting = not was
			await get_tree().process_frame
			await get_tree().process_frame
			_assert(twin.emitting == gp.emitting, "Particle twins: twin follows emitting")
			gp.emitting = was
		tw.set_twinned(false)
		tw.queue_free()
		if twin is CPUParticles3D:
			(twin as Node).queue_free()
		gp.remove_meta(&"_particle_twin")

	# Shadow proxies: a static caster's surfaces drawn into the shadow map as one mesh.
	var sp: ShadowProxies = c1._shadow_proxies
	_assert(sp != null and sp.stats().x > 0, "Shadow proxies: static casters get one-draw shadow twins")
	if sp != null and sp.stats().x > 0:
		var cell: Dictionary = sp._cells.filter(func(c: Dictionary) -> bool: return c.alive)[0]
		var proxy: MeshInstance3D = cell.node
		_assert(proxy.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "Shadow proxies: proxy only casts")
		var piece: GeometryInstance3D = cell.pieces[0][0]
		var original: int = cell.pieces[0][2]
		_assert(piece.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Shadow proxies: piece leaves its shadow to the proxy")
		var n_cells: int = sp.stats().x
		var old_pos: Vector3 = piece.global_position
		piece.global_position += Vector3(0.0, 0.5, 0.0)
		var gone: bool = await _wait_until(func() -> bool: return sp.stats().x < n_cells, 3.0)
		_assert(gone and not cell.alive and piece.cast_shadow == original, "Shadow proxies: moving a piece gives it its own shadow back")
		piece.global_position = old_pos

	var sb: StaticBatcher = c1._static_batcher
	_assert(sb != null and sb.stats().x > 0, "Batching: static set batched")
	if sb != null and sb.stats().x > 0:
		var batch: Dictionary = sb._batches.filter(func(b: Dictionary) -> bool: return b.alive)[0]
		var src: MeshInstance3D = batch.sources[0][0]
		var cells: int = sb.stats().x
		src.position += Vector3(0.0, 0.5, 0.0)
		var moved: bool = await _wait_until(func() -> bool: return sb.stats().x < cells, 3.0)
		_assert(moved and not batch.alive, "Batching: moving a source unbatches its cell")
		var cells2: int = sb.stats().x
		if cells2 > 0:
			var batch2: Dictionary = sb._batches.filter(func(b: Dictionary) -> bool: return b.alive)[0]
			(batch2.sources[0][0] as Node3D).visible = false
			_assert(sb.stats().x < cells2 and not batch2.alive, "Batching: hiding a source unbatches its cell at once")

	# The pixel looks shade once per art pixel (art view), scaled up to the window.
	var ov := c1.get_node_or_null("CozyStyleOverlay") as CozyStyleOverlay
	_assert(ov != null, "Art view: chapter has the style overlay")
	if ov != null:
		# Headless windows are tiny (smaller than the grid: no art view), so pretend 720p.
		var old_size: Vector2i = get_tree().root.size
		get_tree().root.size = Vector2i(1280, 720)
		await get_tree().process_frame
		var grid: Vector2i = ov._style_grid()
		var win: Vector2i = get_tree().root.size
		_assert(grid.x > 0 and grid.x <= win.x and grid.y <= win.y, "Art view: default look has an art grid that fits 720p")
		if grid.x > 0 and grid.x <= win.x and grid.y <= win.y:
			_assert(ov._art_view.render_target_update_mode == SubViewport.UPDATE_ALWAYS and ov._art_view.size == grid, "Art view: style shader runs on the art grid")
			_assert(ov._art_rect.material == ov._mat and ov._rect.material != ov._mat, "Art view: window shows the art view")
			_assert(ov._world_view.get_parent() == ov._art_view, "Art view: world view rendered before the art view")
		ov.art_view_enabled = false
		_assert(ov._rect.material == ov._mat and ov._art_view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Art view: off shades every window pixel")
		ov.art_view_enabled = true
		# The Graphics setting fixes the world render scale; Auto leaves it to the overlay.
		var old_quality: int = GameState.render_quality_mode
		GameState.render_quality_mode = 2
		ov._auto_render_scale(0.016)
		_assert(ov.supersample == 1, "Graphics Fast: one sample per art pixel")
		GameState.render_quality_mode = 1
		ov._auto_render_scale(0.016)
		_assert(ov.supersample == 2, "Graphics Sharp: 2 x 2 samples per art pixel")
		GameState.render_quality_mode = old_quality
		get_tree().root.size = old_size
		await get_tree().process_frame
		if old_size.x < grid.x or old_size.y < grid.y:
			_assert(ov._rect.material == ov._mat, "Art view: a window smaller than the grid shades every window pixel")
	await _unload_chapter(c1)


func _test_click_pathfinding() -> void:
	print("[4b] Running click-to-move pathfinding checks...")
	var c1 := await _load_chapter("res://scenes/chapter1/Chapter1.tscn") as Chapter1Controller
	if c1 == null:
		return
	await _wait_until(func() -> bool: return not GameState.is_transitioning, 3.0)
	for i in 4:
		await get_tree().physics_frame
	var space := c1.avin.get_world_3d().direct_space_state
	var ex: Array[RID] = [c1.avin.get_rid()]

	# Straight through the campfire ring: the path must bend around it and still arrive.
	var a := Vector3(-0.5, Chapter1Controller.ridge_y(-0.5, 2.2) + 0.15, 2.2)
	var b := Vector3(4.2, Chapter1Controller.ridge_y(4.2, 2.2), 2.2)
	var pf := ClickPathfinder.new(space, a, b, ex)
	while not pf.step(1000000):
		pass
	_assert(pf.state == ClickPathfinder.State.DONE and pf.reached_goal, "Pathfinding: campfire crossing reaches the far side")
	_assert(pf.path.size() >= 2, "Pathfinding: campfire crossing detours around the fire (got %d legs)" % pf.path.size())

	# Clicking a person (their spot is blocked): ends on an open cell close beside them.
	var daye := Vector3(-5.2, Chapter1Controller.ridge_y(-5.2, 3.6), 3.6)
	var pf2 := ClickPathfinder.new(space, Vector3(-0.6, Chapter1Controller.ridge_y(-0.6, 8.2) + 0.15, 8.2), daye, ex)
	while not pf2.step(1000000):
		pass
	_assert(pf2.state == ClickPathfinder.State.DONE and not pf2.path.is_empty(), "Pathfinding: a path leads to Dayê")
	if not pf2.path.is_empty():
		var end: Vector3 = pf2.path[pf2.path.size() - 1]
		_assert(Vector2(end.x - daye.x, end.z - daye.z).length() < 2.6, "Pathfinding: path ends beside Dayê")

	# Baked nav grid: ready shortly after load, answers every river crossing via the ford.
	await _wait_until(func() -> bool: return c1.avin.nav_grid != null, 6.0)
	var grid: NavGrid = c1.avin.nav_grid
	_assert(grid != null and grid.baked, "NavGrid: Chapter I grid is baked after load")
	if grid != null:
		print("    NavGrid Ch1: %d cells baked in %.1f ms" % [grid.cell_count(), grid.bake_usec / 1000.0])
		var crossings: Array = [
			[Vector2(-3.0, 1.5), Vector2(-20.0, 0.0)],
			[Vector2(-7.5, -6.0), Vector2(-20.5, -7.0)],   # (-18, -6) is inside the river boulder
			[Vector2(-7.5, -12.0), Vector2(-18.0, -8.0)],   # far north: the old local search failed here
			[Vector2(-7.5, -14.0), Vector2(-19.0, -6.0)],
			[Vector2(-19.0, -2.0), Vector2(-7.5, -13.0)],   # and back again
		]
		for pair in crossings:
			var s2: Vector2 = pair[0]
			var g2: Vector2 = pair[1]
			var sa := Vector3(s2.x, Chapter1Controller.ridge_y(s2.x, s2.y) + 0.15, s2.y)
			var ga := Vector3(g2.x, Chapter1Controller.ridge_y(g2.x, g2.y), g2.y)
			var t0 := Time.get_ticks_usec()
			var res: Dictionary = grid.find_path(sa, ga)
			var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
			var ok: bool = not res.is_empty() and bool(res["reached"])
			var via_ford: bool = false
			if ok:
				for wp: Vector3 in res["path"]:
					if wp.x < -9.6 and wp.x > -15.6 and wp.z > 0.3 and wp.z < 2.7:
						via_ford = true
				# A straight leg across the ford counts too: endpoints on both banks of it.
				var prev := sa
				for wp: Vector3 in res["path"]:
					if (prev.x > -9.6) != (wp.x > -9.6) or (prev.x < -15.6) != (wp.x < -15.6):
						var t: float = (-12.6 - prev.x) / (wp.x - prev.x) if absf(wp.x - prev.x) > 0.01 else 0.0
						var zc: float = lerpf(prev.z, wp.z, clampf(t, 0.0, 1.0))
						if zc > 0.3 and zc < 2.7:
							via_ford = true
					prev = wp
			print("    %s -> %s: reached=%s via_ford=%s %.2f ms legs=%d" % [s2, g2, ok, via_ford, ms, (res.get("path", []) as Array).size() if not res.is_empty() else 0])
			_assert(ok and via_ford, "NavGrid: %s -> %s crosses the river by the ford" % [s2, g2])
			_assert(ms < 25.0, "NavGrid: %s -> %s plans quickly (%.2f ms)" % [s2, g2, ms])
		# Arm in arm (wide clearance) still fits through the ford.
		var wide: Dictionary = grid.find_path(Vector3(-5.0, Chapter1Controller.ridge_y(-5.0, 1.5) + 0.15, 1.5), Vector3(-19.0, Chapter1Controller.ridge_y(-19.0, 1.0), 1.0), true)
		_assert(not wide.is_empty() and bool(wide["reached"]), "NavGrid: wide (escort) clearance crosses the ford")
	await _unload_chapter(c1)


func _test_save_load_roundtrip() -> void:
	print("[5] Running Save/Load round-trip (v2 & v1 compatibility)...")

	# Set up mid-Chapter I state and serialize through JSON
	GameState.reset_prologue()
	GameState.prologue_choice = "photograph"
	GameState.start_chapter1_state()
	GameState.talked_to_daye = true
	GameState.has_wood = true
	GameState.fire_restored = true
	GameState.has_tizbi = true
	GameState.add_item("tizbi")
	GameState.add_item("nane_tiri")
	GameState.set_objective("Test round-trip objective")

	var saved_pos := Vector3(-1.0, 0.5, 5.5)
	var payload := GameState.build_save_payload(saved_pos, 1.25)
	var raw_json: String = JSON.stringify(payload)
	var parsed: Dictionary = JSON.parse_string(raw_json)

	# Wipe state completely, then restore via apply_save_payload + reload Chapter1
	GameState.reset_prologue()
	_assert(not GameState.fire_restored and not GameState.has_item("tizbi"), "State wiped before restore")
	var target_scene: String = GameState.apply_save_payload(parsed)
	_assert(target_scene == "res://scenes/chapter1/Chapter1.tscn", "Round-trip targets Chapter1.tscn")

	var c1 := await _load_chapter(target_scene) as Chapter1Controller
	if c1 != null:
		_assert(GameState.prologue_choice == "photograph", "Restore preserved prologue_choice")
		_assert(GameState.fire_restored and GameState.has_tizbi, "Restore preserved Chapter I flags")
		_assert(GameState.has_item("tizbi") and GameState.has_item("photograph"), "Restore preserved inventory")
		_assert(GameState.current_objective == "Test round-trip objective", "Restore preserved objective")
		_assert(not c1._firewood_zone.available and not c1._tizbi_zone.available, "Restore disabled collected zones")
		_assert(absf(c1.avin.global_position.x - saved_pos.x) < 0.05, "Restore preserved player X")
		_assert(absf(c1.avin.global_position.z - saved_pos.z) < 0.05, "Restore preserved player Z")
		await _unload_chapter(c1)

	# Verify Version 1 legacy save compatibility (flags at top level)
	var v1_payload: Dictionary = {
		"version": 1,
		"chapter": "chapter2",
		"player_pos": [0.0, 9.6, -55.0],
		"player_yaw": 0.4,
		"prologue_choice": "nothing",
		"found_cairn": true,
		"inventory": ["cira_lamp"],
		"current_objective": "Legacy v1 objective",
	}
	var v1_scene: String = GameState.apply_save_payload(v1_payload)
	_assert(v1_scene == "res://scenes/chapter2/Chapter2.tscn", "v1 save targets Chapter2.tscn")
	var c2 := await _load_chapter(v1_scene) as Chapter2Controller
	if c2 != null:
		_assert(GameState.found_cairn, "v1 save restored found_cairn")
		_assert(GameState.helped_daye_trail and GameState.daye_in_cave, "v1 save inferred trail & cave state from z")
		_assert(not c2._cairn_zone.available, "v1 save disabled cairn zone")
		await _unload_chapter(c2)
