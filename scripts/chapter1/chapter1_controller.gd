extends ChapterBase
class_name Chapter1Controller

## Act I — Chapter I: The Ridge
## Explorable high limestone ledge hub beside a rushing mountain stream,
## framed by mist-shrouded mountain ridges.

const DAYE_SCENE: PackedScene = preload("res://assets/models/daye.glb")
const SIRIN_SCENE: PackedScene = preload("res://assets/models/xaltika_sirin.glb")
const ROSTEM_SCENE: PackedScene = preload("res://assets/models/mam_rostem.glb")
const HESEN_SCENE: PackedScene = preload("res://assets/models/bapir_hesen.glb")

@onready var overcast_sun: DirectionalLight3D = $OvercastSun
@onready var npcs_root: Node3D = $NPCsRoot
@onready var interactables_root: Node3D = $InteractablesRoot

var _dying_ember_light: OmniLight3D = null
var _revived_fire: FireEmitter = null
var _caydan_steam: GPUParticles3D = null
var _tea_tray_node: Node3D = null
var _firewood_prop: Node3D = null
var _firewood_zone: InteractableZone = null
var _cehter_prop: Node3D = null
var _cehter_zone: InteractableZone = null
var _tizbi_prop: Node3D = null
var _tizbi_zone: InteractableZone = null
var _stream_zone: InteractableZone = null
var _daye_zone: InteractableZone = null
var _sirin_zone: InteractableZone = null
var _rostem_zone: InteractableZone = null
var _hesen_zone: InteractableZone = null
var _gule_zone: InteractableZone = null
var _daye_animator: HumanoidAnimator = null
var _sirin_animator: HumanoidAnimator = null
var _rostem_animator: HumanoidAnimator = null
var _hesen_animator: HumanoidAnimator = null
var _daye_pos: Vector3 = Vector3.ZERO
var _sirin_pos: Vector3 = Vector3.ZERO
var _rostem_pos: Vector3 = Vector3.ZERO
## The trucks' dust on the valley road below the eastern edge (from the dusk on).
var _valley_dust: Node3D = null
const VALLEY_ROAD_FROM := Vector3(68.0, -28.5, 46.0)
const VALLEY_ROAD_TO := Vector3(72.0, -28.5, -70.0)
var _hesen_pos: Vector3 = Vector3.ZERO
var _gule_pos: Vector3 = Vector3.ZERO
## Çira lamps that stay cold by day and are lit when the dusk falls: {lamp, light}.
var _dusk_lamps: Array[Dictionary] = []
var _sitting_dusk_active: bool = false


func _ready() -> void:
	var is_loading: bool = GameState.has_pending_load()
	if not is_loading:
		GameState.start_chapter1_state()

	var steps: Array[Callable] = Chapter1SetBuilder.build_steps(self)
	steps.append(func() -> void: _build_npcs_and_interactables())
	steps.append(func() -> void: WorldStyle.stylize(self))
	_run_chapter_setup(steps, _finalize_ready.bind(is_loading))


func _finalize_ready(managed_by_fader: bool, is_loading: bool) -> void:
	avin.set_carrying_kelim(false)
	avin.set_cold_breath(true)
	_connect_common_signals()
	dialogue_box.node_started.connect(_on_dialogue_node_started)
	dialogue_box.dialogue_finished.connect(_on_dialogue_finished)
	dialogue_box.choice_selected.connect(_on_dialogue_choice_selected)
	chapter_transition.opening_card_finished.connect(_on_opening_card_finished)
	chapter_transition.continue_requested.connect(_on_continue_to_chapter2)
	chapter_transition.resume_explore_requested.connect(_on_resume_explore)

	AudioManager.start_chapter1_ambience()

	if is_loading:
		var saved: Dictionary = GameState.consume_pending_load()
		_restore_loaded_state(saved)
	else:
		avin.global_position = Vector3(-0.6, ridge_y(-0.6, 8.2) + 0.15, 8.2)
		AudioManager.set_chapter1_mix(0.08, 0.75)
		if not managed_by_fader:
			chapter_transition.play_opening_card("Chapter I", "The Ridge", "The ledge above the valley, next morning")
	camera_rig.set_target(avin)


