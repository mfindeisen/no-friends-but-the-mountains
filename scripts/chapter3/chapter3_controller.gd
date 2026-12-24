extends ChapterBase
class_name Chapter3Controller

## Act II — Chapter I: The Derbend Pass (1988)
## Exposed high-altitude limestone saddle crossing. The council decision from Chapter II
## sets the sky and risk (protective first-light cloud vs. open lifted sky with helicopter
## flyover). Avîn scouts ahead from rock shelter to rock shelter, finds Nesrîn's red scarf
## on a thorn bush, answers Hêvî's promise, and looks back once with Dayê at the crest.

const SHELTER1_Z: float = -16.0
const SHELTER2_Z: float = -36.0
const SCARF_Z: float = -43.5
const CREST_Z: float = -56.0

const DAYE_SCENE: PackedScene = preload("res://assets/models/daye.glb")
const SIRIN_SCENE: PackedScene = preload("res://assets/models/xaltika_sirin.glb")
const ROSTEM_SCENE: PackedScene = preload("res://assets/models/mam_rostem.glb")
const HESEN_SCENE: PackedScene = preload("res://assets/models/bapir_hesen.glb")

@onready var pass_sun: DirectionalLight3D = $PassSun
@onready var npcs_root: Node3D = $NPCsRoot
@onready var interactables_root: Node3D = $InteractablesRoot

var _scarf_node: Node3D = null
var _shelter1_zone: InteractableZone = null
var _shelter2_zone: InteractableZone = null
var _scarf_zone: InteractableZone = null
var _hevi_zone: InteractableZone = null
var _crest_zone: InteractableZone = null

var _group: Array[TrailCompanion] = []
var _daye: TrailCompanion = null
var _hevi: TrailCompanion = null
var _flyover_done: bool = false
var _village_fire_lights: Array[OmniLight3D] = []


func _ready() -> void:
	var is_loading: bool = GameState.has_pending_load()
	if not is_loading:
		GameState.start_chapter3_state()

	_apply_pass_weather()
	var steps: Array[Callable] = Chapter3SetBuilder.build_steps(self)
	steps.append(func() -> void:
		_build_group_and_interactables()
		_build_pass_triggers())
	steps.append(func() -> void: WorldStyle.stylize(self))
	_run_chapter_setup(steps, _finalize_ready.bind(is_loading))


func _finalize_ready(managed_by_fader: bool, is_loading: bool) -> void:
	avin.set_carrying_kelim(false)
	avin.set_holding_cira(false)
	avin.set_crouched(true, true)
	avin.set_cold_breath(true)
	_connect_common_signals()
	dialogue_box.choice_selected.connect(_on_dialogue_choice_selected)
	dialogue_box.dialogue_finished.connect(_on_dialogue_finished)
	chapter_transition.opening_card_finished.connect(_on_opening_card_finished)
	chapter_transition.continue_requested.connect(_on_continue_to_chapter4)
	chapter_transition.resume_explore_requested.connect(_on_resume_explore)

	AudioManager.start_chapter3_ambience()

	if is_loading:
		var saved: Dictionary = GameState.consume_pending_load()
		_restore_loaded_state(saved)
	else:
		avin.global_position = Vector3(pass_center_x(6.0), pass_y(6.0) + 0.15, 6.0)
		avin.visual_root.rotation.y = 0.0
		if not managed_by_fader:
			var sub: String = "The high pass, under lifted cloud" if GameState.chapter2_choice == "wait_neighbors" else "The high pass, at first light"
			chapter_transition.play_opening_card("Chapter III", "The Derbend Pass", sub)
	camera_rig.set_target(avin)


