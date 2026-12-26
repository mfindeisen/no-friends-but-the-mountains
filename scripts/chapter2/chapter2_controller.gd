extends ChapterBase
class_name Chapter2Controller

## Act I — Chapter II: The Trail to the Şikeft (1988)
## Dusk ascent up the goat trail with Dayê on Avîn's arm and the brass çira in her other
## hand (F covers it under her shawl when the helicopter's searchlight sweeps the bend),
## helping Dayê up the rock step, past the shepherds' cairns (kevirê rê), to the hidden
## cave (şikeft) and the council. If Avîn decides to wait for the neighbours, the morning
## of waiting is played in the cave too: the embers, Hêvî at the mouth, the shepherd's boy.

const DAYE_SCENE: PackedScene = preload("res://assets/models/daye.glb")
const SIRIN_SCENE: PackedScene = preload("res://assets/models/xaltika_sirin.glb")
const ROSTEM_SCENE: PackedScene = preload("res://assets/models/mam_rostem.glb")
const HESEN_SCENE: PackedScene = preload("res://assets/models/bapir_hesen.glb")
const SEARCHLIGHT_SCRIPT: Script = preload("res://scripts/prologue/searchlight_sweep.gd")
## Where Dapîr Gulê sits in the şikeft (the cave floor is flat at trail_y(-54)).
const GULE_CAVE_POS := Vector3(-3.1, 9.6, -56.9)
## Azad asleep near the cave mouth, and where he sleeps once Avîn has carried him to the
## warm stones (the run where she brought nothing from home).
const AZAD_CAVE_POS := Vector3(-3.0, 9.6, -55.9)
const AZAD_HEARTH_POS := Vector3(-0.5, 9.6, -57.5)
const AZAD_HEARTH_FACE: float = 0.0 # facing the fire, head toward Dayê
## Dayê's kelîm over Azad: size (length, height, width) and place in his rig's frame.
const KELIM_COVER_SIZE := Vector3(0.72, 0.30, 0.66)
const KELIM_COVER_AT := Vector3(-0.32, 0.0, -0.12)
const KELIM_COVER_YAW: float = 0.0
## Dayê's seated model on her bedding in the şikeft, and where she stands to sit down.
const DAYE_CAVE_POS := Vector3(-1.95, 9.6, -58.5)
const DAYE_SIT_SPOT := Vector3(-1.55, 9.6, -57.95)
## Mam Rostem's post above the bend, where he watches the gorge.
const ROSTEM_POST_Z: float = -24.5
## Where the rock step is: the pair stops just below it.
const STEP_Z: float = -13.2
## Where Avîn wakes on the morning of waiting, and the boy who comes up out of the fog.
const MORNING_SPOT := Vector3(0.1, 9.6, -56.3)
const SHEPHERD_BOY_SEED: int = 8123
## Dayê's breath on the climb: seconds between two breaths, at the bottom and at the top.
const BREATH_EVERY := Vector2(7.5, 3.4)

@onready var dusk_light: DirectionalLight3D = $DuskMoonLight
@onready var npcs_root: Node3D = $NPCsRoot
@onready var interactables_root: Node3D = $InteractablesRoot

## Dayê on the trail (arm in arm with Avîn) until she sits down in the şikeft.
var _daye: TrailCompanion = null
var _daye_cave_node: Node3D = null
var _rostem_scout_zone: InteractableZone = null
## Mam Rostem on the trail: beside them at the start, then at his post above the bend.
var _rostem: TrailCompanion = null
var _searchlight: SearchlightSweep = null
var _spotted_sequence: bool = false
var _rostem_cave_node: Node3D = null
var _rostem_cave_zone: InteractableZone = null
var _cairn_zone: InteractableZone = null
var _cave_hearth_zone: InteractableZone = null
var _sirin_cave_zone: InteractableZone = null
var _gule_cave_zone: InteractableZone = null
var _azad_zone: InteractableZone = null
var _azad_node: Node3D = null
var _daye_mat: Node3D = null
var _sirin_cave_node: Node3D = null
var _cave_fire: FireEmitter = null
var _cave_warm_light: OmniLight3D = null
var _cave_cira_prop: Node3D = null
var _cave_tea_prop: Node3D = null
var _morning_embers_zone: InteractableZone = null
var _morning_hevi_zone: InteractableZone = null
var _embers_covered: bool = false
var _sat_with_hevi: bool = false
var _shepherd_boy: TrailCompanion = null
var _breath_in: float = 4.0
var _cave_cutaway_mats: Array[ShaderMaterial] = []
var _cave_cut_strength: float = 0.0

var _searchlight_warned: bool = false
var _entered_cave: bool = false
var _rock_step_sealed: bool = false
var _default_cam_offset := Vector3(8.2, 9.8, 11.2)
var _cave_cam_offset := Vector3(3.8, 4.3, 8.6)


func _ready() -> void:
	var is_loading: bool = GameState.has_pending_load()
	if not is_loading:
		GameState.start_chapter2_state()

	var steps: Array[Callable] = Chapter2SetBuilder.build_steps(self)
	steps.append(func() -> void:
		_build_searchlight()
		_build_npcs_and_interactables()
		_build_trail_triggers())
	steps.append(func() -> void: WorldStyle.stylize(self))
	_run_chapter_setup(steps, _finalize_ready.bind(is_loading))


func _finalize_ready(managed_by_fader: bool, is_loading: bool) -> void:
	avin.set_carrying_kelim(false)
	avin.set_holding_cira(not GameState.cave_fire_lit)
	_connect_common_signals()
	dialogue_box.choice_selected.connect(_on_dialogue_choice_selected)
	dialogue_box.dialogue_finished.connect(_on_dialogue_finished)
	chapter_transition.opening_card_finished.connect(_on_opening_card_finished)
	chapter_transition.continue_requested.connect(_on_continue_to_chapter3)
	chapter_transition.resume_explore_requested.connect(_on_resume_explore)

	AudioManager.start_chapter2_ambience()

	if is_loading:
		var saved: Dictionary = GameState.consume_pending_load()
		_restore_loaded_state(saved)
	else:
		avin.global_position = Vector3(trail_center_x(7.5), trail_y(7.5) + 0.15, 7.5)
		avin.visual_root.rotation.y = 0.0
		_daye.start_escort(false)
		# Mam Rostem waits just ahead of them, facing back, until he has said his piece.
		_rostem.stand_at(_trail_point(trail_center_x(5.7) + 0.7, 5.7), PI)
		_rostem.face_toward(avin.global_position)
		if not managed_by_fader:
			chapter_transition.play_opening_card(
				"Chapter II",
				"The Trail to the Cave",
				"The goat path, at dusk"
			)
	camera_rig.set_target(avin)