func _restore_loaded_state(saved: Dictionary) -> void:
	_restore_player_transform(
		saved,
		Vector3(-0.6, ridge_y(-0.6, 8.2) + 0.15, 8.2),
		func(x: float, z: float) -> float: return ridge_y(x, z)
	)

	if GameState.has_wood or GameState.fire_restored:
		if _firewood_prop != null:
			_firewood_prop.visible = false
		if _firewood_zone != null:
			_firewood_zone.available = false
	if GameState.has_thyme or GameState.has_tea:
		if _cehter_prop != null:
			_cehter_prop.visible = false
		if _cehter_zone != null:
			_cehter_zone.available = false
	if GameState.has_tizbi:
		if _tizbi_prop != null:
			_tizbi_prop.visible = false
		if _tizbi_zone != null:
			_tizbi_zone.available = false
	if GameState.has_water and _stream_zone != null:
		_stream_zone.available = false
	if GameState.fire_restored:
		_ignite_campfire()
	else:
		AudioManager.set_chapter1_mix(0.08, 0.75)
	if GameState.daye_fed and not GameState.ridge_dusk_alert:
		# Saved during the bread / Father talk, before it ended: the dusk has fallen meanwhile.
		GameState.ridge_dusk_alert = true
		GameState.current_objective = "Join Mam Rostem at the eastern cliff edge before dusk."
	if GameState.ridge_dusk_alert:
		_shift_to_dusk_atmosphere(true)

	_restore_objective("Speak with Dayê under the makeshift shelter.")


## Stepped Zagros limestone ridge height profile with a wide carved western river gorge
## and a walkable elevated West Terrace across the stepping-stone river ford.
static func ridge_y(x: float, z: float) -> float:
	# Elevated northern beru oak terrace (east side)
	var north_rise: float = clampf((-z - 5.0) / 10.5, 0.0, 1.0) * 1.55
	# Wide carved alpine river gorge centered along x = -12.6
	var dx_river: float = absf(x - (-12.6))
	var river_cut: float = 0.0
	if dx_river < 4.4:
		var t: float = 1.0 - (dx_river / 4.4)
		river_cut = -1.25 * (t * t * (3.0 - 2.0 * t))
	# Gentle scenic west-bank mossy limestone terrace beyond x < -16.4
	var west_terrace: float = 0.0
	if x < -16.4:
		west_terrace = clampf((-16.4 - x) / 6.8, 0.0, 1.0) * 0.65
	return north_rise * (0.45 if x < -15.5 else 1.0) + river_cut + west_terrace