func _apply_pass_weather() -> void:
	if world_env == null or world_env.environment == null:
		return
	var env: Environment = world_env.environment
	var in_cloud: bool = GameState.chapter2_choice != "wait_neighbors"
	if in_cloud:
		env.fog_density = 0.026
		env.volumetric_fog_density = 0.028
		env.ambient_light_energy = 0.62
		if pass_sun != null:
			pass_sun.light_energy = 0.55
	else:
		env.fog_density = 0.008
		env.volumetric_fog_density = 0.009
		env.ambient_light_energy = 0.78
		if pass_sun != null:
			pass_sun.light_energy = 0.92


func _restore_loaded_state(saved: Dictionary) -> void:
	_restore_player_transform(
		saved,
		Vector3(pass_center_x(6.0), pass_y(6.0) + 0.15, 6.0),
		func(_x: float, z: float) -> float: return pass_y(z)
	)
	if GameState.pass_stage >= 1:
		_place_group_at_stage(GameState.pass_stage)
	_refresh_zone_availability()
	if GameState.found_red_scarf and _scarf_node != null:
		_scarf_node.visible = false
	_restore_objective("Scout ahead to the first shelter rock on the Derbend pass.")


static func pass_center_x(z: float) -> float:
	if z >= 5.0:
		return 0.0
	if z <= -54.0:
		return lerpf(sin(-54.0 * 0.095) * 2.6, 0.0, clampf((-54.0 - z) / 5.0, 0.0, 1.0))
	return sin(z * 0.095) * 2.6


static func pass_y(z: float) -> float:
	if z >= 6.0:
		return 0.0
	if z <= -56.0:
		# Gentle dip beyond the crest toward the border valley
		var crest_h: float = (6.0 - (-56.0)) * 0.135
		return crest_h - (-56.0 - z) * 0.08
	return (6.0 - z) * 0.135


static func scarf_world_pos() -> Vector3:
	return Vector3(pass_center_x(SCARF_Z) - 2.6, pass_y(SCARF_Z), SCARF_Z)


func _pass_point(x: float, z: float) -> Vector3:
	if _ground != null and _ground.contains(x, z):
		return Vector3(x, _ground.height(x, z), z)
	return Vector3(x, pass_y(z), z)


func _spawn_member(
	mname: String,
	kind: VillagerLook.Kind,
	colors: Dictionary,
	body_scale: float,
	stoop_deg: float,
	breath_y: float
) -> TrailCompanion:
	var c := TrailCompanion.new()
	c.name = mname
	c.avin = avin
	c.ground_at = _pass_point
	npcs_root.add_child(c)
	c.setup(kind, colors, body_scale, stoop_deg, false)
	c.set_crouched(true, true)
	var vis: Node3D = c.get_node_or_null("Visual") as Node3D
	if vis != null:
		vis.add_child(OrganicFX.make_cold_breath(Vector3(0.0, breath_y * 0.65, -0.18)))
	_group.append(c)
	return c