func _restore_loaded_state(saved: Dictionary) -> void:
	_restore_player_transform(
		saved,
		Vector3(trail_center_x(7.5), trail_y(7.5) + 0.15, 7.5),
		func(_x: float, z: float) -> float: return trail_y(z)
	)

	_rostem_to_post(true)
	# Saves from before Dayê walked with Avîn (version 1) only know where Avîn stood.
	var z: float = avin.global_position.z
	if z < STEP_Z - 1.2:
		GameState.helped_daye_trail = true
	if GameState.helped_daye_trail:
		_seal_rock_step_behind()
	if GameState.cave_fire_lit or GameState.daye_in_cave or z < -53.8:
		_seat_daye_in_cave()
	else:
		_daye.start_escort(false)
	if GameState.found_cairn and _cairn_zone != null:
		_cairn_zone.available = false
	if GameState.cave_fire_lit:
		_activate_cave_sanctuary_visuals(true)
	if GameState.cave_morning:
		_set_cave_morning()
	_restore_objective("Lead Dayê up the goat trail to the cave. Press F to cover your lamp.")


## Gentle S-curve mountain goat path meandering uphill from z = +9 to the cave mouth at z = -55.
static func trail_center_x(z: float) -> float:
	if z <= -50.0:
		return lerpf(sin(-50.0 * 0.115) * 3.1, 0.0, clampf((-50.0 - z) / 6.0, 0.0, 1.0))
	if z >= 5.0:
		return lerpf(sin(5.0 * 0.115) * 3.1, 0.0, clampf((z - 5.0) / 4.0, 0.0, 1.0))
	return sin(z * 0.115) * 3.1


## Climbing Zagros limestone trail height profile, with a raised limestone rock step
## around STEP_Z - 1.2 and leveling out cleanly inside the şikeft cave (z <= -54).
static func trail_y(z: float) -> float:
	var base: float
	if z >= 6.0:
		base = 0.0
	elif z <= -54.0:
		base = (6.0 - (-54.0)) * 0.16
	else:
		base = (6.0 - z) * 0.16
	# Raised knee-high limestone hurdle across the trail just above STEP_Z so Avîn & Dayê
	# must genuinely climb up onto the stones instead of walking through them.
	var step_rise: float = smoothstep(STEP_Z - 0.30, STEP_Z - 0.85, z)
	var step_fall: float = 1.0 - smoothstep(STEP_Z - 1.60, STEP_Z - 2.35, z)
	return base + 0.54 * step_rise * step_fall


func _update_cave_cutaway(delta: float) -> void:
	if _cave_cutaway_mats.is_empty() or avin == null:
		return
	# Ramp in as Avîn reaches the cave mouth, fully open once she is inside.
	var z: float = avin.global_position.z
	var target: float = clampf((-51.5 - z) / 2.5, 0.0, 1.0)
	_cave_cut_strength = move_toward(_cave_cut_strength, target, delta * 1.6)
	var cam_pos: Vector3 = camera_rig.camera.global_position
	var target_pos: Vector3 = avin.global_position + Vector3(0.0, 1.0, 0.0)
	for mat in _cave_cutaway_mats:
		mat.set_shader_parameter("cut_strength", _cave_cut_strength)
		mat.set_shader_parameter("cut_camera_pos", cam_pos)
		mat.set_shader_parameter("cut_target_pos", target_pos)


func _build_searchlight() -> void:
	# Distant helicopter searchlight sweeping across the exposed mid-trail cliff bend (z = -28..-35)!
	var sl := SEARCHLIGHT_SCRIPT.new() as SearchlightSweep
	sl.name = "GorgeSearchlight"
	sl.position = Vector3(16.0, trail_y(-31.0) + 16.0, -28.0)
	sl.sweep_center = Vector3(trail_center_x(-31.0), trail_y(-31.0), -31.0)
	sl.sweep_span_x = 6.5
	sl.sweep_span_z = 7.5
	sl.target = avin
	# Seen with the flame uncovered: the beam stops on her (no game over, see below).
	sl.is_target_exposed = func() -> bool:
		return not GameState.is_cira_covered and avin.is_holding_cira() and not GameState.is_dialogue_active
	sl.target_spotted.connect(_on_searchlight_spotted)
	env_root.add_child(sl)
	_searchlight = sl


