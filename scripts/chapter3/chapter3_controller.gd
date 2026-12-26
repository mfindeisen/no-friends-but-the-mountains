extends ChapterBase
class_name Chapter3Controller

## Act II — Chapter I: The Derbend Pass (1988)
## Exposed high-altitude limestone saddle crossing. The council decision from Chapter II
## sets the sky and risk (protective first-light cloud and rain vs. open lifted sky with a
## helicopter flyover). Avîn scouts ahead from rock shelter to rock shelter and waves the
## others across, finds Nesrîn's red scarf on a thorn bush, answers Hêvî's promise, and
## looks back once with Dayê at the crest. She keeps walking while the others walk.

const SHELTER1_Z: float = -16.0
const SHELTER2_Z: float = -36.0
const SCARF_Z: float = -43.5
const CREST_Z: float = -56.0
## Low stones on the open stretch: (offset from the path's middle, yaw in degrees, z).
const COVER_STONES: Array[Vector3] = [Vector3(2.5, 20.0, -24.2), Vector3(-2.4, -35.0, -27.8), Vector3(2.4, 64.0, -31.2)]
const COVER_REACH: float = 1.95
## Where she steps out onto the open stretch, and how long the rotors take to come over.
const ROTOR_Z: float = -25.0
const ROTOR_WARNING_SEC: float = 5.0
const ROSTEM_SPRINT: float = 5.4
## How near Avîn has to be for a talk to start once the others have caught up.
const TOGETHER_DIST: float = 6.5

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
var _rostem: TrailCompanion = null
var _hesen: TrailCompanion = null
var _hevi: TrailCompanion = null
var _azad: TrailCompanion = null
var _hesen_praying: StrandedVillager = null
var _prayer_cloth: MeshInstance3D = null
var _flyover_done: bool = false
var _flyover_active: bool = false
var _group_at_crest: bool = false
var _village_fire_lights: Array[OmniLight3D] = []


func _ready() -> void:
	var is_loading: bool = GameState.has_pending_load()
	if not is_loading:
		GameState.start_chapter3_state()

	_apply_pass_weather()
	var steps: Array[Callable] = Chapter3SetBuilder.build_steps(self)
	steps.append(func() -> void:
		_build_group_and_interactables())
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
		# Inside the cloud: the next cover stones are a shape, the ridge is gone.
		# Depth fog does the work: it takes on the grey of the day, while dense volumetric
		# fog this far from any light only turns the void beside the ridge dark.
		env.fog_density = 0.052
		env.fog_light_energy = 0.62
		env.volumetric_fog_density = 0.006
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
	_group_at_crest = GameState.pass_stage >= 3
	_hand_over_scarf()
	if GameState.pass_stage == 2 and GameState.hevi_scarf_answer != "":
		_group_follows_to_crest()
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


func _spawn_walker(mname: String, breath_y: float, build: Callable) -> TrailCompanion:
	var c := TrailCompanion.new()
	c.name = mname
	c.avin = avin
	c.ground_at = _pass_point
	npcs_root.add_child(c)
	build.call(c)
	c.set_crouched(true, true)
	var vis: Node3D = c.get_node_or_null("Visual") as Node3D
	if vis != null:
		vis.add_child(OrganicFX.make_cold_breath(Vector3(0.0, breath_y * 0.65, -0.18)))
	_group.append(c)
	return c


## Stoop: negative leans forward (the models face -Z).
func _spawn_member_scene(mname: String, packed: PackedScene, stoop_deg: float, breath_y: float) -> TrailCompanion:
	return _spawn_walker(mname, breath_y, func(c: TrailCompanion) -> void: c.setup_scene(packed, 1.0, stoop_deg, false))


## Dapîr Gulê or one of her grandchildren, looking as they have since the Prologue.
func _spawn_family_member(mname: String, stoop_deg: float, breath_y: float) -> TrailCompanion:
	return _spawn_walker(mname, breath_y, func(c: TrailCompanion) -> void: GuleFamily.setup_walker(c, mname.to_lower(), stoop_deg))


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