func _stage_slots(stage: int) -> Array[Vector3]:
	var z: float = 7.4
	var cx: float = 0.0
	var offsets: Array[Vector2] = []
	match stage:
		1:
			# Tucked tightly behind the Shelter 1 cover stones (x <= s1_cx + 2.0, z >= s1_z - 0.55)
			z = SHELTER1_Z
			cx = pass_center_x(z)
			offsets = [
				Vector2(1.45, -0.50),  # Dayê — pressed low against the inner boulder
				Vector2(0.80, -0.45),  # Xaltîka Şîrîn
				Vector2(1.90, 0.05),   # Mam Rostem — watching the ridge edge
				Vector2(1.15, 0.25),   # Bapîr Hesen
				Vector2(1.75, 0.65),   # Dapîr Gulê
				Vector2(0.45, 0.35),   # Hêvî
				Vector2(0.95, 0.85),   # Azad
			]
		2:
			# Tucked tightly behind the Shelter 2 cover stones (x >= s2_cx - 2.0, z >= s2_z - 0.55)
			z = SHELTER2_Z
			cx = pass_center_x(z)
			offsets = [
				Vector2(-1.45, -0.50), # Dayê
				Vector2(-0.80, -0.45), # Xaltîka Şîrîn
				Vector2(-1.90, 0.05),  # Mam Rostem
				Vector2(-1.15, 0.25),  # Bapîr Hesen
				Vector2(-1.75, 0.65),  # Dapîr Gulê
				Vector2(-0.45, 0.35),  # Hêvî
				Vector2(-0.95, 0.85),  # Azad
			]
		3:
			z = CREST_Z + 1.2
			cx = pass_center_x(z)
			offsets = [
				Vector2(-0.85, 0.0),   # Dayê
				Vector2(-0.15, 0.35),  # Xaltîka Şîrîn
				Vector2(0.85, -0.25),  # Mam Rostem
				Vector2(1.45, 0.45),   # Bapîr Hesen
				Vector2(0.25, 0.95),   # Dapîr Gulê
				Vector2(-0.65, 0.95),  # Hêvî
				Vector2(-1.25, 0.75),  # Azad
			]
		_:
			z = 7.4
			cx = pass_center_x(z)
			offsets = [
				Vector2(-0.85, 0.0),   # Dayê
				Vector2(-0.15, 0.35),  # Xaltîka Şîrîn
				Vector2(0.85, -0.25),  # Mam Rostem
				Vector2(1.45, 0.45),   # Bapîr Hesen
				Vector2(0.25, 1.05),   # Dapîr Gulê
				Vector2(-0.65, 1.05),  # Hêvî
				Vector2(-1.25, 0.85),  # Azad
			]
	var out: Array[Vector3] = []
	for off in offsets:
		out.append(_pass_point(cx + off.x, z + off.y))
	return out


func _place_group_at_stage(stage: int) -> void:
	var slots: Array[Vector3] = _stage_slots(stage)
	var yaw: float = 0.0
	if stage == 1:
		yaw = -0.35
	elif stage == 2:
		yaw = 0.35
	for i in range(mini(_group.size(), slots.size())):
		_group[i].stand_at(slots[i], yaw)


func _march_group_to_stage(stage: int, on_all_arrived: Callable) -> void:
	var slots: Array[Vector3] = _stage_slots(stage)
	var remaining: Array[int] = [mini(_group.size(), slots.size())]
	var rock_look: Vector3 = Vector3.ZERO
	if stage == 1:
		rock_look = Vector3(pass_center_x(SHELTER1_Z) + 2.4, pass_y(SHELTER1_Z), SHELTER1_Z - 1.8)
	elif stage == 2:
		rock_look = Vector3(pass_center_x(SHELTER2_Z) - 2.4, pass_y(SHELTER2_Z), SHELTER2_Z - 1.8)
	for i in range(remaining[0]):
		var member: TrailCompanion = _group[i]
		var target: Vector3 = slots[i]
		var mid_z: float = (member.global_position.z + target.z) * 0.5
		var mid := _pass_point(pass_center_x(mid_z) + (float(i % 3) - 1.0) * 0.48, mid_z)
		var spd: float = 1.55 + float(i % 3) * 0.09
		member.walk_path(PackedVector3Array([mid, target]), spd, func() -> void:
			if stage == 1 or stage == 2:
				member.face_toward(rock_look)
			remaining[0] -= 1
			if remaining[0] <= 0 and on_all_arrived.is_valid():
				on_all_arrived.call()
		)


func _spawn_member_scene(
	mname: String,
	packed: PackedScene,
	body_scale: float,
	stoop_deg: float,
	breath_y: float
) -> TrailCompanion:
	var c := TrailCompanion.new()
	c.name = mname
	c.avin = avin
	c.ground_at = _pass_point
	npcs_root.add_child(c)
	c.setup_scene(packed, body_scale, stoop_deg, false)
	c.set_crouched(true, true)
	var vis: Node3D = c.get_node_or_null("Visual") as Node3D
	if vis != null:
		vis.add_child(OrganicFX.make_cold_breath(Vector3(0.0, breath_y * 0.65, -0.18)))
	_group.append(c)
	return c