func _build_npcs_and_interactables() -> void:
	# 1. Dayê, arm in arm with Avîn the whole way up (using her own full-rig model!)
	_daye = TrailCompanion.new()
	_daye.name = "DayeWalking"
	_daye.avin = avin
	_daye.ground_at = _trail_point
	npcs_root.add_child(_daye)
	_daye.setup_scene(DAYE_SCENE, 1.0, -5.0, true)
	var daye_visual: Node3D = _daye.get_node_or_null("Visual") as Node3D
	if daye_visual != null:
		daye_visual.add_child(OrganicFX.make_cold_breath(Vector3(0.0, 1.32, -0.18)))
	avin.set_cold_breath(true)

	# 2. Mam Rostem: speaks with them at the start, then goes ahead to watch the bend.
	_rostem = TrailCompanion.new()
	_rostem.name = "MamRostemWalking"
	_rostem.avin = avin
	_rostem.ground_at = _trail_point
	npcs_root.add_child(_rostem)
	_rostem.setup_scene(ROSTEM_SCENE, 1.0, 0.0, false)
	var rostem_visual: Node3D = _rostem.get_node_or_null("Visual") as Node3D
	if rostem_visual != null:
		rostem_visual.add_child(OrganicFX.make_cold_breath(Vector3(0.0, 1.44, -0.18)))
	var rostem_post: Vector3 = _rostem_post()
	_rostem_scout_zone = _add_interact_zone("RostemScoutZone", rostem_post + Vector3(0.9, 0.9, 0.4), 1.05, "Whisper with Mam Rostem", false, _on_rostem_scout)
	_rostem_scout_zone.available = false

	# 3. Optional ancient shepherd's cairn (kevirê rê) reflection at z = -41.5
	var cairn_pos := Vector3(trail_center_x(-41.5) + 2.2, trail_y(-41.5), -41.5)
	_cairn_zone = _add_interact_zone("CairnZone", cairn_pos + Vector3(-0.7, 0.7, 0.0), 0.95, "Examine the shepherds' cairn", true, _on_examine_cairn)

	# 4. Inside the Şikeft Cave: Xaltîka Şîrîn, Bapîr Hesen, and (once hearth is lit) Dayê & Mam Rostem!
	var cave_y: float = trail_y(-58.8)

	# Xaltîka Şîrîn sits cross-legged by the hearth using her own full-rig model.
	_sirin_cave_node = _seated_scene_figure("SirinInCave", SIRIN_SCENE, Vector3(1.55, cave_y, -59.2), 35.0)

	var hesen := HESEN_SCENE.instantiate() as Node3D
	hesen.name = "HesenInCave"
	hesen.position = Vector3(1.35, cave_y, -57.4)
	hesen.rotation_degrees.y = 110.0
	npcs_root.add_child(hesen)
	StrandedVillager.pose_model_static(hesen, StrandedVillager.Pose.SIT_CROSS)
	_attach_npc_animator(hesen, "hesen", true)

	_daye_cave_node = DAYE_SCENE.instantiate() as Node3D
	_daye_cave_node.name = "DayeInCave"
	_daye_cave_node.position = Vector3(DAYE_CAVE_POS.x, cave_y, DAYE_CAVE_POS.z)
	_daye_cave_node.rotation_degrees.y = -115.0
	_daye_cave_node.visible = false
	npcs_root.add_child(_daye_cave_node)
	StrandedVillager.pose_model_static(_daye_cave_node, StrandedVillager.Pose.SIT_CROSS)
	_attach_npc_animator(_daye_cave_node, "daye", true)

	# Mam Rostem joins them by the fire once it is lit (see _activate_cave_sanctuary_visuals).

	# Dapîr Gulê (carried up by Mam Rostem) against the left wall, facing the hearth, with
	# Azad asleep beside her; Hêvî sits by the windbreak at the mouth, watching the dark
	# for her mother.
	var family := GuleFamily.new()
	family.name = "GuleFamilyInCave"
	family.members = [
		{"who": "gule", "pose": StrandedVillager.Pose.SIT_WALL, "at": GULE_CAVE_POS, "face": -58.0},
		{"who": "azad", "pose": StrandedVillager.Pose.LIE_SIDE, "at": AZAD_CAVE_POS, "face": -150.0},
		{"who": "hevi", "pose": StrandedVillager.Pose.SIT_WALL, "at": Vector3(-1.7, cave_y, -55.3), "face": 175.0},
	]
	npcs_root.add_child(family)
	_azad_node = family.get_node_or_null("Azad") as Node3D

	# Quiet moments by the fire once it is lit: Xaltîka Şîrîn, and Dapîr Gulê with the children.
	_sirin_cave_zone = _add_interact_zone("SirinCaveZone", Vector3(2.05, cave_y + 0.9, -58.9), 0.90, "Sit with Xaltîka Şîrîn", false, _on_sit_with_sirin)
	_sirin_cave_zone.available = false
	_gule_cave_zone = _add_interact_zone("GuleCaveZone", GULE_CAVE_POS + Vector3(0.75, 0.9, -0.2), 0.90, "Sit with Dapîr Gulê and the children", false, _on_sit_with_gule)
	_gule_cave_zone.available = false
	_azad_zone = _add_interact_zone("AzadZone", AZAD_CAVE_POS + Vector3(0.35, 0.5, 0.15), 0.75, "Lay Dayê's kelîm over Azad", false, _on_tend_azad)
	_azad_zone.available = false

	# Cave hearth interaction to set down the çira & light the hidden fire
	_cave_hearth_zone = _add_interact_zone("CaveHearthZone", Vector3(0.0, cave_y + 0.7, -58.6), 1.0, "Light the sheltered cave hearth", true, _on_light_cave_hearth)
	# Final Act I council interaction with Mam Rostem (activates once the cave hearth is lit!)
	_rostem_cave_zone = _add_interact_zone("CaveCouncilZone", Vector3(-1.1, cave_y + 0.9, -59.6), 1.05, "Join the cave council", false, _on_cave_council)
	_rostem_cave_zone.available = false

	# The morning of waiting (see _begin_waiting_morning).
	_morning_embers_zone = _add_interact_zone("MorningEmbersZone", Vector3(0.0, cave_y + 0.7, -58.6), 1.0, "Cover the embers with ash", true, _on_cover_embers)
	_morning_embers_zone.available = false
	_morning_hevi_zone = _add_interact_zone("MorningHeviZone", Vector3(-1.0, cave_y + 0.9, -55.1), 0.95, "Sit with Hêvî at the cave mouth", true, _on_sit_with_hevi)
	_morning_hevi_zone.available = false


## Ground point on the trail at (x, z), for the walkers (the same noise as the terrain).
func _trail_point(x: float, z: float) -> Vector3:
	var y: float = trail_y(z)
	var dx: float = x - trail_center_x(z)
	if not (z < -53.0 and z > -66.0 and absf(dx) < 5.2):
		y += sin(x * 0.7 + z * 0.5) * 0.10 * clampf((absf(dx) - 2.4) / 3.5, 0.0, 1.0)
	return Vector3(x, y, z)


func _rostem_post() -> Vector3:
	return _trail_point(trail_center_x(ROSTEM_POST_Z) - 1.85, ROSTEM_POST_Z)


## Mam Rostem goes up to his post above the bend (or is simply there, on restore).
func _rostem_to_post(instant: bool) -> void:
	var post: Vector3 = _rostem_post()
	var arrive := func() -> void:
		_rostem.face_toward(post + Vector3(3.0, 0.0, 1.2))
		if _rostem_scout_zone != null:
			_rostem_scout_zone.available = true
	if instant:
		_rostem.stand_at(post, deg_to_rad(-110.0))
		arrive.call()
		return
	var pts := PackedVector3Array()
	var z: float = _rostem.global_position.z - 1.5
	while z > ROSTEM_POST_Z + 1.0:
		pts.append(_trail_point(trail_center_x(z) + 0.9, z))
		z -= 2.0
	pts.append(post)
	_rostem.walk_path(pts, 1.9, arrive)


