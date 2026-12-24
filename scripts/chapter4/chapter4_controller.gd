extends ChapterBase
class_name Chapter4Controller

## Chapter IV: The Border Valley (Late Summer 1988)
## Below the Derbend pass, the family arrives at a barbed-wire border checkpoint and
## temporary tent yard. There are no caricatured villains here — only clipped procedure,
## the word "guests", lists without the missing names, quiet solidarity across the wire,
## and word of the September "general amnesty".

const DAYE_SCENE: PackedScene = preload("res://assets/models/daye.glb")
const SIRIN_SCENE: PackedScene = preload("res://assets/models/xaltika_sirin.glb")
const ROSTEM_SCENE: PackedScene = preload("res://assets/models/mam_rostem.glb")
const HESEN_SCENE: PackedScene = preload("res://assets/models/bapir_hesen.glb")

const GUARD_POS := Vector3(-1.85, 0.0, -1.35)
const SENTRY_POS := Vector3(1.45, 0.0, -1.55)
const NAZDAR_POS := Vector3(16.75, 0.0, -17.5)
const LIST_POS := Vector3(-6.2, 0.0, -7.8)
const ROSTEM_CAMP_POS := Vector3(-0.75, 0.0, -34.6)
const DAYE_CAMP_POS := Vector3(0.75, 0.0, -34.4)
const SIRIN_CAMP_POS := Vector3(-1.6, 0.0, -19.2)
const GULE_CAMP_POS := Vector3(-5.7, 0.0, -24.4)
const HEVI_CAMP_POS := Vector3(-4.8, 0.0, -24.0)
const AZAD_CAMP_POS := Vector3(-5.1, 0.0, -24.9)
const HESEN_CAMP_POS := Vector3(5.8, 0.0, -27.2)

@onready var npcs_root: Node3D = $NPCsRoot
@onready var interactables_root: Node3D = $InteractablesRoot

var _barrier_hinge: Node3D = null
var _queue_rope: Node3D = null
var _gate_blocker: StaticBody3D = null
var _bread_bundle_node: Node3D = null

var _checkpoint_zone: InteractableZone = null
var _list_zone: InteractableZone = null
var _nazdar_zone: InteractableZone = null
var _sirin_zone: InteractableZone = null
var _gule_zone: InteractableZone = null
var _hesen_zone: InteractableZone = null
var _amnesty_zone: InteractableZone = null

var _group: Array[TrailCompanion] = []
var _daye: TrailCompanion = null
var _sirin: TrailCompanion = null
var _rostem: TrailCompanion = null
var _hesen: TrailCompanion = null
var _gule: TrailCompanion = null
var _hevi: TrailCompanion = null
var _azad: TrailCompanion = null
var _guard: TrailCompanion = null
var _sentry: TrailCompanion = null
var _nazdar: TrailCompanion = null


func _ready() -> void:
	var is_loading: bool = GameState.has_pending_load()
	if not is_loading:
		GameState.start_chapter4_state()

	var steps: Array[Callable] = Chapter4SetBuilder.build_steps(self)
	steps.append(func() -> void:
		_build_cast_and_interactables())
	steps.append(func() -> void: WorldStyle.stylize(self))
	_run_chapter_setup(steps, _finalize_ready.bind(is_loading))


func _finalize_ready(managed_by_fader: bool, is_loading: bool) -> void:
	avin.set_carrying_kelim(false)
	avin.set_holding_cira(false)
	avin.set_crouched(false, true)
	avin.set_cold_breath(false)
	_connect_common_signals()
	dialogue_box.choice_selected.connect(_on_dialogue_choice_selected)
	dialogue_box.dialogue_finished.connect(_on_dialogue_finished)
	chapter_transition.opening_card_finished.connect(_on_opening_card_finished)
	chapter_transition.resume_explore_requested.connect(_on_resume_explore)

	AudioManager.start_chapter4_ambience()

	if is_loading:
		var saved: Dictionary = GameState.consume_pending_load()
		_restore_loaded_state(saved)
	else:
		avin.global_position = Vector3(0.0, valley_y(0.0, 11.2) + 0.15, 11.2)
		avin.visual_root.rotation.y = 0.0
		if not managed_by_fader:
			chapter_transition.play_opening_card("Chapter IV", "The Border Valley", "The other side of the pass, late summer 1988")
	camera_rig.set_target(avin)