func _build_group_and_interactables() -> void:
	_daye = _spawn_member_scene("Daye", DAYE_SCENE, 1.0, 6.0, 1.32)
	_spawn_member_scene("Sirin", SIRIN_SCENE, 1.0, 2.0, 1.36)
	_spawn_member_scene("Rostem", ROSTEM_SCENE, 1.0, 4.0, 1.44)
	_spawn_member_scene("Hesen", HESEN_SCENE, 1.0, 7.0, 1.38)
	_spawn_member("Gule", VillagerLook.Kind.OLD_WOMAN, {}, 0.92, 11.0, 1.24)
	_hevi = _spawn_member("Hevi", VillagerLook.Kind.GIRL, {}, 0.72, 0.0, 0.96)
	_spawn_member("Azad", VillagerLook.Kind.BOY, {}, 0.66, 0.0, 0.88)
	_place_group_at_stage(0)

	var s1_pos := Vector3(pass_center_x(SHELTER1_Z) + 1.45, pass_y(SHELTER1_Z) + 0.8, SHELTER1_Z - 1.15)
	_shelter1_zone = _add_interact_zone("Shelter1Zone", s1_pos, 1.05, "Wave the group across to the first shelter", true, _on_reach_shelter1, interactables_root)

	var s2_pos := Vector3(pass_center_x(SHELTER2_Z) - 1.45, pass_y(SHELTER2_Z) + 0.8, SHELTER2_Z - 1.15)
	_shelter2_zone = _add_interact_zone("Shelter2Zone", s2_pos, 1.05, "Wave the group across to the upper cover rocks", true, _on_reach_shelter2, interactables_root)

	var sc_pos: Vector3 = scarf_world_pos()
	_scarf_zone = _add_interact_zone("RedScarfZone", sc_pos + Vector3(0.35, 0.7, 0.15), 0.95, "Examine the red cloth on the thorns", true, _on_find_red_scarf, interactables_root)

	var hevi_at: Vector3 = _stage_slots(2)[5]
	_hevi_zone = _add_interact_zone("HeviScarfZone", hevi_at + Vector3(0.25, 0.8, 0.0), 0.95, "Return to Hêvî with the red scarf", true, _on_talk_hevi_scarf, interactables_root)

	var crest_pos := Vector3(pass_center_x(CREST_Z), pass_y(CREST_Z) + 0.8, CREST_Z)
	_crest_zone = _add_interact_zone("CrestZone", crest_pos, 1.05, "Look back from the Derbend crest", true, _on_reach_crest, interactables_root)

	_refresh_zone_availability()


func _refresh_zone_availability() -> void:
	if _shelter1_zone != null:
		_shelter1_zone.available = GameState.pass_stage == 0
	if _shelter2_zone != null:
		_shelter2_zone.available = GameState.pass_stage == 1
	if _scarf_zone != null:
		_scarf_zone.available = GameState.pass_stage >= 2 and not GameState.found_red_scarf
	if _hevi_zone != null:
		_hevi_zone.available = GameState.found_red_scarf and GameState.hevi_scarf_answer == ""
	if _crest_zone != null:
		_crest_zone.available = GameState.hevi_scarf_answer != "" and not GameState.chapter3_completed


func _build_pass_triggers() -> void:
	# Mid-pass helicopter sound / open-sky flyover between Shelter 1 and Shelter 2.
	_add_player_trigger(
		"PassRotorTrigger",
		Vector3(pass_center_x(-26.0), pass_y(-26.0) + 1.5, -26.0),
		Vector3(10.0, 4.0, 2.2),
		_on_pass_rotor_trigger,
		interactables_root
	)