func _build_group_and_interactables() -> void:
	_daye = _spawn_member_scene("Daye", DAYE_SCENE, -5.0, 1.32)
	_spawn_member_scene("Sirin", SIRIN_SCENE, -2.0, 1.36)
	_rostem = _spawn_member_scene("Rostem", ROSTEM_SCENE, -3.0, 1.44)
	_hesen = _spawn_member_scene("Hesen", HESEN_SCENE, -6.0, 1.38)
	_spawn_family_member("Gule", -9.0, 1.24)
	_hevi = _spawn_family_member("Hevi", 0.0, 0.96)
	_azad = _spawn_family_member("Azad", 0.0, 0.88)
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
		_shelter2_zone.available = GameState.pass_stage == 1 and not _flyover_active
	if _scarf_zone != null:
		_scarf_zone.available = GameState.pass_stage >= 2 and not GameState.found_red_scarf
	if _hevi_zone != null:
		_hevi_zone.available = GameState.found_red_scarf and GameState.hevi_scarf_answer == ""
	if _crest_zone != null:
		_crest_zone.available = _group_at_crest and not GameState.chapter3_completed


func _process(delta: float) -> void:
	_env_time += delta
	_update_foliage_sway(_env_time, 1.9, 0.75, 0.036)
	if not _flyover_done and GameState.pass_stage == 1 and not GameState.is_dialogue_active and avin.global_position.z < ROTOR_Z:
		_on_pass_rotor_trigger()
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
	_wave_the_others_across(1, "shelter1_regroup")


func _on_reach_shelter2() -> void:
	_wave_the_others_across(2, "shelter2_regroup")


## Avîn stands up and waves; then she is free to move while the others come across, to
## walk back to them or to wait. They talk once everyone is there and she is near.
func _wave_the_others_across(stage: int, talk: String) -> void:
	hud.hide_interact_prompt()
	avin.play_interaction("wave_over", _daye.global_position, false, true)
	GameState.set_objective("Keep watch until everyone is behind the stones.")
	_march_group_to_stage(stage, func() -> void: _talk_once_together(talk))


func _talk_once_together(talk: String) -> void:
	while true:
		if not is_inside_tree():
			return
		var apart := Vector2(avin.global_position.x - _daye.global_position.x, avin.global_position.z - _daye.global_position.z)
		if apart.length() < TOGETHER_DIST and not GameState.is_dialogue_active and not GameState.is_transitioning:
			break
		await get_tree().physics_frame
	hud.hide_interact_prompt()
	avin.face_point(_daye.global_position)
	dialogue_box.start_dialogue(talk)


func _on_pass_rotor_trigger() -> void:
	if _flyover_done:
		return
	_flyover_done = true
	if GameState.chapter2_choice == "wait_neighbors":
		_rotors_under_open_sky()
	else:
		_rotors_above_the_cloud()


## Protected by first-light cloud: muffled rotors pass above the grey. If the searchlight
## found Avîn's flame on the trail, they turn and fly the same line again, lower.
func _rotors_above_the_cloud() -> void:
	AudioManager.set_chapter3_mix(0.45)
	hud.show_whisper("Avîn", "#2E7485", "Rotors above the cloud. They can't see us in this grey.", 4.5)
	if not await _wait_sec(3.5):
		return
	AudioManager.set_chapter3_mix(0.0)
	if not GameState.trail_spotted:
		return
	if not await _wait_sec(5.0):
		return
	AudioManager.set_chapter3_mix(0.85)
	hud.show_whisper("Mam Rostem", "#8E9683", "He's turned round. The same line again, lower. That's for the light they saw.", 5.0, true)
	if not await _wait_sec(5.5):
		return
	AudioManager.set_chapter3_mix(0.0)