## Dusk: Dayê's lamp and the hearth lamp are lit for the climb ahead.
func _light_dusk_lamps(instant: bool, fade_dur: float = 3.2) -> void:
	for entry in _dusk_lamps:
		var lamp: Node3D = entry["lamp"]
		var lt: OmniLight3D = entry["light"]
		_show_surfaces_with_material(lamp, "Mat_LampFlame")
		lt.visible = true
		if not instant:
			var target: float = lt.light_energy
			lt.light_energy = 0.0
			create_tween().tween_property(lt, "light_energy", target, fade_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Makes every surface using the named material invisible (alpha-scissor discard, so
## it stays in the opaque pass).
func _hide_surfaces_with_material(root_node: Node, material_name: String) -> void:
	var hidden := StandardMaterial3D.new()
	hidden.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	hidden.alpha_scissor_threshold = 0.5
	hidden.albedo_color = Color(0, 0, 0, 0)
	for n in root_node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat != null and mat.resource_name == material_name:
				mi.set_surface_override_material(i, hidden)


## Undoes _hide_surfaces_with_material: the named surfaces show their own material again.
func _show_surfaces_with_material(root_node: Node, material_name: String) -> void:
	for n in root_node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat != null and mat.resource_name == material_name:
				mi.set_surface_override_material(i, null)


func _build_npcs_and_interactables() -> void:
	# 1. Daye seated cross-legged under the shelter
	_daye_pos = Vector3(-5.2, ridge_y(-5.2, 3.6), 3.6)
	var daye := DAYE_SCENE.instantiate() as Node3D
	daye.name = "Daye"
	daye.position = _daye_pos
	daye.rotation_degrees.y = -132.0
	npcs_root.add_child(daye)
	StrandedVillager.pose_model_static(daye, StrandedVillager.Pose.SIT_CROSS)
	daye.add_child(OrganicFX.make_cold_breath(Vector3(0.0, 0.92, -0.22)))
	_daye_animator = _attach_npc_animator(daye, "daye", true)
	_daye_zone = _add_interact_zone("DayeZone", _daye_pos + Vector3(0.9, 0.9, -0.5), 1.0, "Speak with Dayê", false, _on_interact_daye)

	# 2. Xaltika Sirin by the campfire ring & caydan
	_sirin_pos = Vector3(3.0, ridge_y(3.0, 1.4), 1.4)
	var sirin := SIRIN_SCENE.instantiate() as Node3D
	sirin.name = "XaltikaSirin"
	sirin.position = _sirin_pos
	sirin.rotation_degrees.y = 48.0
	npcs_root.add_child(sirin)
	sirin.add_child(OrganicFX.make_cold_breath(Vector3(0.0, 1.38, -0.20)))
	_sirin_animator = _attach_npc_animator(sirin, "sirin")
	_sirin_zone = _add_interact_zone("SirinZone", Vector3(2.25, ridge_y(2.25, 1.9) + 0.9, 1.9), 1.45, "Speak with Xaltîka Şîrîn", false, _on_interact_sirin)

	# 3. Mam Rostem standing watch at the eastern cliff edge overlooking the valley road & distant smoke
	_rostem_pos = Vector3(11.6, ridge_y(11.6, -1.6), -1.6)
	var rostem := ROSTEM_SCENE.instantiate() as Node3D
	rostem.name = "MamRostem"
	rostem.position = _rostem_pos
	rostem.rotation_degrees.y = -92.0
	npcs_root.add_child(rostem)
	var staff := VillagerLook.make_stick(1.38)
	staff.position = Vector3(0.32, 0.69, -0.22)
	staff.rotation_degrees = Vector3(-4.0, 0.0, 4.0)
	rostem.add_child(staff)
	rostem.add_child(OrganicFX.make_cold_breath(Vector3(0.0, 1.48, -0.20)))
	_rostem_animator = _attach_npc_animator(rostem, "rostem")
	_rostem_zone = _add_interact_zone("RostemZone", _rostem_pos + Vector3(-0.8, 0.9, 0.0), 1.0, "Speak with Mam Rostem", false, _on_interact_rostem)

	# 4. Bapîr Hesen seated beneath the neighboring refugee tarp shelter (dengbêj storyteller)
	_hesen_pos = Vector3(6.95, ridge_y(6.95, -7.25), -7.25)
	var hesen := HESEN_SCENE.instantiate() as Node3D
	hesen.name = "BapirHesen"
	hesen.position = _hesen_pos
	hesen.rotation_degrees.y = 148.0
	npcs_root.add_child(hesen)
	StrandedVillager.pose_model_static(hesen, StrandedVillager.Pose.SIT_CROSS)
	hesen.add_child(OrganicFX.make_cold_breath(Vector3(0.0, 0.92, -0.22)))
	# "I heard you humming under the tarp": his lawik, heard only near him.
	hesen.add_child(AudioManager.make_spatial_loop("hum", -9.0, 11.0))
	_hesen_animator = _attach_npc_animator(hesen, "hesen", true)
	# Subtle pale overcast mist wisps drifting along the eastern & southern cliff rims.
	var east_mist: GPUParticles3D = OrganicFX.make_cliff_mist(2.4, 8.5)
	east_mist.position = Vector3(14.8, ridge_y(13.0, -1.5) - 0.4, -1.5)
	env_root.add_child(east_mist)
	var south_mist: GPUParticles3D = OrganicFX.make_cliff_mist(9.0, 2.2)
	south_mist.position = Vector3(1.5, ridge_y(1.5, 11.5) - 0.5, 12.6)
	env_root.add_child(south_mist)
	_hesen_zone = _add_interact_zone("HesenZone", _hesen_pos + Vector3(-0.6, 0.9, 0.9), 1.05, "Speak with Bapîr Hesen", false, _on_interact_hesen)

	# 4b. Dapîr Gulê and her grandchildren, whom Avîn walked out of the burning alley. Their
	# mother was not at the shepherds' huts; they sit against the old stone ruin near where
	# Avîn wakes, Hêvî standing and watching the slope for a red scarf.
	_gule_pos = Vector3(5.95, ridge_y(5.95, 7.45), 7.45)
	var family := GuleFamily.new()
	family.name = "GuleFamily"
	family.cold_breath = true
	family.members = [
		{"who": "gule", "pose": StrandedVillager.Pose.SIT_WALL, "at": _gule_pos, "face": 40.0},
		{"who": "azad", "pose": StrandedVillager.Pose.SIT_WALL, "at": Vector3(5.35, ridge_y(5.35, 7.95), 7.95), "face": 48.0},
		{"who": "hevi", "pose": "stand", "at": Vector3(6.3, ridge_y(6.3, 6.3), 6.3), "face": -45.0},
	]
	npcs_root.add_child(family)
	_gule_zone = _add_interact_zone("GuleZone", _gule_pos + Vector3(-0.7, 0.9, -0.6), 1.0, "Speak with Dapîr Gulê", false, _on_interact_gule)

	# 5. Dry beru oak firewood bundle
	var wood_pos := Vector3(0.8, ridge_y(0.8, -11.4), -11.4)
	_firewood_zone = _add_interact_zone("FirewoodZone", wood_pos + Vector3(0.0, 0.6, 0.0), 0.85, "Gather dry oak firewood", true, _on_gather_firewood)

	# 6. Optional wide rushing mountain river bank interaction
	var stream_pos := Vector3(-8.2, ridge_y(-8.2, -6.5), -6.5)
	_stream_zone = _add_interact_zone("StreamZone", stream_pos + Vector3(0.0, 0.7, 0.0), 1.05, "Kneel by the mountain river", true, _on_interact_stream)

	# 7. West Bank Terrace: Wild Zagros mountain thyme (cehter) for mountain tea
	var cehter_pos := Vector3(-20.2, ridge_y(-20.2, 4.4), 4.4)
	_cehter_zone = _add_interact_zone("CehterZone", cehter_pos + Vector3(0.0, 0.6, 0.0), 0.85, "Gather wild thyme", true, _on_gather_cehter)

	# 8. West Bank Terrace: Shepherd's olive-wood prayer beads (tizbî) in the mossy stone ruin
	var tizbi_pos := Vector3(-20.15, ridge_y(-20.15, -4.85), -4.85)
	_tizbi_zone = _add_interact_zone("TizbiZone", tizbi_pos + Vector3(0.0, 0.6, 0.0), 0.85, "Examine the weathered prayer beads (tizbî)", true, _on_find_tizbi)


func _process(delta: float) -> void:
	_env_time += delta
	if _dying_ember_light != null and _dying_ember_light.visible:
		_dying_ember_light.light_energy = 0.65 + 0.25 * sin(_env_time * 4.5)
	_update_npc_idles(delta)
	_update_foliage_sway(_env_time, 1.35, 0.65, 0.022)


func _on_opening_card_finished() -> void:
	dialogue_box.start_dialogue("ridge_opening")


func _on_interact_daye() -> void:
	hud.hide_interact_prompt()
	if _daye_animator != null:
		_daye_animator.trigger_npc_acknowledge(1.4)

	if not GameState.talked_to_daye:
		GameState.talked_to_daye = true
		avin.play_interaction("kneel_listen", _daye_pos, true, false)
		match GameState.prologue_choice:
			"kelim":
				dialogue_box.start_dialogue("daye_first_kelim")
			"photograph":
				dialogue_box.start_dialogue("daye_first_photograph")
			_:
				dialogue_box.start_dialogue("daye_first_nothing")
	elif GameState.has_bread and not GameState.daye_fed:
		GameState.daye_fed = true
		avin.play_interaction("offer_warmth", _daye_pos, true, false)
		if GameState.has_tea:
			dialogue_box.start_dialogue("daye_bring_bread_and_tea")
		elif GameState.has_water:
			dialogue_box.start_dialogue("daye_bring_bread_and_water")
		else:
			dialogue_box.start_dialogue("daye_bring_bread")
	elif GameState.daye_fed:
		avin.play_interaction("kneel_listen", _daye_pos, true, false)
		dialogue_box.start_dialogue("daye_after_fed")
	else:
		avin.play_interaction("kneel_listen", _daye_pos, true, false)
		dialogue_box.start_dialogue("daye_waiting")


func _on_interact_sirin() -> void:
	hud.hide_interact_prompt()
	if _sirin_animator != null:
		_sirin_animator.trigger_npc_acknowledge(1.4)

	if GameState.fire_restored:
		if GameState.has_thyme and not GameState.has_tea:
			var fire_ring_pos := Vector3(1.8, ridge_y(1.8, 2.2), 2.2)
			avin.play_interaction(
				"offer_warmth",
				fire_ring_pos,
				false,
				true,
				func() -> void:
					GameState.has_thyme = false
					GameState.remove_item("cehter_thyme")
					GameState.has_tea = true
					GameState.add_item("mountain_tea")
					AudioManager.play_foley("glass")
					GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true),
				func() -> void:
					dialogue_box.start_dialogue("sirin_brew_mountain_tea")
			)
			return
		avin.play_interaction("greet_talk", _sirin_pos, false, false)
		if GameState.has_tea:
			dialogue_box.start_dialogue("sirin_after_all")
		else:
			dialogue_box.start_dialogue("sirin_after_bread")
		return
	if GameState.has_wood:
		var fire_ring_pos := Vector3(1.8, ridge_y(1.8, 2.2), 2.2)
		var also_brew_tea: bool = GameState.has_thyme
		avin.play_interaction(
			"tend_fire",
			fire_ring_pos,
			false,
			true,
			func() -> void:
				_ignite_campfire()
				GameState.fire_restored = true
				GameState.has_wood = false
				GameState.remove_item("firewood")
				GameState.has_bread = true
				GameState.add_item("nane_tiri")
				if also_brew_tea:
					GameState.has_thyme = false
					GameState.remove_item("cehter_thyme")
					GameState.has_tea = true
					GameState.add_item("mountain_tea")
				AudioManager.play_foley("fire")
				GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true),
			func() -> void:
				if also_brew_tea:
					dialogue_box.start_dialogue("sirin_fire_and_tea")
				else:
					dialogue_box.start_dialogue("sirin_fire_restored")
		)
		return
	avin.play_interaction("greet_talk", _sirin_pos, false, false)
	if not GameState.talked_to_sirin:
		GameState.talked_to_sirin = true
		dialogue_box.start_dialogue("sirin_need_wood")
	else:
		dialogue_box.start_dialogue("sirin_waiting_wood")