static func valley_y(x: float, z: float) -> float:
	# Gentle rise south behind the checkpoint suggesting the foot of the Derbend slope.
	var base: float = 0.0
	if z > 12.0:
		base = (z - 12.0) * 0.095
	var wave: float = sin(x * 0.11 + z * 0.09) * 0.045 * clampf((absf(x) - 10.0) / 14.0, 0.0, 1.0)
	return base + wave


func _valley_point(x: float, z: float) -> Vector3:
	if _ground != null and _ground.contains(x, z):
		return Vector3(x, _ground.height(x, z), z)
	return Vector3(x, valley_y(x, z), z)


func _restore_loaded_state(saved: Dictionary) -> void:
	_restore_player_transform(
		saved,
		Vector3(0.0, valley_y(0.0, 11.2) + 0.15, 11.2),
		func(x: float, z: float) -> float: return valley_y(x, z)
	)
	if GameState.border_cleared:
		_set_gate_open(true, true)
		_place_group_in_camp()
	else:
		_place_group_at_gate()
	if GameState.got_border_bread and _bread_bundle_node != null:
		_bread_bundle_node.visible = false
	_refresh_zone_availability()
	_restore_objective(_next_objective())


func _next_objective() -> String:
	if not GameState.border_cleared:
		return "Step up to the border barrier and wait to be counted."
	if not GameState.checked_name_list:
		return "Read the pinned sheets on the board near the checkpoint, or speak with the family inside the yard."
	return "Speak with Mam Rostem and Dayê by the far fence."


func _spawn_member_scene(
	mname: String,
	packed: PackedScene,
	body_scale: float,
	stoop_deg: float
) -> TrailCompanion:
	var c := TrailCompanion.new()
	c.name = mname
	c.avin = avin
	c.ground_at = _valley_point
	npcs_root.add_child(c)
	c.setup_scene(packed, body_scale, stoop_deg, false)
	c.set_crouched(false, true)
	_group.append(c)
	return c


func _spawn_member(
	mname: String,
	kind: VillagerLook.Kind,
	colors: Dictionary,
	body_scale: float,
	stoop_deg: float,
	in_group: bool = true
) -> TrailCompanion:
	var c := TrailCompanion.new()
	c.name = mname
	c.avin = avin
	c.ground_at = _valley_point
	npcs_root.add_child(c)
	c.setup(kind, colors, body_scale, stoop_deg, false)
	c.set_crouched(false, true)
	if in_group:
		_group.append(c)
	return c


func _attach_soldier_gear(soldier: TrailCompanion, is_officer: bool) -> void:
	var skel: Skeleton3D = VillagerLook.find_skeleton(soldier)
	if skel == null:
		return
	var cap_mat := StandardMaterial3D.new()
	cap_mat.resource_name = "Mat_ClothCap"
	cap_mat.albedo_color = Color("#3F4636" if is_officer else "#48503F")
	cap_mat.roughness = 0.90
	var visor_mat := StandardMaterial3D.new()
	visor_mat.resource_name = "Mat_LeatherVisor"
	visor_mat.albedo_color = Color("#242320")
	visor_mat.roughness = 0.65

	if skel.find_bone("VeilTail") >= 0:
		# Tuck away the villager rig's hanging cemedanî tail so guards read cleanly in uniform.
		skel.set_bone_pose_scale(skel.find_bone("VeilTail"), Vector3(0.005, 0.005, 0.005))

	if skel.find_bone("HeadPivot") >= 0:
		var att := BoneAttachment3D.new()
		att.bone_name = "HeadPivot"
		skel.add_child(att)
		var crown := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.132 if is_officer else 0.122
		cm.bottom_radius = 0.114
		cm.height = 0.082
		cm.radial_segments = 10
		crown.mesh = cm
		crown.material_override = cap_mat
		crown.position = Vector3(0.0, 0.185, 0.0)
		att.add_child(crown)
		var visor := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(0.18, 0.020, 0.11)
		visor.mesh = vm
		visor.material_override = visor_mat
		visor.position = Vector3(0.0, 0.148, -0.125)
		visor.rotation_degrees.x = 12.0
		att.add_child(visor)

	if not is_officer and skel.find_bone("Torso") >= 0:
		var strap_att := BoneAttachment3D.new()
		strap_att.bone_name = "Torso"
		skel.add_child(strap_att)
		var strap := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.045, 0.48, 0.025)
		strap.mesh = sm
		strap.material_override = visor_mat
		strap.position = Vector3(0.0, 0.20, -0.115)
		strap.rotation_degrees.z = 26.0
		strap_att.add_child(strap)