func _process(delta: float) -> void:
	_env_time += delta
	_update_foliage_sway(_env_time, 1.9, 0.75, 0.036)
	if _scarf_node != null and _scarf_node.visible:
		var t1: Node3D = _scarf_node.get_node_or_null("Tail1") as Node3D
		var t2: Node3D = _scarf_node.get_node_or_null("Tail2") as Node3D
		if t1 != null:
			t1.rotation_degrees.y = -14.0 + sin(_env_time * 5.2) * 14.0
			t1.rotation_degrees.z = -16.0 + cos(_env_time * 3.8) * 7.0
		if t2 != null:
			t2.rotation_degrees.y = 18.0 + sin(_env_time * 6.1 + 1.1) * 16.0
	for i in range(_village_fire_lights.size()):
		var fl: OmniLight3D = _village_fire_lights[i]
		if is_instance_valid(fl):
			fl.light_energy = 1.15 + sin(_env_time * 3.1 + float(i) * 1.9) * 0.25 + cos(_env_time * 5.7 + float(i)) * 0.12


func _on_opening_card_finished() -> void:
	if GameState.chapter2_choice == "wait_neighbors":
		dialogue_box.start_dialogue("pass_opening_clear")
	else:
		dialogue_box.start_dialogue("pass_opening_cloud")


func _on_reach_shelter1() -> void:
	GameState.is_transitioning = true
	hud.hide_interact_prompt()
	avin.face_point(_daye.global_position)
	_march_group_to_stage(1, func() -> void:
		if not is_inside_tree():
			return
		GameState.pass_stage = 1
		_refresh_zone_availability()
		GameState.is_transitioning = false
		GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		dialogue_box.start_dialogue("shelter1_regroup")
	)


func _on_pass_rotor_trigger() -> void:
	if _flyover_done:
		return
	_flyover_done = true
	if GameState.chapter2_choice == "wait_neighbors":
		# Open sky: rotors sweep close overhead — Avîn drops low against the rock until it passes.
		GameState.is_transitioning = true
		hud.hide_interact_prompt()
		AudioManager.set_chapter3_mix(0.95)
		hud.show_whisper("Mam Rostem", "#8E9683", "Rotors on the ridge! Down against the stones, Avîn!", 4.5)
		avin.play_interaction("duck_low", avin.global_position + Vector3(0.0, 0.0, -2.0), true, true)
		if not await _wait_sec(3.0):
			return
		AudioManager.set_chapter3_mix(0.25)
		if not await _wait_sec(1.4):
			return
		AudioManager.set_chapter3_mix(0.0)
		avin.release_interaction_hold()
		GameState.is_transitioning = false
		hud.show_whisper("Mam Rostem", "#8E9683", "Passed to the east. Move to the upper rocks!", 4.0)
	else:
		# Protected by first-light cloud: muffled distant rotor passes above the fog.
		AudioManager.set_chapter3_mix(0.45)
		hud.show_whisper("Avîn", "#2E7485", "Rotors above the cloud... they can't see us in this grey.", 4.5)
		if not await _wait_sec(3.5):
			return
		AudioManager.set_chapter3_mix(0.0)


func _on_reach_shelter2() -> void:
	GameState.is_transitioning = true
	hud.hide_interact_prompt()
	avin.face_point(_daye.global_position)
	_march_group_to_stage(2, func() -> void:
		if not is_inside_tree():
			return
		GameState.pass_stage = 2
		_refresh_zone_availability()
		GameState.is_transitioning = false
		GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		dialogue_box.start_dialogue("shelter2_regroup")
	)


func _on_find_red_scarf() -> void:
	hud.hide_interact_prompt()
	var sc_pos: Vector3 = scarf_world_pos()
	avin.play_interaction("pickup_gentle", sc_pos, false, true, func() -> void:
		GameState.found_red_scarf = true
		GameState.add_item("red_scarf")
		AudioManager.play_foley("cloth")
		if _scarf_node != null:
			_scarf_node.visible = false
		_refresh_zone_availability()
		GameState.set_objective("Bring Nesrîn's red scarf back to Hêvî behind the rocks.")
		GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		dialogue_box.start_dialogue("find_red_scarf")
	)