func _on_interact_rostem() -> void:
	if _sitting_dusk_active:
		_sitting_dusk_active = false
		GameState.is_transitioning = false
		camera_rig.end_cinematic_pan()
		avin.release_interaction_hold()
	hud.hide_interact_prompt()
	if _rostem_animator != null:
		_rostem_animator.trigger_npc_acknowledge(1.3)
	avin.play_interaction("greet_talk", _rostem_pos, false, false)
	if GameState.ridge_dusk_alert and not GameState.chapter1_completed:
		_start_valley_dust()
		dialogue_box.start_dialogue("mam_rostem_dusk_warning")
	elif not GameState.talked_to_rostem:
		GameState.talked_to_rostem = true
		dialogue_box.start_dialogue("mam_rostem_first")
	else:
		dialogue_box.start_dialogue("mam_rostem_repeat")


func _on_interact_hesen() -> void:
	hud.hide_interact_prompt()
	if _hesen_animator != null:
		_hesen_animator.trigger_npc_acknowledge(1.4)
	if (GameState.has_tea or GameState.has_bread) and not GameState.shared_with_hesen:
		GameState.shared_with_hesen = true
		GameState.talked_to_hesen = true
		avin.play_interaction("offer_warmth", _hesen_pos, true, false)
		AudioManager.play_foley("cloth")
		GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		dialogue_box.start_dialogue("bapir_hesen_share")
	elif not GameState.talked_to_hesen:
		GameState.talked_to_hesen = true
		avin.play_interaction("kneel_listen", _hesen_pos, true, false)
		dialogue_box.start_dialogue("bapir_hesen_first")
	else:
		avin.play_interaction("kneel_listen", _hesen_pos, true, false)
		dialogue_box.start_dialogue("bapir_hesen_repeat")