func _seated_scene_figure(node_name: String, packed: PackedScene, pos: Vector3, facing: float) -> StrandedVillager:
	var f := StrandedVillager.new()
	f.name = node_name
	f.fixed_scene = packed
	f.pose = StrandedVillager.Pose.SIT_CROSS
	f.facing_deg = facing
	f.position = pos
	npcs_root.add_child(f)
	return f


func _add_trail_trigger(tname: String, z_pos: float, callback: Callable, depth: float = 2.2) -> void:
	_add_player_trigger(
		tname,
		Vector3(trail_center_x(z_pos), trail_y(z_pos) + 1.5, z_pos),
		Vector3(9.0, 4.0, depth),
		callback,
		interactables_root
	)


func _build_trail_triggers() -> void:
	# The rock step: fires only once Avîn stands directly in front of the stone lip.
	_add_trail_trigger("RockStepTrigger", STEP_Z - 0.35, func() -> void:
		if not GameState.helped_daye_trail and _daye != null and _daye.state == TrailCompanion.State.ESCORT:
			_begin_daye_step()
	, 0.45)
	_add_trail_trigger("HelicopterSwellTrigger", -25.5, func() -> void:
		AudioManager.set_chapter2_mix(0.05, 0.75, false)
		hud.show_whisper("Mam Rostem", "#8E9683", "Rotors! Cover the flame, Avîn!", 6.0)
		GameState.set_objective("Cover your lamp (F) and keep to the rock until the beam has passed.")
	)
	_add_trail_trigger("ExposedLedgeCheckTrigger", -31.5, func() -> void:
		if not GameState.is_cira_covered and not _searchlight_warned:
			_searchlight_warned = true
			hud.show_whisper("Mam Rostem", "#8E9683", "Shield the flame! Keep to the cliff shadow!", 5.5)
		elif GameState.is_cira_covered:
			hud.show_whisper("Mam Rostem", "#8E9683", "Good. Stay dark. The beam is passing below us.", 5.0)
	)
	_add_trail_trigger("PastSearchlightTrigger", -39.5, func() -> void:
		AudioManager.set_chapter2_mix(0.05, 0.25, false)
		hud.show_whisper("Avîn", "#2E7485", "The rotors are fading south. The cave is just ahead.", 5.0)
		GameState.set_objective("Uncover your lamp (F) and climb on to the cave.")
	)
	_add_trail_trigger("CaveMouthTrigger", -53.8, func() -> void:
		_entered_cave = true
		AudioManager.set_chapter2_mix(0.25, 0.0, true)
		if GameState.is_cira_covered:
			GameState.set_cira_covered(false)
		if not GameState.daye_in_cave:
			_daye_sits_down()
		if not GameState.cave_fire_lit:
			GameState.set_objective("Light the sheltered hearth inside the cave.")
	)


func _process(delta: float) -> void:
	_env_time += delta
	_update_npc_idles(delta)
	_update_foliage_sway(_env_time, 1.55, 0.7, 0.025)

	# Smoothly transition elevated camera down into intimate cave framing when Avîn enters the şikeft!
	var in_cave_now: bool = avin != null and avin.global_position.z < -53.0
	var target_off: Vector3 = _cave_cam_offset if in_cave_now else _default_cam_offset
	camera_rig.follow_offset = camera_rig.follow_offset.lerp(target_off, clampf(delta * 2.4, 0.0, 1.0))
	_update_cave_cutaway(delta)
	_update_daye_breath(delta)

	if _cave_warm_light != null:
		var base_e: float = 2.6 if GameState.cave_fire_lit else 1.35
		if GameState.cave_morning:
			base_e = 0.7
		_cave_warm_light.light_energy = base_e + sin(_env_time * 5.2) * 0.22


## Arm in arm with her, Avîn hears how the climb gets into Dayê's chest: more often the
## higher they are, and whenever they have to stop.
func _update_daye_breath(delta: float) -> void:
	if _daye == null or _daye.state != TrailCompanion.State.ESCORT or GameState.is_dialogue_active:
		return
	_breath_in -= delta
	if _breath_in > 0.0:
		return
	var climbed: float = clampf((6.0 - avin.global_position.z) / 58.0, 0.0, 1.0)
	_breath_in = 2.6 if avin.is_escort_pausing() else lerpf(BREATH_EVERY.x, BREATH_EVERY.y, climbed) * randf_range(0.85, 1.2)
	AudioManager.play_voice("breath", _daye, Vector3(0.0, 1.3, 0.0))


func _on_opening_card_finished() -> void:
	dialogue_box.start_dialogue("trail_opening")


## Below the rock step the pair stops: Dayê sinks down on her heels to get her breath
## back, and Avîn goes down beside her, holding her under the arm while they talk.
func _begin_daye_step() -> void:
	GameState.is_transitioning = true
	hud.hide_interact_prompt()
	avin.stop_cinematic_walk()
	_daye.play_action("rest_low", true)
	if not await _wait_sec(0.5):
		return
	var ahead: Vector3 = avin.global_position + Basis(Vector3.UP, avin.visual_root.rotation.y) * Vector3(0.0, 0.0, -3.0)
	# Held at the crouch; the dialogue's end releases it (see _on_dialogue_finished) and
	# the lift that follows ends in _climb_past_step.
	avin.play_interaction("help_up", ahead, true, true, Callable(), _climb_past_step)
	if not await _wait_sec(0.8):
		return
	dialogue_box.start_dialogue("help_daye_step_tea" if GameState.has_tea else "help_daye_step")


## After her words Avîn straightens up and takes Dayê's weight; Dayê rises with her.
func _help_daye_up_the_step() -> void:
	GameState.is_transitioning = true
	_daye.release_action()
	_daye.play_action("rise_supported")