## Open sky: Avîn has a few seconds to get down behind a stone by herself. If she stays in
## the open, Mam Rostem runs out and pulls her down. Nobody is hit either way.
func _rotors_under_open_sky() -> void:
	_flyover_active = true
	_refresh_zone_availability()
	GameState.set_objective("Get down behind the nearest stones.")
	AudioManager.set_chapter3_mix(0.55)
	hud.show_whisper("Mam Rostem", "#8E9683", "Rotors on the ridge! Down behind the stones, Avîn!", 4.5)

	var left: float = ROTOR_WARNING_SEC
	while left > 0.0 and not _behind_cover():
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		left -= get_physics_process_delta_time()
		AudioManager.set_chapter3_mix(lerpf(1.0, 0.55, clampf(left / ROTOR_WARNING_SEC, 0.0, 1.0)))
	var pulled_down: bool = not _behind_cover()
	if pulled_down:
		pulled_down = await _rostem_runs_out()
		if not is_inside_tree():
			return

	GameState.is_transitioning = true
	hud.hide_interact_prompt()
	avin.play_interaction("duck_low", avin.global_position + Vector3(0.0, 0.0, -2.0), true, true)
	if pulled_down:
		_rostem.play_action("duck_low", true)
		AudioManager.play_foley("cloth")
	AudioManager.set_chapter3_mix(1.0)
	if not await _wait_sec(3.0):
		return
	AudioManager.set_chapter3_mix(0.25)
	if not await _wait_sec(1.4):
		return
	AudioManager.set_chapter3_mix(0.0)
	avin.release_interaction_hold()
	GameState.is_transitioning = false
	if pulled_down:
		_rostem.release_action()
		hud.show_whisper("Mam Rostem", "#8E9683", "You stood there looking up at it. Never look up. Go on, to the upper rocks.", 5.0)
		_rostem.walk_path(PackedVector3Array([_stage_slots(1)[2]]), 1.9)
	else:
		hud.show_whisper("Mam Rostem", "#8E9683", "Passed to the east. Move to the upper rocks!", 4.0)
	_flyover_active = false
	_refresh_zone_availability()
	GameState.set_objective("Cross the open saddle to the upper cover rocks.")


## Mam Rostem sprints from the first shelter to wherever Avîn is standing. False if she
## found cover by herself before he got there.
func _rostem_runs_out() -> bool:
	hud.show_whisper("Mam Rostem", "#8E9683", "Down! Get down!", 2.5)
	var waited: float = 0.0
	while waited < 6.0:
		if _behind_cover():
			_rostem.walk_path(PackedVector3Array([_stage_slots(1)[2]]), 1.9)
			return false
		var to_her := Vector3(avin.global_position.x - _rostem.global_position.x, 0.0, avin.global_position.z - _rostem.global_position.z)
		if to_her.length() < 0.95:
			break
		var beside: Vector3 = avin.global_position - to_her.normalized() * 0.7
		_rostem.walk_path(PackedVector3Array([_pass_point(beside.x, beside.z)]), ROSTEM_SPRINT)
		await get_tree().physics_frame
		if not is_inside_tree():
			return true
		waited += get_physics_process_delta_time()
	_rostem.stand_at(_rostem.global_position, _rostem.get_yaw())
	return true


## True next to one of the low stones or behind the rocks of the first shelter.
func _behind_cover() -> bool:
	var at := Vector2(avin.global_position.x, avin.global_position.z)
	for stone in COVER_STONES:
		if at.distance_to(Vector2(pass_center_x(stone.z) + stone.x, stone.z)) < COVER_REACH:
			return true
	return at.distance_to(Vector2(pass_center_x(SHELTER1_Z) + 1.5, SHELTER1_Z - 1.0)) < 2.6