func _on_talk_hevi_scarf() -> void:
	hud.hide_interact_prompt()
	avin.play_interaction("kneel_listen", _hevi.global_position, true, false)
	dialogue_box.start_dialogue("hevi_scarf_moment")


func _on_reach_crest() -> void:
	GameState.is_transitioning = true
	hud.hide_interact_prompt()
	_march_group_to_stage(3, func() -> void:
		if not is_inside_tree():
			return
		GameState.pass_stage = 3
		GameState.is_transitioning = false
		_begin_look_back_at_village()
		GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		dialogue_box.start_dialogue("pass_crest_farewell")
	)


func _begin_look_back_at_village() -> void:
	var village_center := Vector3(2.0, -13.5, 47.0)
	avin.face_point(village_center)
	if _daye != null:
		_daye.face_toward(village_center)
	for m in _group:
		m.face_toward(village_center)

	# Glide the camera behind Avîn and Dayê on the crest, looking south down across the pass
	# to the distant burning village in the valley below.
	var crest_cx: float = pass_center_x(CREST_Z)
	var crest_y: float = pass_y(CREST_Z)
	var cam_pos := Vector3(crest_cx - 3.4, crest_y + 3.4, CREST_Z - 5.2)
	var cam_look := Vector3(2.0, -11.5, 46.0)
	if camera_rig != null:
		camera_rig.begin_custom_cinematic_pan(cam_pos, cam_look, 0.95)

	# Part the high-pass mist gently so the burning village below emerges through the haze,
	# but only under the open sky they waited for: the cloud that hid them on the pass
	# also hides the valley, and Dayê sees nothing but grey.
	if GameState.chapter2_choice == "wait_neighbors" and world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		var tw := create_tween().set_parallel(true)
		tw.tween_property(env, "fog_density", 0.0048, 2.2)
		tw.tween_property(env, "volumetric_fog_density", 0.0055, 2.2)


func _on_dialogue_choice_selected(choice_id: String) -> void:
	if choice_id == "scarf_hope":
		GameState.hevi_scarf_answer = "hope"
		GameState.remove_item("red_scarf")
		AudioManager.play_foley("cloth")
	elif choice_id == "scarf_truth":
		GameState.hevi_scarf_answer = "truth"
		GameState.remove_item("red_scarf")
		AudioManager.play_foley("cloth")


func _on_dialogue_finished(node_id: String) -> void:
	avin.release_interaction_hold()
	match node_id:
		"pass_opening_cloud", "pass_opening_clear":
			GameState.set_objective("Scout ahead to the first shelter rock on the Derbend pass.")
		"shelter1_regroup":
			GameState.set_objective("Cross the open saddle to the upper cover rocks.")
		"shelter2_regroup":
			GameState.set_objective("Check the red cloth caught on the thorns ahead.")
		"hevi_scarf_hope", "hevi_scarf_truth":
			_refresh_zone_availability()
			GameState.set_objective("Climb to the crest of the Derbend pass.")
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		"pass_crest_farewell":
			_begin_crest_crossing_ending()


func _begin_crest_crossing_ending() -> void:
	GameState.is_transitioning = true
	hud.hide_interact_prompt()
	avin.start_cinematic_walk(Vector3(pass_center_x(-61.0), pass_y(-61.0), -61.0), 1.35)
	camera_rig.begin_pass_cinematic_pan()
	if not await _wait_sec(2.0):
		return
	chapter_transition.play_chapter3_ending(GameState.hevi_scarf_answer)


func _on_continue_to_chapter4() -> void:
	SceneFader.change_scene("res://scenes/chapter4/Chapter4.tscn")


func _on_resume_explore() -> void:
	SceneFader.change_scene("res://scenes/ui/MainMenu.tscn")