func _climb_past_step() -> void:
	var base_z: float = avin.global_position.z
	var slab_z: float = STEP_Z - 1.15 if absf(base_z - STEP_Z) < 2.2 else base_z - 1.05
	var past_z: float = slab_z - 1.15

	# Phase 1: Avîn steps up onto the limestone slab first while Dayê waits at its foot.
	var daye_foot_pos: Vector3 = _daye.global_position if _daye != null else avin.global_position
	if _daye != null:
		_daye.stop_escort()
		_daye.face_toward(Vector3(trail_center_x(slab_z), trail_y(slab_z), slab_z))

	var avin_start_pos: Vector3 = avin.global_position
	var avin_slab_pos := Vector3(trail_center_x(slab_z) + 0.18, trail_y(slab_z), slab_z)
	avin.play_interaction("step_up", avin_slab_pos, false, true)
	AudioManager.play_footstep(0.15)
	var avin_tw := create_tween()
	avin_tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(avin):
			return
		var p: Vector3 = avin_start_pos.lerp(avin_slab_pos, u)
		p.y = trail_y(p.z) + sin(u * PI) * 0.12
		avin.velocity = Vector3.ZERO
		avin.global_position = p
	, 0.0, 1.0, 2.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await avin_tw.finished
	if not is_inside_tree():
		return
	AudioManager.play_footstep(0.08)
	if not await _wait_sec(0.75):
		return

	# Phase 2: Avîn turns back down the step, reaches out slowly, and pulls Dayê up inch by inch.
	if _daye != null:
		var daye_slab_pos := Vector3(trail_center_x(slab_z) - 0.19, trail_y(slab_z), slab_z + 0.04)
		avin.play_interaction("pull_up_step", daye_foot_pos, false, true)
		if not await _wait_sec(1.15):
			return
		_daye.face_toward(avin.global_position)
		_daye.play_action("climb_step_supported")
		AudioManager.play_foley("cloth")
		AudioManager.play_footstep(0.12)
		var start_p: Vector3 = _daye.global_position
		var mid_step_played: Array[bool] = [false]
		var climb_tw := create_tween()
		climb_tw.tween_method(func(u: float) -> void:
			if not is_instance_valid(_daye):
				return
			var p: Vector3 = start_p.lerp(daye_slab_pos, u)
			p.y += sin(u * PI) * 0.14
			_daye.global_position = p
			if u >= 0.52 and not mid_step_played[0]:
				mid_step_played[0] = true
				AudioManager.play_footstep(0.10)
		, 0.0, 1.0, 4.40).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		await climb_tw.finished
		if not is_inside_tree():
			return
		AudioManager.play_footstep(0.08)
		if not await _wait_sec(0.55):
			return
		# Smoothly turn both Avîn and Dayê back to face uphill BEFORE re-linking arms,
		# so start_escort() never swings Dayê 180° around Avîn's body.
		var uphill_pos := Vector3(trail_center_x(past_z), trail_y(past_z), past_z)
		var uphill_yaw: float = atan2(-(uphill_pos.x - avin.global_position.x), -(uphill_pos.z - avin.global_position.z))
		var start_yaw: float = avin.visual_root.rotation.y
		_daye.face_toward(uphill_pos)
		var turn_tw := create_tween()
		turn_tw.tween_method(func(u: float) -> void:
			if is_instance_valid(avin):
				avin.visual_root.rotation.y = lerp_angle(start_yaw, uphill_yaw, u)
		, 0.0, 1.0, 0.70).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await turn_tw.finished
		if not is_inside_tree():
			return
		_daye.start_escort(true)
		if not await _wait_sec(0.85):
			return

	# Phase 3: Arm in arm again, they step slowly off the far side of the slab onto the upper trail.
	var target := Vector3(trail_center_x(past_z), trail_y(past_z), past_z)
	avin.start_cinematic_walk(target, 0.55)
	var waited: float = 0.0
	while waited < 8.0:
		if not is_inside_tree():
			return
		var flat := Vector2(avin.global_position.x - target.x, avin.global_position.z - target.z)
		if flat.length() < 0.32:
			break
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
	avin.stop_cinematic_walk()
	_seal_rock_step_behind()
	GameState.helped_daye_trail = true
	GameState.is_transitioning = false
	GameState.set_objective("Continue uphill towards Mam Rostem and the cave.")
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)


## One-way barrier across the rock step once Avîn and Dayê have climbed above it,
## so they cannot walk back down over the slab.
func _seal_rock_step_behind() -> void:
	if _rock_step_sealed:
		return
	_rock_step_sealed = true
	var barrier_z: float = STEP_Z - 1.45
	_add_boundary_wall(
		"RockStepBackBarrier",
		Vector3(trail_center_x(barrier_z), trail_y(barrier_z) + 2.5, barrier_z),
		Vector3(9.0, 8.0, 0.8)
	)


## In the şikeft Dayê lets go of Avîn's arm, walks to her bedding and sits down; at the
## low point of the crouch the walking rig gives way to her own seated model.
func _daye_sits_down() -> void:
	GameState.daye_in_cave = true
	GameState.update_chapter2_movement_weight()
	_daye.stop_escort()
	var cave_y: float = trail_y(-58.0)
	var spot := Vector3(DAYE_SIT_SPOT.x, cave_y, DAYE_SIT_SPOT.z)
	_daye.walk_path(PackedVector3Array([spot]), 0.9, func() -> void:
		if not is_inside_tree():
			return
		_daye.face_toward(Vector3(0.0, cave_y, -58.8))
		if not await _wait_sec(0.5):
			return
		_daye.play_action("kneel_listen")
		if not await _wait_sec(0.5):
			return
		_seat_daye_in_cave()
		GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
	)


func _seat_daye_in_cave() -> void:
	GameState.daye_in_cave = true
	GameState.update_chapter2_movement_weight()
	if _daye != null:
		_daye.stop_escort()
		_daye.visible = false
		_daye.process_mode = Node.PROCESS_MODE_DISABLED
	if _daye_cave_node != null:
		_daye_cave_node.visible = true