## While Avîn goes ahead to the thorn bush, Bapîr Hesen spreads his coat on the wet stone
## and prays, facing south, the way they came. Mam Rostem watches the sky for him.
func _hesen_prays() -> void:
	var spot: Vector3 = _pass_point(pass_center_x(SHELTER2_Z + 2.2) + 1.1, SHELTER2_Z + 2.2)
	_hesen.walk_path(PackedVector3Array([spot]), 1.2, func() -> void:
		_hesen.face_toward(spot + Vector3(0.0, 0.0, 6.0))
		if not await _wait_sec(1.1):
			return
		_hesen.play_action("rest_low", true)
		if not await _wait_sec(1.0) or GameState.hevi_scarf_answer != "":
			return
		_kneel_hesen(spot)
		if GameState.is_dialogue_active:
			return
		hud.show_whisper("Avîn", "#2E7485", "Bapîr Hesen has spread his coat on the wet stone. Mam Rostem watches the sky until he is done.", 6.0, true)
	)


## At the low point of the crouch the walking rig gives way to the kneeling figure.
func _kneel_hesen(spot: Vector3) -> void:
	_hesen.visible = false
	_prayer_cloth = MeshInstance3D.new()
	_prayer_cloth.name = "HesenCoat"
	var cloth := BoxMesh.new()
	cloth.size = Vector3(0.74, 0.03, 1.12)
	_prayer_cloth.mesh = cloth
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Mat_ClothCoat"
	mat.albedo_color = Color("#4A4338")
	mat.roughness = 0.97
	_prayer_cloth.material_override = mat
	_prayer_cloth.position = spot + Vector3(0.0, 0.03, 0.28)
	_prayer_cloth.rotation.x = atan(0.135)
	npcs_root.add_child(_prayer_cloth)
	_hesen_praying = StrandedVillager.new()
	_hesen_praying.name = "HesenPraying"
	_hesen_praying.fixed_scene = HESEN_SCENE
	_hesen_praying.kind = VillagerLook.Kind.OLD_MAN
	_hesen_praying.pose = StrandedVillager.Pose.SIT_PRAY
	_hesen_praying.facing_deg = 180.0
	_hesen_praying.position = spot + Vector3(0.0, 0.04, 0.0)
	npcs_root.add_child(_hesen_praying)


func _hesen_rises() -> void:
	if _hesen_praying == null:
		return
	_hesen_praying.queue_free()
	_hesen_praying = null
	_prayer_cloth.queue_free()
	_hesen.visible = true
	_hesen.release_action()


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


## The red wool stays where Avîn's answer sent it: round Hêvî's collar or Azad's wrist.
func _hand_over_scarf() -> void:
	if GameState.hevi_scarf_answer == "hope":
		GuleFamily.wear_scarf(_hevi)
	elif GameState.hevi_scarf_answer == "truth":
		GuleFamily.tie_wrist_wool(_azad)


## From the last rocks everyone walks on together; nobody has to be waved across again.
func _group_follows_to_crest() -> void:
	_hesen_rises()
	_march_group_to_stage(3, func() -> void:
		_group_at_crest = true
		_refresh_zone_availability())


func _on_reach_crest() -> void:
	hud.hide_interact_prompt()
	GameState.pass_stage = 3
	_begin_look_back_at_village()
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
	dialogue_box.start_dialogue("pass_crest_farewell")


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
			_reached_stage(1, "Cross the open saddle to the upper cover rocks.")
		"shelter2_regroup":
			_reached_stage(2, "Check the red cloth caught on the thorns ahead.")
			_hesen_prays()
		"hevi_scarf_hope", "hevi_scarf_truth":
			_hand_over_scarf()
			_group_follows_to_crest()
			_refresh_zone_availability()
			GameState.set_objective("Climb to the crest of the Derbend pass.")
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		"pass_crest_farewell":
			_begin_crest_crossing_ending()


func _reached_stage(stage: int, next_objective: String) -> void:
	GameState.pass_stage = stage
	_refresh_zone_availability()
	GameState.set_objective(next_objective)
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)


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