func _on_interact_gule() -> void:
	hud.hide_interact_prompt()
	avin.play_interaction("kneel_listen", _gule_pos, true, false)
	if not GameState.talked_to_gule:
		GameState.talked_to_gule = true
		dialogue_box.start_dialogue("gule_ridge_first")
	else:
		dialogue_box.start_dialogue("gule_ridge_repeat")


func _on_gather_cehter() -> void:
	hud.hide_interact_prompt()
	var cehter_pos := Vector3(-20.2, ridge_y(-20.2, 4.4), 4.4)
	avin.play_interaction(
		"pickup_gentle",
		cehter_pos,
		false,
		true,
		func() -> void:
			GameState.has_thyme = true
			GameState.add_item("cehter_thyme")
			AudioManager.play_foley("herb")
			if _cehter_prop != null:
				_cehter_prop.visible = false
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true),
		func() -> void:
			dialogue_box.start_dialogue("gather_cehter")
	)


func _on_find_tizbi() -> void:
	hud.hide_interact_prompt()
	var tizbi_pos := Vector3(-20.15, ridge_y(-20.15, -4.85), -4.85)
	avin.play_interaction(
		"pickup_gentle",
		tizbi_pos,
		false,
		true,
		func() -> void:
			GameState.has_tizbi = true
			GameState.add_item("tizbi")
			AudioManager.play_foley("beads")
			if _tizbi_prop != null:
				_tizbi_prop.visible = false
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true),
		func() -> void:
			dialogue_box.start_dialogue("find_tizbi")
	)