## The beam has stopped on Avîn's open flame. Dayê pulls her against the rock, the çira
## goes under the shawl, and they wait, crouched, until the light moves on.
func _on_searchlight_spotted() -> void:
	if _spotted_sequence:
		return
	_spotted_sequence = true
	GameState.trail_spotted = true
	GameState.is_transitioning = true
	hud.hide_interact_prompt()
	AudioManager.set_chapter2_mix(0.05, 1.0, false)
	hud.show_whisper("Dayê", "#9A4854", "Down! Here, against the rock! Cover the flame!", 4.0)
	var z: float = avin.global_position.z - 0.3
	var shadow := Vector3(trail_center_x(z) - 2.4, trail_y(z), z)
	avin.start_cinematic_walk(shadow, 2.0)
	var waited: float = 0.0
	while waited < 2.2:
		if Vector2(avin.global_position.x - shadow.x, avin.global_position.z - shadow.z).length() < 0.3:
			break
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
	avin.stop_cinematic_walk()
	GameState.set_cira_covered(true)
	avin.play_interaction("duck_low", avin.global_position + Vector3(3.0, 0.0, 0.0), true, true)
	if _daye != null and _daye.state == TrailCompanion.State.ESCORT:
		_daye.play_action("rest_low", true)
	if _searchlight != null and _searchlight.is_holding():
		await _searchlight.target_lost
		if not is_inside_tree():
			return
	# The rotors linger; then nothing but the wind for a while.
	if not await _wait_sec(1.2):
		return
	AudioManager.set_chapter2_mix(0.05, 0.55, false)
	if not await _wait_sec(2.4):
		return
	hud.show_whisper("Mam Rostem", "#8E9683", "It's passed. Keep the flame covered. Slowly now.", 4.5)
	# The one she leads is the one holding her up here (queued after Rostem's whisper).
	hud.show_whisper("Avîn", "#2E7485", "My hands won't stop shaking. Dayê is the one holding me now.", 4.5, true)
	avin.release_interaction_hold()
	if _daye != null:
		_daye.release_action()
	GameState.is_transitioning = false
	_spotted_sequence = false


func _on_rostem_scout() -> void:
	hud.hide_interact_prompt()
	avin.play_interaction("greet_talk", _rostem.global_position, false, false)
	dialogue_box.start_dialogue("rostem_trail_scout")


func _on_examine_cairn() -> void:
	hud.hide_interact_prompt()
	GameState.found_cairn = true
	var cairn_pos := Vector3(trail_center_x(-41.5) + 2.2, trail_y(-41.5), -41.5)
	avin.play_interaction("inspect_low", cairn_pos, true, false)
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
	dialogue_box.start_dialogue("cairn_memory")


func _on_light_cave_hearth() -> void:
	hud.hide_interact_prompt()
	var hearth_pos := Vector3(0.0, trail_y(-58.8), -58.8)
	avin.play_interaction(
		"tend_fire",
		hearth_pos,
		false,
		true,
		func() -> void:
			GameState.cave_fire_lit = true
			_activate_cave_sanctuary_visuals(false)
			AudioManager.play_foley("fire")
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true),
		func() -> void:
			dialogue_box.start_dialogue("sikeft_light_hearth")
	)


func _activate_cave_sanctuary_visuals(instant: bool) -> void:
	avin.set_holding_cira(false)
	avin.set_cold_breath(false)
	if _cave_fire != null:
		_cave_fire.visible = true
		_cave_fire.set_process(true)
		_cave_fire.add_sound(-6.0, 18.0)
	if _cave_cira_prop != null:
		_cave_cira_prop.visible = true
	if _cave_tea_prop != null:
		_cave_tea_prop.visible = true
	# Dayê has sat down by now; Mam Rostem has followed them up from his post.
	_seat_daye_in_cave()
	if _rostem != null:
		_rostem.visible = false
		_rostem.process_mode = Node.PROCESS_MODE_DISABLED
	if _rostem_scout_zone != null:
		_rostem_scout_zone.available = false
	if _rostem_cave_node == null:
		_rostem_cave_node = _seated_scene_figure("RostemInCave", ROSTEM_SCENE, Vector3(-1.45, trail_y(-58.8), -60.2), -155.0)
	if _cave_hearth_zone != null:
		_cave_hearth_zone.available = false
	if _rostem_cave_zone != null:
		_rostem_cave_zone.available = true
	if _sirin_cave_zone != null:
		_sirin_cave_zone.available = true
	if _gule_cave_zone != null:
		_gule_cave_zone.available = true
	if GameState.carried_azad:
		_lay_azad_by_the_fire()
	if GameState.gave_kelim:
		_cover_azad_with_kelim()
	_refresh_azad_zone()
	AudioManager.set_chapter2_mix(0.88, 0.0, true)
	if instant:
		_entered_cave = true


func _on_sit_with_sirin() -> void:
	hud.hide_interact_prompt()
	avin.play_interaction("kneel_listen", _sirin_cave_node.global_position, true, false)
	if GameState.has_item("tizbi") and not GameState.gave_tizbi:
		# The prayer beads from the shepherds' wall go to the mother who is counting for her son.
		GameState.gave_tizbi = true
		GameState.sat_with_sirin_cave = true
		GameState.remove_item("tizbi")
		AudioManager.play_foley("beads")
		GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		dialogue_box.start_dialogue("sirin_cave_tizbi")
	elif not GameState.sat_with_sirin_cave:
		GameState.sat_with_sirin_cave = true
		dialogue_box.start_dialogue("sirin_cave")
	else:
		dialogue_box.start_dialogue("sirin_cave_repeat")


func _on_sit_with_gule() -> void:
	hud.hide_interact_prompt()
	avin.play_interaction("kneel_listen", GULE_CAVE_POS, true, false)
	if not GameState.visited_gule_cave:
		GameState.visited_gule_cave = true
		dialogue_box.start_dialogue("gule_cave")
	else:
		dialogue_box.start_dialogue("gule_cave_repeat")


## Azad sleeps in the draught from the cave mouth. What Avîn can do for him depends on
## what she brought from home: Dayê's kelîm to cover him, or empty arms to carry him.
func _azad_task() -> String:
	if GameState.has_item("kelim") and not GameState.gave_kelim:
		return "kelim"
	if GameState.prologue_choice == "nothing" and not GameState.carried_azad:
		return "carry"
	return ""


func _refresh_azad_zone() -> void:
	if _azad_zone == null:
		return
	var task: String = _azad_task()
	_azad_zone.available = GameState.cave_fire_lit and task != ""
	_azad_zone.prompt_text = "Carry Azad to the warm stones" if task == "carry" else "Lay Dayê's kelîm over Azad"


func _on_tend_azad() -> void:
	hud.hide_interact_prompt()
	var task: String = _azad_task()
	_azad_zone.available = false
	if task == "kelim":
		avin.play_interaction(
			"pickup_gentle",
			_azad_node.global_position,
			false,
			true,
			func() -> void:
				GameState.gave_kelim = true
				GameState.remove_item("kelim")
				AudioManager.play_foley("cloth")
				_cover_azad_with_kelim(),
			func() -> void:
				GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
				dialogue_box.start_dialogue("azad_kelim")
		)
	elif task == "carry":
		_carry_azad_to_the_fire()