func _attach_azad_wrist_wool(azad: TrailCompanion) -> void:
	var skel: Skeleton3D = VillagerLook.find_skeleton(azad)
	if skel == null or skel.find_bone("HandL") < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = "HandL"
	skel.add_child(att)
	var band := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.022
	tm.outer_radius = 0.040
	band.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Mat_WoolScarfBand"
	mat.albedo_color = Color("#8D282C")
	mat.roughness = 0.94
	band.material_override = mat
	band.position = Vector3(0.0, 0.03, 0.0)
	att.add_child(band)


func _build_cast_and_interactables() -> void:
	_daye = _spawn_member_scene("Daye", DAYE_SCENE, 1.0, 5.0)
	_sirin = _spawn_member_scene("Sirin", SIRIN_SCENE, 1.0, 2.0)
	_rostem = _spawn_member_scene("Rostem", ROSTEM_SCENE, 1.0, 4.0)
	_hesen = _spawn_member_scene("Hesen", HESEN_SCENE, 1.0, 7.0)
	_gule = _spawn_member("Gule", VillagerLook.Kind.OLD_WOMAN, {}, 0.92, 11.0)
	_hevi = _spawn_member("Hevi", VillagerLook.Kind.GIRL, {}, 0.72, 0.0)
	_azad = _spawn_member("Azad", VillagerLook.Kind.BOY, {}, 0.66, 0.0)
	if GameState.hevi_scarf_answer == "truth":
		_attach_azad_wrist_wool(_azad)

	# Border personnel in muted olive-drab uniform (no Kurdish checkered cemedanî)
	var guard_colors: Dictionary = {
		"Mat_OliveSapik": Color("#535B48"),
		"Mat_OliveDark": Color("#3D4435"),
		"Mat_OliveLapel": Color("#464D3D"),
		"Mat_ShirtCream": Color("#6A705E"),
		"Mat_Cemedani": Color("#42493A"),
		"Mat_KelimSash": Color("#2A2924"),
	}
	_guard = _spawn_member("Guard", VillagerLook.Kind.MAN, guard_colors, 1.03, 0.0, false)
	_guard.stand_at(_valley_point(GUARD_POS.x, GUARD_POS.z), PI)
	_guard.face_toward(Vector3(0.0, 0.0, 4.0))
	_attach_soldier_gear(_guard, true)

	var sentry_colors: Dictionary = guard_colors.duplicate()
	sentry_colors["Mat_OliveSapik"] = Color("#59614F")
	_sentry = _spawn_member("Sentry", VillagerLook.Kind.MAN, sentry_colors, 0.97, 2.0, false)
	_sentry.stand_at(_valley_point(SENTRY_POS.x, SENTRY_POS.z), PI)
	_sentry.face_toward(Vector3(0.0, 0.0, 4.0))
	_attach_soldier_gear(_sentry, false)

	# Local Kurdish woman from the village outside the eastern fence
	var nazdar_colors: Dictionary = {
		"Mat_TealKiras": Color("#6B4249"),
		"Mat_TealDeep": Color("#4E2F34"),
		"Mat_BurgundyElek": Color("#3A3531"),
		"Mat_CreamSerpos": Color("#E6DEC9"),
		"Mat_CreamShade": Color("#CFC7B2"),
	}
	_nazdar = _spawn_member("Nazdar", VillagerLook.Kind.WOMAN, nazdar_colors, 0.98, 1.5, false)
	_nazdar.stand_at(_valley_point(NAZDAR_POS.x, NAZDAR_POS.z), PI * 0.5)
	_nazdar.face_toward(Vector3(13.5, 0.0, -17.5))

	# Quiet ambient displaced villagers by the tents (clear of every tent footprint)
	var ambient_specs: Array[Dictionary] = [
		{"kind": VillagerLook.Kind.OLD_WOMAN, "pos": Vector3(-8.4, 0.0, -14.2), "look": Vector3(0.0, 0.0, -14.2), "s": 0.92},
		{"kind": VillagerLook.Kind.WOMAN,     "pos": Vector3(7.6,  0.0, -11.4), "look": Vector3(0.0, 0.0, -12.0), "s": 0.98},
		{"kind": VillagerLook.Kind.BOY,       "pos": Vector3(8.3,  0.0, -12.1), "look": Vector3(0.0, 0.0, -12.0), "s": 0.68},
		{"kind": VillagerLook.Kind.WOMAN,     "pos": Vector3(-7.0, 0.0, -32.8), "look": Vector3(0.0, 0.0, -32.0), "s": 0.96},
		{"kind": VillagerLook.Kind.MAN,       "pos": Vector3(9.2,  0.0, -19.2), "look": Vector3(0.0, 0.0, -19.2), "s": 0.98},
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 19889
	for i in range(ambient_specs.size()):
		var sp: Dictionary = ambient_specs[i]
		var model: Node3D = VillagerLook.build(sp["kind"] as VillagerLook.Kind, rng)
		var pos: Vector3 = sp["pos"]
		model.position = _valley_point(pos.x, pos.z)
		var look_p: Vector3 = sp["look"]
		model.rotation.y = atan2(-(look_p.x - pos.x), -(look_p.z - pos.z))
		npcs_root.add_child(model)
		_attach_npc_animator(model, "stand_still", false)

	_place_group_at_gate()

	_checkpoint_zone = _add_interact_zone("CheckpointZone", Vector3(0.0, 0.85, 2.05), 1.2, "Wait at the border rope to be counted", false, _on_talk_checkpoint, interactables_root)
	_list_zone = _add_interact_zone("NameListZone", LIST_POS + Vector3(0.0, 0.9, 0.0), 1.15, "Check the pinned name lists", false, _on_check_name_list, interactables_root)
	_nazdar_zone = _add_interact_zone("NazdarZone", Vector3(14.3, 0.85, -17.5), 1.15, "Look at the woman by the wire", false, _on_talk_nazdar, interactables_root)
	_sirin_zone = _add_interact_zone("SirinCampZone", SIRIN_CAMP_POS + Vector3(0.0, 0.85, 0.0), 1.1, "Speak with Xaltîka Şîrîn", false, _on_talk_sirin, interactables_root)
	_gule_zone = _add_interact_zone("GuleCampZone", Vector3(-5.3, 0.85, -24.4), 1.15, "Speak with Dapîr Gulê and the children", false, _on_talk_gule, interactables_root)
	_hesen_zone = _add_interact_zone("HesenCampZone", HESEN_CAMP_POS + Vector3(0.0, 0.85, 0.0), 1.1, "Sit with Bapîr Hesen", false, _on_talk_hesen, interactables_root)
	_amnesty_zone = _add_interact_zone("AmnestyZone", Vector3(0.0, 0.85, -34.2), 1.25, "Speak with Mam Rostem and Dayê", false, _on_talk_amnesty, interactables_root)

	_refresh_zone_availability()


func _place_group_at_gate() -> void:
	var slots: Array[Vector3] = [
		_valley_point(-0.95, 12.2),  # Dayê
		_valley_point(0.75, 12.5),   # Şîrîn
		_valley_point(1.45, 11.7),   # Rostem
		_valley_point(-1.65, 13.0),  # Hesen
		_valley_point(-0.25, 13.4),  # Gulê
		_valley_point(0.55, 13.7),   # Hêvî
		_valley_point(-1.10, 13.8),  # Azad
	]
	for i in range(mini(_group.size(), slots.size())):
		_group[i].stand_at(slots[i], 0.0)


func _place_group_in_camp() -> void:
	var placements: Array[Array] = [
		[_daye,   DAYE_CAMP_POS,   Vector3(0.0, 0.0, -30.0)],
		[_sirin,  SIRIN_CAMP_POS,  Vector3(-2.8, 0.0, -19.5)],
		[_rostem, ROSTEM_CAMP_POS, Vector3(0.0, 0.0, -30.0)],
		[_hesen,  HESEN_CAMP_POS,  Vector3(2.0, 0.0, 50.0)],
		[_gule,   GULE_CAMP_POS,   Vector3(-5.0, 0.0, -24.0)],
		[_hevi,   HEVI_CAMP_POS,   Vector3(0.0, 0.0, -2.0)],
		[_azad,   AZAD_CAMP_POS,   Vector3(-6.6, 0.0, -24.6)],
	]
	for p in placements:
		var m: TrailCompanion = p[0]
		var pos: Vector3 = p[1]
		var look: Vector3 = p[2]
		m.stand_at(_valley_point(pos.x, pos.z), atan2(-(look.x - pos.x), -(look.z - pos.z)))
		m.face_toward(look)


func _march_group_into_camp() -> void:
	var targets: Array[Array] = [
		[_daye,   DAYE_CAMP_POS,   Vector3(0.0, 0.0, -30.0), 1.45],
		[_sirin,  SIRIN_CAMP_POS,  Vector3(-2.8, 0.0, -19.5), 1.55],
		[_rostem, ROSTEM_CAMP_POS, Vector3(0.0, 0.0, -30.0), 1.65],
		[_hesen,  HESEN_CAMP_POS,  Vector3(2.0, 0.0, 50.0), 1.40],
		[_gule,   GULE_CAMP_POS,   Vector3(-5.0, 0.0, -24.0), 1.38],
		[_hevi,   HEVI_CAMP_POS,   Vector3(0.0, 0.0, -2.0), 1.58],
		[_azad,   AZAD_CAMP_POS,   Vector3(-6.6, 0.0, -24.6), 1.50],
	]
	for i in range(targets.size()):
		var t: Array = targets[i]
		var member: TrailCompanion = t[0]
		var dest: Vector3 = t[1]
		var look: Vector3 = t[2]
		var spd: float = float(t[3])
		var gate_pt: Vector3 = _valley_point(lerpf(-0.9, 0.9, float(i) / 6.0), -3.5)
		var mid_pt: Vector3 = _valley_point(lerpf(gate_pt.x, dest.x, 0.55), lerpf(gate_pt.z, dest.z, 0.45))
		member.walk_path(PackedVector3Array([gate_pt, mid_pt, _valley_point(dest.x, dest.z)]), spd, func() -> void:
			member.face_toward(look)
		)


func _set_gate_open(open: bool, instant: bool = false) -> void:
	if _gate_blocker != null:
		_gate_blocker.collision_layer = CollisionLayers.NONE if open else CollisionLayers.OBSTACLE
		for c in _gate_blocker.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = open
	if _queue_rope != null:
		_queue_rope.visible = not open
	if _barrier_hinge != null:
		var target_deg: float = 72.0 if open else 0.0
		if instant:
			_barrier_hinge.rotation_degrees.z = target_deg
		else:
			var tw := create_tween()
			tw.tween_property(_barrier_hinge, "rotation_degrees:z", target_deg, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _refresh_zone_availability() -> void:
	if _checkpoint_zone != null:
		_checkpoint_zone.available = not GameState.chapter4_completed
		_checkpoint_zone.prompt_text = "Speak with the sentry at the rope" if GameState.border_cleared else "Wait at the border rope to be counted"
	if _list_zone != null:
		_list_zone.available = GameState.border_cleared
	if _nazdar_zone != null:
		_nazdar_zone.available = GameState.border_cleared
	if _sirin_zone != null:
		_sirin_zone.available = GameState.border_cleared
	if _gule_zone != null:
		_gule_zone.available = GameState.border_cleared
	if _hesen_zone != null:
		_hesen_zone.available = GameState.border_cleared
	if _amnesty_zone != null:
		_amnesty_zone.available = GameState.border_cleared and GameState.checked_name_list and not GameState.chapter4_completed


func _process(delta: float) -> void:
	_env_time += delta
	_update_npc_idles(delta)
	_update_foliage_sway(_env_time, 1.25, 0.85, 0.024)


func _on_opening_card_finished() -> void:
	dialogue_box.start_dialogue("border_opening")


func _on_talk_checkpoint() -> void:
	hud.hide_interact_prompt()
	avin.face_point(_guard.global_position)
	if GameState.border_cleared:
		dialogue_box.start_dialogue("checkpoint_after")
	else:
		dialogue_box.start_dialogue("checkpoint_gate")


func _on_check_name_list() -> void:
	hud.hide_interact_prompt()
	avin.face_point(Vector3(-6.8, 1.2, -8.5))
	if GameState.checked_name_list:
		dialogue_box.start_dialogue("name_list_after")
	else:
		dialogue_box.start_dialogue("name_list_board")


func _on_talk_nazdar() -> void:
	hud.hide_interact_prompt()
	avin.face_point(_nazdar.global_position)
	if GameState.met_nazdar:
		dialogue_box.start_dialogue("nazdar_after")
	else:
		dialogue_box.start_dialogue("nazdar_fence")


func _on_talk_sirin() -> void:
	hud.hide_interact_prompt()
	avin.face_point(_sirin.global_position)
	if GameState.talked_sirin_camp and GameState.has_item("border_bread"):
		dialogue_box.start_dialogue("sirin_camp_bread")
	else:
		dialogue_box.start_dialogue("sirin_camp")


func _on_talk_gule() -> void:
	hud.hide_interact_prompt()
	avin.face_point(_gule.global_position)
	dialogue_box.start_dialogue("gule_camp")


func _on_talk_hesen() -> void:
	hud.hide_interact_prompt()
	avin.face_point(_hesen.global_position)
	dialogue_box.start_dialogue("hesen_camp")


func _on_talk_amnesty() -> void:
	hud.hide_interact_prompt()
	avin.face_point(_rostem.global_position)
	dialogue_box.start_dialogue("rostem_amnesty")


func _on_dialogue_choice_selected(choice_id: String) -> void:
	if choice_id == "stay_camp":
		GameState.chapter4_choice = "stay_camp"
	elif choice_id == "cross_back":
		GameState.chapter4_choice = "cross_back"


func _on_dialogue_finished(node_id: String) -> void:
	avin.release_interaction_hold()
	match node_id:
		"border_opening":
			GameState.set_objective("Step up to the border barrier and wait to be counted.")
		"checkpoint_gate":
			GameState.border_cleared = true
			AudioManager.play_foley("wood")
			_set_gate_open(true, false)
			_march_group_into_camp()
			_refresh_zone_availability()
			GameState.set_objective(_next_objective())
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		"name_list_board":
			GameState.checked_name_list = true
			_refresh_zone_availability()
			GameState.set_objective(_next_objective())
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		"nazdar_fence":
			GameState.met_nazdar = true
			if not GameState.got_border_bread:
				GameState.got_border_bread = true
				GameState.add_item("border_bread")
				AudioManager.play_foley("cloth")
				if _bread_bundle_node != null:
					_bread_bundle_node.visible = false
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		"sirin_camp", "sirin_camp_bread":
			GameState.talked_sirin_camp = true
			if GameState.has_item("border_bread"):
				GameState.remove_item("border_bread")
				AudioManager.play_foley("cloth")
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		"gule_camp":
			GameState.talked_gule_camp = true
		"hesen_camp":
			GameState.talked_hesen_camp = true
		"amnesty_stay", "amnesty_return":
			_begin_border_ending()


func _begin_border_ending() -> void:
	GameState.is_transitioning = true
	hud.hide_interact_prompt()
	_refresh_zone_availability()
	if GameState.chapter4_choice == "cross_back":
		var south_ridge := Vector3(0.0, 12.0, 74.0)
		avin.face_point(south_ridge)
		_daye.face_toward(south_ridge)
		_rostem.face_toward(south_ridge)
		if camera_rig != null:
			camera_rig.begin_custom_cinematic_pan(Vector3(-4.2, 3.8, -39.2), Vector3(0.0, 6.0, 66.0), 0.78)
	else:
		var north_wire := Vector3(0.0, 0.5, -52.0)
		avin.face_point(north_wire)
		_daye.face_toward(north_wire)
		_rostem.face_toward(north_wire)
		if camera_rig != null:
			camera_rig.begin_custom_cinematic_pan(Vector3(4.8, 3.9, -29.8), Vector3(0.0, 1.4, -52.0), 0.78)
	if not await _wait_sec(2.4):
		return
	chapter_transition.play_chapter4_ending(GameState.chapter4_choice)


func _on_resume_explore() -> void:
	SceneFader.change_scene("res://scenes/ui/MainMenu.tscn")