func _on_gather_firewood() -> void:
	hud.hide_interact_prompt()
	var wood_pos := Vector3(0.8, ridge_y(0.8, -11.4), -11.4)
	avin.play_interaction(
		"pickup_heavy",
		wood_pos,
		false,
		true,
		func() -> void:
			GameState.has_wood = true
			GameState.add_item("firewood")
			AudioManager.play_foley("wood")
			if _firewood_prop != null:
				_firewood_prop.visible = false
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true),
		func() -> void:
			dialogue_box.start_dialogue("gather_wood")
	)


func _on_interact_stream() -> void:
	hud.hide_interact_prompt()
	var river_look := Vector3(-12.2, ridge_y(-12.2, -6.5), -6.5)
	avin.play_interaction(
		"kneel_water",
		river_look,
		true,
		true,
		func() -> void:
			_spawn_water_splash_burst(avin.global_position + Vector3(-0.55, 0.35, 0.0))
			GameState.has_water = true
			GameState.add_item("cold_water")
			AudioManager.play_foley("water")
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
			dialogue_box.start_dialogue("stream_kneel")
	)


func _spawn_water_splash_burst(world_pos: Vector3) -> void:
	var burst := GPUParticles3D.new()
	burst.position = world_pos
	burst.one_shot = true
	burst.explosiveness = 0.82
	burst.amount = 18
	burst.lifetime = 0.85
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pmat.emission_sphere_radius = 0.22
	pmat.direction = Vector3(0.15, 1.0, 0.0)
	pmat.spread = 48.0
	pmat.initial_velocity_min = 0.9
	pmat.initial_velocity_max = 1.9
	pmat.gravity = Vector3(0.0, -3.4, 0.0)
	pmat.scale_min = 0.03
	pmat.scale_max = 0.065
	burst.process_material = pmat

	var drop := BoxMesh.new()
	drop.size = Vector3(0.9, 0.9, 0.9)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.86, 0.96, 1.0, 0.88)
	dmat.emission_enabled = true
	dmat.emission = Color(0.75, 0.92, 1.0)
	dmat.emission_energy_multiplier = 0.5
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop.material = dmat
	burst.draw_pass_1 = drop
	env_root.add_child(burst)
	burst.emitting = true
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if is_instance_valid(burst):
			burst.queue_free()
	)