## She lifts him (the screen dims while she carries him over) and lays him by the hearth.
func _carry_azad_to_the_fire() -> void:
	GameState.is_transitioning = true
	avin.play_interaction("pickup_gentle", _azad_node.global_position, true, true)
	if not await _wait_sec(0.7):
		return
	await SceneFader.cover(func() -> void:
		GameState.carried_azad = true
		_lay_azad_by_the_fire()
		avin.release_interaction_hold()
		var at: Vector3 = AZAD_HEARTH_POS + Vector3(0.5, 0.0, 0.6)
		avin.global_position = Vector3(at.x, trail_y(-58.0) + 0.15, at.z)
		avin.visual_root.rotation.y = atan2(-(AZAD_HEARTH_POS.x - at.x), -(AZAD_HEARTH_POS.z - at.z))
		AudioManager.play_foley("cloth"),
		0.6, 0.7)
	avin.play_interaction("kneel_listen", AZAD_HEARTH_POS, true, false)
	GameState.is_transitioning = false
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
	dialogue_box.start_dialogue("azad_carried")


func _lay_azad_by_the_fire() -> void:
	if _azad_node == null:
		return
	_azad_node.global_position = Vector3(AZAD_HEARTH_POS.x, trail_y(-58.0), AZAD_HEARTH_POS.z)
	var visual := _azad_node.get_node_or_null("Visual") as Node3D
	if visual != null:
		visual.rotation_degrees.y = AZAD_HEARTH_FACE
	if _azad_zone != null:
		_azad_zone.global_position = _azad_node.global_position + Vector3(0.3, 0.5, 0.2)


## Dayê's kelîm over the sleeping boy, from his feet to his chest (his head stays out),
## in the kelîm of her bedding, which goes back to the plain blanket.
func _cover_azad_with_kelim() -> void:
	var visual: Node3D = _azad_node.get_node_or_null("Visual") as Node3D if _azad_node != null else null
	if visual == null or visual.has_node("KelimCover"):
		return
	if _daye_mat != null and GameState.prologue_choice == "kelim":
		var t: Transform3D = _daye_mat.transform
		_daye_mat.queue_free()
		_daye_mat = _place_prop(Chapter2SetBuilder.DAYE_SIMPLE_BLANKET_SCENE, Vector3.ZERO)
		_daye_mat.transform = t
		WorldStyle.stylize(_daye_mat)
	var cover := MeshInstance3D.new()
	cover.name = "KelimCover"
	cover.mesh = _kelim_cover_mesh(KELIM_COVER_SIZE.x, KELIM_COVER_SIZE.z, KELIM_COVER_SIZE.y)
	cover.material_override = _material_named(Chapter2SetBuilder.DAYE_BEDDING_SCENE, "Mat_KelimRich")
	# In the rig's facing frame: lying on its side, the body runs from the feet at the
	# origin toward -X, the bent knees toward -Z.
	cover.position = KELIM_COVER_AT
	cover.rotation_degrees.y = KELIM_COVER_YAW
	visual.add_child(cover)


## A cloth `length` x `width` lying over something about `height` tall: flat at the
## edges, rounded over the middle. UVs span the whole kelîm texture.
static func _kelim_cover_mesh(length: float, width: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu: int = 10
	var nv: int = 6
	for i in nu:
		for j in nv:
			for k in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var u: float = float(i + k[0]) / float(nu)
				var v: float = float(j + k[1]) / float(nv)
				var across: float = v * 2.0 - 1.0
				var hump: float = pow(maxf(1.0 - across * across, 0.0), 1.4) * (0.7 + 0.3 * sin(u * PI))
				st.set_uv(Vector2(u, v))
				st.add_vertex(Vector3((u - 0.5) * length, 0.015 + hump * height, across * width * 0.5))
	st.generate_normals()
	return st.commit()


static func _material_named(packed: PackedScene, mat_name: String) -> Material:
	var inst: Node = packed.instantiate()
	var found: Material = _find_material(inst, mat_name)
	inst.free()
	return found


static func _find_material(node: Node, mat_name: String) -> Material:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.get_active_material(i)
			if m != null and m.resource_name == mat_name:
				return m
	for c in node.get_children():
		var m: Material = _find_material(c, mat_name)
		if m != null:
			return m
	return null


func _on_cave_council() -> void:
	hud.hide_interact_prompt()
	avin.play_interaction("kneel_listen", _rostem_cave_node.global_position, true, false)
	dialogue_box.start_dialogue("sikeft_council")


# ---------------------------------------------------------------- the morning of waiting

## The night passes behind a black screen; then it is grey outside, the fire is down to its
## embers, and there is nothing to do but keep them low and look at the path.
func _begin_waiting_morning() -> void:
	GameState.is_transitioning = true
	hud.hide_interact_prompt()
	await SceneFader.cover(func() -> void:
		GameState.cave_morning = true
		_set_cave_morning()
		avin.release_interaction_hold()
		avin.global_position = Vector3(MORNING_SPOT.x, trail_y(-56.0) + 0.15, MORNING_SPOT.z)
		avin.visual_root.rotation.y = 0.0,
		1.6, 2.4)
	if not is_inside_tree():
		return
	GameState.is_transitioning = false
	GameState.set_objective("Keep the embers low, and watch the path with Hêvî.")
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)


func _set_cave_morning() -> void:
	for zone: InteractableZone in [_rostem_cave_zone, _sirin_cave_zone, _gule_cave_zone, _azad_zone]:
		if zone != null:
			zone.available = false
	_morning_embers_zone.available = not _embers_covered
	_morning_hevi_zone.available = not _sat_with_hevi
	avin.set_cold_breath(true)
	if _cave_fire != null:
		_cave_fire.sink_to_embers(1.5)
	if _cave_cira_prop != null:
		_cave_cira_prop.visible = false
	if _cave_tea_prop != null:
		_cave_tea_prop.visible = false
	AudioManager.set_chapter2_mix(0.22, 0.0, true)

	# Fog before sunrise: the light comes up while they wait, but never turns warm.
	if world_env == null or world_env.environment == null:
		return
	var env: Environment = world_env.environment
	env.glow_intensity = 0.2
	# Depth fog, not volumetric: with no light near it that one only turns the drop black.
	env.fog_density = 0.028
	env.volumetric_fog_density = 0.004
	var sky_mat: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
	var dawn: Array[Array] = [
		[env, "ambient_light_color", Color(0.36, 0.40, 0.48), Color(0.52, 0.56, 0.61)],
		[env, "ambient_light_energy", 0.46, 0.62],
		[env, "fog_light_color", Color(0.36, 0.40, 0.47), Color(0.62, 0.66, 0.71)],
		[env, "volumetric_fog_albedo", Color(0.36, 0.40, 0.47), Color(0.60, 0.64, 0.69)],
		[dusk_light, "light_color", Color(0.58, 0.64, 0.75), Color(0.76, 0.80, 0.86)],
		[dusk_light, "light_energy", 0.24, 0.52],
	]
	if sky_mat != null:
		dawn.append([sky_mat, "sky_top_color", Color(0.20, 0.25, 0.33), Color(0.44, 0.49, 0.56)])
		dawn.append([sky_mat, "sky_horizon_color", Color(0.33, 0.38, 0.45), Color(0.62, 0.66, 0.70)])
	var tw := create_tween().set_parallel(true)
	for d in dawn:
		(d[0] as Object).set(d[1], d[2])
		tw.tween_property(d[0], NodePath(String(d[1])), d[3], 40.0)


func _on_cover_embers() -> void:
	hud.hide_interact_prompt()
	avin.play_interaction(
		"tend_fire",
		Vector3(0.0, trail_y(-58.8), -58.8),
		false,
		true,
		func() -> void:
			AudioManager.play_foley("herb")
			if _cave_fire != null:
				_cave_fire.sink_to_embers(0.7),
		func() -> void:
			dialogue_box.start_dialogue("morning_embers")
	)


func _on_sit_with_hevi() -> void:
	hud.hide_interact_prompt()
	avin.play_interaction("sit_beside", avin.global_position + Vector3(0.0, 0.0, 6.0), true, false)
	dialogue_box.start_dialogue("morning_hevi")


func _after_morning_task() -> void:
	if _embers_covered and _sat_with_hevi:
		_shepherd_boy_comes()
	elif _embers_covered:
		GameState.set_objective("Watch the path with Hêvî at the cave mouth.")
	else:
		GameState.set_objective("Cover the embers before they flare up.")


## Someone does come up out of the fog. Seen from inside the cave, past Hêvî's shoulder.
func _shepherd_boy_comes() -> void:
	GameState.is_transitioning = true
	hud.hide_interact_prompt()
	GameState.set_objective("")
	if not await _wait_sec(2.0):
		return
	_shepherd_boy = TrailCompanion.new()
	_shepherd_boy.name = "ShepherdBoy"
	_shepherd_boy.avin = avin
	_shepherd_boy.ground_at = _trail_point
	npcs_root.add_child(_shepherd_boy)
	_shepherd_boy.setup_seeded(VillagerLook.Kind.BOY, SHEPHERD_BOY_SEED, -3.0, false)
	WorldStyle.stylize(_shepherd_boy)
	_shepherd_boy.stand_at(_trail_point(trail_center_x(-42.0), -42.0), 0.0)
	var pts := PackedVector3Array()
	for z: float in [-45.0, -48.0, -51.0, -53.4]:
		pts.append(_trail_point(trail_center_x(z), z))
	pts.append(_trail_point(0.55, -55.2))
	var arrived: Array[bool] = [false]
	_shepherd_boy.walk_path(pts, 1.35, func() -> void:
		arrived[0] = true
		_shepherd_boy.face_toward(Vector3(-0.6, trail_y(-57.0), -57.4)))

	var cave_y: float = trail_y(-58.0)
	avin.face_point(Vector3(0.0, cave_y, -46.0))
	camera_rig.begin_custom_cinematic_pan(Vector3(1.0, cave_y + 1.75, -58.2), Vector3(-0.5, cave_y + 0.45, -50.0), 0.9)
	if not await _wait_sec(3.0):
		return
	hud.show_whisper("Hêvî", "#C0566A", "There! On the path!", 3.0)
	var waited: float = 0.0
	while not arrived[0] and waited < 14.0:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		waited += get_physics_process_delta_time()
	camera_rig.end_cinematic_pan()
	GameState.is_transitioning = false
	avin.face_point(_shepherd_boy.global_position)
	dialogue_box.start_dialogue("shepherd_boy")


func _on_dialogue_line_cue(cue: String) -> void:
	if cue == "boy_inside" and _shepherd_boy != null:
		var back: Vector3 = _trail_point(-0.5, -60.6)
		_shepherd_boy.walk_path(PackedVector3Array([_trail_point(0.95, -57.0), _trail_point(0.85, -59.4), back]), 1.2, func() -> void:
			_shepherd_boy.face_toward(Vector3(-1.45, back.y, -62.0)))
		return
	super._on_dialogue_line_cue(cue)


func _on_dialogue_choice_selected(choice_id: String) -> void:
	if choice_id == "border_pass" or choice_id == "wait_neighbors":
		GameState.chapter2_choice = choice_id
		GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)


func _on_dialogue_finished(node_id: String) -> void:
	avin.release_interaction_hold()
	match node_id:
		"trail_opening":
			_rostem_to_post(false)
			GameState.set_objective("Lead Dayê uphill along the cairns. Press F to cover your lamp.")
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		"help_daye_step", "help_daye_step_tea":
			_help_daye_up_the_step()
		"sikeft_light_hearth":
			GameState.set_objective("Speak with Mam Rostem and Dayê around the cave hearth.")
		"council_border_pass":
			chapter_transition.play_chapter2_ending(GameState.chapter2_choice)
		"council_wait_neighbors":
			_begin_waiting_morning()
		"morning_embers":
			_embers_covered = true
			_after_morning_task()
		"morning_hevi":
			_sat_with_hevi = true
			_after_morning_task()
		"shepherd_boy":
			chapter_transition.play_chapter2_ending(GameState.chapter2_choice)


func _on_continue_to_chapter3() -> void:
	SceneFader.change_scene("res://scenes/chapter3/Chapter3.tscn")


func _on_resume_explore() -> void:
	GameState.set_objective("Chapter II complete. Rest inside the cave, or press I to look at what you carry.")