func _ignite_campfire() -> void:
	if _dying_ember_light != null:
		_dying_ember_light.visible = false
	if _revived_fire != null:
		_revived_fire.visible = true
		_revived_fire.set_process(true)
		_revived_fire.add_sound(-5.0, 22.0)
	if _caydan_steam != null:
		_caydan_steam.emitting = true
	if _tea_tray_node != null:
		_tea_tray_node.visible = true
	AudioManager.set_chapter1_mix(0.85, 0.72)


var _dusk_tween: Tween = null


func _shift_to_dusk_atmosphere(instant: bool = false, duration: float = 10.5, with_lamps: bool = true) -> void:
	# The grey day sinks slowly into a cold blue dusk; the campfire and
	# the two lamps lit for the climb become the only warm light on the ridge.
	if _dusk_tween != null and _dusk_tween.is_valid():
		_dusk_tween.kill()
	if with_lamps:
		_light_dusk_lamps(instant)
	if world_env == null or world_env.environment == null:
		return
	var env: Environment = world_env.environment
	var target_amb := Color(0.40, 0.45, 0.56, 1.0)
	var target_fog := Color(0.36, 0.41, 0.50, 1.0)
	var target_sun := Color(0.62, 0.64, 0.74, 1.0)
	var target_sky_top := Color(0.14, 0.19, 0.28, 1.0)
	var target_sky_hor := Color(0.28, 0.34, 0.44, 1.0)
	const AMB_E: float = 0.46
	const SUN_E: float = 0.26
	var sky_mat: ProceduralSkyMaterial = null
	if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
		sky_mat = env.sky.sky_material as ProceduralSkyMaterial
	if instant:
		env.ambient_light_color = target_amb
		env.ambient_light_energy = AMB_E
		env.fog_light_color = target_fog
		if sky_mat != null:
			sky_mat.sky_top_color = target_sky_top
			sky_mat.sky_horizon_color = target_sky_hor
		if overcast_sun != null:
			overcast_sun.light_color = target_sun
			overcast_sun.light_energy = SUN_E
		return
	var tw := create_tween().set_parallel(true)
	_dusk_tween = tw
	tw.tween_property(env, "ambient_light_color", target_amb, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(env, "ambient_light_energy", AMB_E, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(env, "fog_light_color", target_fog, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if sky_mat != null:
		tw.tween_property(sky_mat, "sky_top_color", target_sky_top, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(sky_mat, "sky_horizon_color", target_sky_hor, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if overcast_sun != null:
		tw.tween_property(overcast_sun, "light_color", target_sun, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(overcast_sun, "light_energy", SUN_E, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Right after Dayê asks Avîn to sit beside her, Avîn settles onto the ground next to her
## under the tarp before the quiet conversation about Father begins.
func _on_dialogue_node_started(node_id: String) -> void:
	if node_id == "daye_father":
		_sit_beside_daye()


func _sit_beside_daye() -> void:
	var sit_spot := Vector3(-4.55, ridge_y(-4.55, 2.95), 2.95)
	var look_out := Vector3(0.8, ridge_y(0.8, 2.4), 2.4)
	var start_pos: Vector3 = avin.global_position
	var tw := create_tween()
	tw.tween_method(func(u: float) -> void:
		if is_instance_valid(avin):
			var p: Vector3 = start_pos.lerp(sit_spot, u)
			p.y = ridge_y(p.x, p.z)
			avin.global_position = p
	, 0.0, 1.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	avin.play_interaction("sit_beside", look_out, true, false)


## Quiet interlude after sharing warm bread: Avîn stays seated beside Dayê under the tarp
## and falls asleep: the grey day starts to go, the screen closes like her eyes, and when
## it opens it is dusk and the lamps are lit. Dayê has sat there all the while.
## Only after that does Mam Rostem call out from the eastern cliff edge.
func _play_sit_into_dusk_sequence() -> void:
	_sitting_dusk_active = true
	GameState.is_transitioning = true
	hud.hide_interact_prompt()

	# Gently hold a quiet framing of Avîn and Dayê seated together with the campfire & ridge beyond.
	camera_rig.begin_custom_cinematic_pan(
		Vector3(0.8, ridge_y(0.8, 8.6) + 6.8, 9.8),
		Vector3(-2.6, ridge_y(-2.6, 3.0) + 0.85, 3.0),
		0.68
	)
	_shift_to_dusk_atmosphere(false, 11.0, false)

	if not await _wait_sec(3.2):
		return
	if not _sitting_dusk_active:
		return
	await SceneFader.cover(func() -> void: _shift_to_dusk_atmosphere(true), 1.5, 2.2)
	if not is_inside_tree() or not _sitting_dusk_active:
		return
	hud.show_whisper("Dayê", "#9A4854", "You slept. I let you.", 3.6)
	if not await _wait_sec(5.0):
		return
	if not _sitting_dusk_active:
		return
	hud.show_whisper("Mam Rostem", "#8E9683", "Avîn! Come to the edge when you can. There's dust on the valley road.", 6.5)
	_start_valley_dust()
	GameState.set_objective("Join Mam Rostem at the eastern cliff edge before dusk.")

	if not await _wait_sec(1.5):
		return
	if not _sitting_dusk_active:
		return
	_sitting_dusk_active = false
	avin.release_interaction_hold()
	camera_rig.end_cinematic_pan()
	GameState.is_transitioning = false
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)


## What Avîn answers Dayê about Father comes back on the trail (cairn_memory).
func _on_dialogue_choice_selected(choice_id: String) -> void:
	match choice_id:
		"father_hope":
			GameState.father_answer = "hope"
		"father_silence":
			GameState.father_answer = "silence"


func _on_dialogue_finished(node_id: String) -> void:
	if node_id not in ["daye_father_hope", "daye_father_silence"]:
		avin.release_interaction_hold()
	match node_id:
		"ridge_opening":
			GameState.set_objective("Speak with Dayê under the makeshift shelter.")
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		"daye_first_kelim", "daye_first_photograph", "daye_first_nothing":
			if GameState.has_wood:
				GameState.set_objective("Bring the dry firewood to Xaltîka Şîrîn at the campfire.")
			else:
				GameState.set_objective("Speak with Xaltîka Şîrîn beside the campfire and çaydan.")
		"sirin_need_wood":
			GameState.set_objective("Gather dry oak under the trees to the north. Wild thyme grows across the stepping stones.")
		"gather_wood":
			GameState.set_objective("Return the dry firewood to Xaltîka Şîrîn at the campfire.")
		"sirin_fire_restored", "sirin_fire_and_tea":
			GameState.set_objective("Bring the warm bread to Dayê when you're ready, or speak with the others first.")
		"sirin_brew_mountain_tea":
			if not GameState.daye_fed:
				GameState.set_objective("Bring the warm bread and tea back to Dayê.")
			elif not GameState.shared_with_hesen:
				GameState.set_objective("Take a glass of tea to Bapîr Hesen, or join Mam Rostem at the edge.")
		"daye_father_hope", "daye_father_silence":
			if not GameState.ridge_dusk_alert:
				GameState.ridge_dusk_alert = true
				_play_sit_into_dusk_sequence()
			else:
				avin.release_interaction_hold()
		"mam_rostem_dusk_group_reply", "mam_rostem_dusk_daye_reply":
			chapter_transition.play_chapter1_ending()


## The dust crawls along the valley road for a minute and a half, then holds near the bend.
func _start_valley_dust() -> void:
	if _valley_dust == null:
		_valley_dust = Chapter1SetBuilder.make_valley_dust(self)
		var tw := create_tween()
		tw.tween_property(_valley_dust, "position", VALLEY_ROAD_TO, 95.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _on_continue_to_chapter2() -> void:
	SceneFader.change_scene("res://scenes/chapter2/Chapter2.tscn")


func _on_resume_explore() -> void:
	camera_rig.end_cinematic_pan()
	GameState.set_objective("Chapter I complete. Explore the ridge, or press I to look at what you carry.")

