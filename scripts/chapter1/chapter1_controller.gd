extends Node3D
class_name Chapter1Controller

## Act I — Chapter I: The Ridge
## Explorable high Zagros limestone ledge hub the morning after the escape.
## Core loop: Daye (reacts to Prologue choice) -> Xaltika Sirin (dying fire + caydan)
## -> Northern beru oaks (gather dry firewood) + optional Mountain Stream (cold water)
## & Mam Rostem cliff overlook -> restore fire & receive warm nane tiri -> return to Daye.

const DAYE_SCENE: PackedScene = preload("res://assets/models/daye.glb")
const SIRIN_SCENE: PackedScene = preload("res://assets/models/xaltika_sirin.glb")
const ROSTEM_SCENE: PackedScene = preload("res://assets/models/mam_rostem.glb")
const SHELTER_SCENE: PackedScene = preload("res://assets/models/lean_to_shelter.glb")
const CAMPFIRE_SCENE: PackedScene = preload("res://assets/models/campfire_caydan.glb")
const FIREWOOD_SCENE: PackedScene = preload("res://assets/models/firewood_bundle.glb")
const KELIM_SCENE: PackedScene = preload("res://assets/models/kelim_rolled.glb")
const OAK_SCENE: PackedScene = preload("res://assets/models/beru_oak.glb")
const ROCK_SCENE: PackedScene = preload("res://assets/models/limestone_rock.glb")
const WALL_SCENE: PackedScene = preload("res://assets/models/dry_stone_wall.glb")

const FIRE_SCENE: PackedScene = preload("res://scenes/prologue/FireEmitter.tscn")
const INTERACTABLE_SCRIPT: Script = preload("res://scripts/prologue/interactable_zone.gd")

@onready var avin: AvinController = $Avin
@onready var camera_rig: CameraRig = $CameraRig
@onready var dialogue_box: DialogueController = $DialogueBox
@onready var hud: GameHUD = $HUD
@onready var chapter_transition: ChapterTransition = $ChapterTransition
@onready var env_root: Node3D = $EnvironmentRoot
@onready var npcs_root: Node3D = $NPCsRoot
@onready var interactables_root: Node3D = $InteractablesRoot

var _dying_ember_light: OmniLight3D = null
var _revived_fire: FireEmitter = null
var _firewood_prop: Node3D = null
var _firewood_zone: InteractableZone = null
var _stream_zone: InteractableZone = null
var _daye_zone: InteractableZone = null
var _sirin_zone: InteractableZone = null
var _rostem_zone: InteractableZone = null
var _stream_mesh: MeshInstance3D = null
var _stream_time: float = 0.0


func _ready() -> void:
	GameState.start_chapter1_state()
	_build_ridge_terrain()
	_build_ridge_boundaries()
	_build_camp_and_environment()
	_build_mountain_stream()
	_build_npcs_and_interactables()

	# Avin enters from the southern limestone trail; kelim rests at the shelter if carried
	avin.global_position = Vector3(-0.6, ridge_y(-0.6, 8.2) + 0.15, 8.2)
	avin.carried_kelim.visible = false
	avin.set_camera(camera_rig.camera)
	camera_rig.set_target(avin)

	avin.nearest_interactable_changed.connect(_on_nearest_interactable_changed)
	dialogue_box.dialogue_finished.connect(_on_dialogue_finished)
	chapter_transition.opening_card_finished.connect(_on_opening_card_finished)
	chapter_transition.replay_requested.connect(_on_replay_from_prologue)
	chapter_transition.resume_explore_requested.connect(_on_resume_explore)

	AudioManager.start_chapter1_ambience()
	AudioManager.set_chapter1_mix(0.08, 0.42)
	chapter_transition.play_opening_card("ACT I — CHAPTER I", "THE RIDGE", "High Zagros Ledge — The Next Morning")


## Gentle stepped alpine limestone ledge height profile.
static func ridge_y(x: float, z: float) -> float:
	# Slightly elevated northern beru oak terrace, flat central camp, slight dip by stream
	var north_rise: float = clampf((-z - 5.5) / 10.0, 0.0, 1.0) * 1.35
	var stream_dip: float = 0.0
	var dx_stream: float = x - (-10.2)
	if absf(dx_stream) < 2.2 and z < 0.0 and z > -15.0:
		stream_dip = -0.22 * (1.0 - absf(dx_stream) / 2.2)
	return north_rise + stream_dip


func _build_ridge_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var x_min: float = -24.0
	var x_max: float = 22.0
	var z_min: float = -24.0
	var z_max: float = 18.0
	var cols: int = 32
	var rows: int = 30

	var verts: Array[Vector3] = []
	var colors: Array[Color] = []

	for r in range(rows + 1):
		var vz: float = lerpf(z_max, z_min, float(r) / float(rows))
		for c in range(cols + 1):
			var vx: float = lerpf(x_min, x_max, float(c) / float(cols))
			var vy: float = ridge_y(vx, vz)

			# Steep eastern cliff drop-off past x > 14.2 overlooking the valley road
			if vx > 14.2:
				vy -= (vx - 14.2) * 1.45
			# Rugged western / northern limestone rise
			if vx < -15.0:
				vy += (-15.0 - vx) * 0.45
			if vz < -17.5:
				vy += (-17.5 - vz) * 0.50

			verts.append(Vector3(vx, vy, vz))

			# Chapter I Palette (GEMINI.md): Limestone Grey #7B7F82, Cool Ochre #A89578, Dry Moss #4D5945
			var limestone := Color("#7B7F82")
			var ochre := Color("#9A896F")
			var moss := Color("#4D5945")

			var camp_dist: float = Vector2(vx - 0.0, vz - 2.0).length()
			var path_t: float = clampf(1.0 - camp_dist / 10.5, 0.0, 1.0)
			var col: Color = limestone.lerp(ochre, path_t * 0.65)

			# Dry moss patches around northern oaks & stream bank
			var moss_zone: float = clampf((-vz - 3.5) / 8.0, 0.0, 1.0) * clampf(1.0 - absf(vx + 3.5) / 12.0, 0.0, 1.0)
			col = col.lerp(moss, moss_zone * 0.58)
			if vx > 14.0:
				col = col.darkened(0.28)
			colors.append(col)

	var stride: int = cols + 1
	for r in range(rows):
		for c in range(cols):
			var i0: int = r * stride + c
			var i1: int = i0 + 1
			var i2: int = i0 + stride
			var i3: int = i2 + 1
			# Clockwise winding viewed from +Y for upward-facing normals & collision
			st.set_color(colors[i0]); st.add_vertex(verts[i0])
			st.set_color(colors[i2]); st.add_vertex(verts[i2])
			st.set_color(colors[i1]); st.add_vertex(verts[i1])

			st.set_color(colors[i1]); st.add_vertex(verts[i1])
			st.set_color(colors[i2]); st.add_vertex(verts[i2])
			st.set_color(colors[i3]); st.add_vertex(verts[i3])

	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	mesh.surface_set_material(0, mat)

	var ground := MeshInstance3D.new()
	ground.name = "ZagrosRidgeTerrain"
	ground.mesh = mesh
	env_root.add_child(ground)

	var body := StaticBody3D.new()
	body.name = "RidgeCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var tri: ConcavePolygonShape3D = mesh.create_trimesh_shape()
	tri.backface_collision = true
	cs.shape = tri
	body.add_child(cs)
	ground.add_child(body)


func _build_ridge_boundaries() -> void:
	var bounds: Array[Dictionary] = [
		{"pos": Vector3(13.8, 3.0, -3.0),  "size": Vector3(1.0, 10.0, 34.0)}, # East cliff edge safety wall
		{"pos": Vector3(-14.5, 3.0, -3.0), "size": Vector3(1.0, 10.0, 34.0)}, # West scree wall
		{"pos": Vector3(0.0, 3.0, -17.0),  "size": Vector3(32.0, 10.0, 1.0)}, # North rock ridge
		{"pos": Vector3(0.0, 3.0, 11.5),   "size": Vector3(32.0, 10.0, 1.0)}, # South pass edge
	]
	for b in bounds:
		var sb := StaticBody3D.new()
		sb.collision_layer = 4
		sb.collision_mask = 0
		sb.position = b["pos"]
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = b["size"]
		cs.shape = box
		sb.add_child(cs)
		env_root.add_child(sb)


func _place_prop(packed: PackedScene, pos: Vector3, rot_deg_y: float = 0.0, sc: Vector3 = Vector3.ONE, blocker: Vector3 = Vector3.ZERO) -> Node3D:
	var inst := packed.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = rot_deg_y
	inst.scale = sc
	env_root.add_child(inst)
	if blocker != Vector3.ZERO:
		var sb := StaticBody3D.new()
		sb.collision_layer = 4
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = blocker
		cs.shape = box
		cs.position = Vector3(0.0, blocker.y * 0.5, 0.0)
		sb.add_child(cs)
		inst.add_child(sb)
	return inst


func _build_camp_and_environment() -> void:
	# --- Daye's Lean-to Shelter (South-West) ---
	var shelter_pos := Vector3(-6.4, ridge_y(-6.4, 3.8), 3.8)
	_place_prop(SHELTER_SCENE, shelter_pos, -135.0, Vector3(1.05, 1.05, 1.05), Vector3(3.6, 2.2, 1.2))
	# If Avin carried the rolled kelim from the Prologue, display it beside Daye under the shelter
	if GameState.prologue_choice == "kelim":
		_place_prop(KELIM_SCENE, Vector3(-5.5, ridge_y(-5.5, 4.3), 4.3), 38.0)

	# --- Central Stone Campfire Ring & Stacked Metal Caydan ---
	var fire_pos := Vector3(1.6, ridge_y(1.6, 2.2), 2.2)
	_place_prop(CAMPFIRE_SCENE, fire_pos, -25.0, Vector3.ONE, Vector3(1.5, 0.7, 1.5))

	# Dying ember light (faint orange-red pulse until firewood restores it)
	_dying_ember_light = OmniLight3D.new()
	_dying_ember_light.name = "DyingEmbers"
	_dying_ember_light.light_color = Color("#C44B1E")
	_dying_ember_light.light_energy = 0.85
	_dying_ember_light.omni_range = 4.5
	_dying_ember_light.position = fire_pos + Vector3(0.0, 0.45, 0.0)
	env_root.add_child(_dying_ember_light)

	# Revived campfire emitter (hidden until Avin returns dry oak firewood)
	_revived_fire = FIRE_SCENE.instantiate() as FireEmitter
	_revived_fire.position = fire_pos + Vector3(0.0, 0.08, 0.0)
	_revived_fire.base_energy = 5.4
	_revived_fire.light_range = 13.0
	_revived_fire.fire_scale = 0.58
	_revived_fire.cast_shadows = true
	_revived_fire.visible = false
	_revived_fire.set_process(false)
	env_root.add_child(_revived_fire)

	# --- Northern Beru Dwarf Oak Grove & Dry Firewood Bundle ---
	var oak_spots: Array[Dictionary] = [
		{"pos": Vector3(-3.8, ridge_y(-3.8, -12.8), -12.8), "rot": 15.0,  "sc": Vector3(1.15, 1.15, 1.15)},
		{"pos": Vector3(1.8, ridge_y(1.8, -13.6), -13.6),   "rot": -42.0, "sc": Vector3(1.25, 1.2, 1.25)},
		{"pos": Vector3(6.2, ridge_y(6.2, -11.4), -11.4),   "rot": 70.0,  "sc": Vector3(1.0, 1.05, 1.0)},
		{"pos": Vector3(-11.5, ridge_y(-11.5, -11.8), -11.8), "rot": -20.0, "sc": Vector3(1.1, 1.1, 1.1)},
		{"pos": Vector3(-12.2, ridge_y(-12.2, 6.5), 6.5),   "rot": 50.0,  "sc": Vector3(0.95, 0.95, 0.95)},
	]
	for op in oak_spots:
		_place_prop(OAK_SCENE, op["pos"], op["rot"], op["sc"], Vector3(0.9, 3.0, 0.9))

	# Collectible dry oak firewood bundle beneath the northern beru oaks
	var wood_pos := Vector3(0.8, ridge_y(0.8, -11.4), -11.4)
	_firewood_prop = _place_prop(FIREWOOD_SCENE, wood_pos, 26.0, Vector3(1.15, 1.15, 1.15))

	# --- Layered Zagros Limestone Cliffs & Windbreak Stones ---
	var rock_spots: Array[Dictionary] = [
		{"pos": Vector3(-10.5, ridge_y(-10.5, 4.0), 4.0),   "rot": 25.0,  "sc": Vector3(1.8, 1.9, 1.6)},
		{"pos": Vector3(-13.2, ridge_y(-13.2, -3.0), -3.0), "rot": -30.0, "sc": Vector3(1.9, 2.2, 1.7)},
		{"pos": Vector3(-6.8, ridge_y(-6.8, -15.8), -15.8), "rot": 12.0,  "sc": Vector3(2.4, 2.3, 1.8)},
		{"pos": Vector3(3.6, ridge_y(3.6, -15.5), -15.5),   "rot": -48.0, "sc": Vector3(2.2, 2.5, 1.9)},
		{"pos": Vector3(10.8, ridge_y(10.8, -12.0), -12.0), "rot": 60.0,  "sc": Vector3(1.7, 1.6, 1.5)},
		{"pos": Vector3(9.5, ridge_y(9.5, 8.8), 8.8),       "rot": -15.0, "sc": Vector3(1.5, 1.4, 1.4)},
		{"pos": Vector3(-5.8, ridge_y(-5.8, 10.5), 10.5),   "rot": 40.0,  "sc": Vector3(1.4, 1.2, 1.3)},
	]
	for rp in rock_spots:
		_place_prop(ROCK_SCENE, rp["pos"], rp["rot"], rp["sc"], Vector3(2.4, 2.0, 2.0))

	# Low dry-stone windbreak wall behind the camp shelter
	_place_prop(WALL_SCENE, Vector3(-8.4, ridge_y(-8.4, 1.8), 1.8), 75.0)

	# Distant faint smoke plume rising far below in the valley (reminder of the village)
	var valley_smoke := GPUParticles3D.new()
	valley_smoke.name = "DistantValleySmoke"
	valley_smoke.position = Vector3(26.0, -14.0, -6.0)
	valley_smoke.amount = 18
	valley_smoke.lifetime = 9.0
	valley_smoke.preprocess = 5.0
	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(-0.2, 1.0, 0.1)
	proc.spread = 15.0
	proc.initial_velocity_min = 1.6
	proc.initial_velocity_max = 2.6
	proc.gravity = Vector3(0.0, 0.1, 0.0)
	proc.scale_min = 3.5
	proc.scale_max = 7.5
	proc.color = Color("#7D848B", 0.25)
	valley_smoke.process_material = proc
	var smesh := SphereMesh.new()
	smesh.radius = 0.7
	smesh.height = 1.3
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color("#6C737A", 0.28)
	smat.roughness = 1.0
	smesh.material = smat
	valley_smoke.draw_pass_1 = smesh
	env_root.add_child(valley_smoke)


func _build_mountain_stream() -> void:
	# Clear cold mountain brook flowing from the northern rocks past x = -10.2
	_stream_mesh = MeshInstance3D.new()
	_stream_mesh.name = "MountainStream"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.9, 13.5)
	plane.subdivide_width = 4
	plane.subdivide_depth = 12
	_stream_mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.56, 0.68, 0.82)
	mat.roughness = 0.14
	mat.metallic = 0.08
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stream_mesh.material_override = mat
	_stream_mesh.position = Vector3(-10.2, ridge_y(-10.2, -7.2) + 0.08, -7.2)
	_stream_mesh.rotation_degrees.x = 5.5
	env_root.add_child(_stream_mesh)


func _add_interact_zone(zone_name: String, pos: Vector3, radius: float, prompt: String, one_shot: bool, callback: Callable) -> InteractableZone:
	var zone := INTERACTABLE_SCRIPT.new() as InteractableZone
	zone.name = zone_name
	zone.prompt_text = prompt
	zone.one_shot = one_shot
	zone.collision_layer = 8
	zone.collision_mask = 0
	zone.position = pos
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = radius
	cs.shape = sph
	zone.add_child(cs)
	zone.interacted.connect(callback)
	interactables_root.add_child(zone)
	return zone


func _build_npcs_and_interactables() -> void:
	# 1. Daye seated under the shelter
	var daye_pos := Vector3(-6.0, ridge_y(-6.0, 3.6), 3.6)
	var daye := DAYE_SCENE.instantiate() as Node3D
	daye.name = "Daye"
	daye.position = daye_pos
	daye.rotation_degrees.y = -132.0
	npcs_root.add_child(daye)
	_daye_zone = _add_interact_zone("DayeZone", daye_pos + Vector3(0.9, 0.9, -0.5), 2.3, "Speak with Dayê", false, _on_interact_daye)

	# 2. Xaltika Sirin by the campfire ring & caydan
	var sirin_pos := Vector3(2.8, ridge_y(2.8, 1.4), 1.4)
	var sirin := SIRIN_SCENE.instantiate() as Node3D
	sirin.name = "XaltikaSirin"
	sirin.position = sirin_pos
	sirin.rotation_degrees.y = 48.0
	npcs_root.add_child(sirin)
	_sirin_zone = _add_interact_zone("SirinZone", sirin_pos + Vector3(-0.6, 0.9, 0.5), 2.5, "Speak with Xaltîka Şîrîn", false, _on_interact_sirin)

	# 3. Mam Rostem standing watch at the eastern cliff edge
	var rostem_pos := Vector3(11.6, ridge_y(11.6, -1.6), -1.6)
	var rostem := ROSTEM_SCENE.instantiate() as Node3D
	rostem.name = "MamRostem"
	rostem.position = rostem_pos
	rostem.rotation_degrees.y = -82.0 # Looking out over the valley road to the east
	npcs_root.add_child(rostem)
	_rostem_zone = _add_interact_zone("RostemZone", rostem_pos + Vector3(-0.8, 0.9, 0.0), 2.4, "Speak with Mam Rostem", false, _on_interact_rostem)

	# 4. Dry beru oak firewood bundle (north grove)
	var wood_pos := Vector3(0.8, ridge_y(0.8, -11.4), -11.4)
	_firewood_zone = _add_interact_zone("FirewoodZone", wood_pos + Vector3(0.0, 0.6, 0.0), 2.2, "Gather dry berû firewood", true, _on_gather_firewood)

	# 5. Optional cold mountain stream interaction
	var stream_pos := Vector3(-8.8, ridge_y(-8.8, -6.8), -6.8)
	_stream_zone = _add_interact_zone("StreamZone", stream_pos + Vector3(0.0, 0.7, 0.0), 2.4, "Kneel by the mountain stream", true, _on_interact_stream)


func _process(delta: float) -> void:
	_stream_time += delta
	if _dying_ember_light != null and _dying_ember_light.visible:
		_dying_ember_light.light_energy = 0.65 + 0.25 * sin(_stream_time * 4.5)
	if _stream_mesh != null:
		var mat := _stream_mesh.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = 0.76 + 0.08 * sin(_stream_time * 2.4)


func _on_opening_card_finished() -> void:
	dialogue_box.start_dialogue("ridge_opening")


func _on_nearest_interactable_changed(interactable: Node) -> void:
	if interactable != null and interactable.has_method("get_prompt_text"):
		hud.show_interact_prompt(String(interactable.call("get_prompt_text")))
	else:
		hud.hide_interact_prompt()


func _on_interact_daye() -> void:
	hud.hide_interact_prompt()
	if not GameState.talked_to_daye:
		GameState.talked_to_daye = true
		match GameState.prologue_choice:
			"kelim":
				dialogue_box.start_dialogue("daye_first_kelim")
			"photograph":
				dialogue_box.start_dialogue("daye_first_photograph")
			_:
				dialogue_box.start_dialogue("daye_first_nothing")
	elif GameState.has_bread and not GameState.chapter1_completed:
		if GameState.has_water:
			dialogue_box.start_dialogue("daye_bring_bread_and_water")
		else:
			dialogue_box.start_dialogue("daye_bring_bread")
	else:
		dialogue_box.start_dialogue("daye_waiting")


func _on_interact_sirin() -> void:
	hud.hide_interact_prompt()
	if GameState.fire_restored:
		dialogue_box.start_dialogue("sirin_after_bread")
		return
	if GameState.has_wood:
		_ignite_campfire()
		GameState.fire_restored = true
		GameState.has_wood = false
		GameState.remove_item("firewood")
		GameState.has_bread = true
		GameState.add_item("nane_tiri")
		AudioManager.play_choice_chime()
		dialogue_box.start_dialogue("sirin_fire_restored")
		return
	if not GameState.talked_to_sirin:
		GameState.talked_to_sirin = true
		dialogue_box.start_dialogue("sirin_need_wood")
	else:
		dialogue_box.start_dialogue("sirin_waiting_wood")


func _on_interact_rostem() -> void:
	hud.hide_interact_prompt()
	if not GameState.talked_to_rostem:
		GameState.talked_to_rostem = true
		dialogue_box.start_dialogue("mam_rostem_first")
	else:
		dialogue_box.start_dialogue("mam_rostem_repeat")


func _on_gather_firewood() -> void:
	hud.hide_interact_prompt()
	GameState.has_wood = true
	GameState.add_item("firewood")
	AudioManager.play_choice_chime()
	if _firewood_prop != null:
		_firewood_prop.visible = false
	dialogue_box.start_dialogue("gather_wood")


func _on_interact_stream() -> void:
	hud.hide_interact_prompt()
	GameState.has_water = true
	GameState.add_item("cold_water")
	AudioManager.play_choice_chime()
	dialogue_box.start_dialogue("stream_kneel")


func _ignite_campfire() -> void:
	if _dying_ember_light != null:
		_dying_ember_light.visible = false
	if _revived_fire != null:
		_revived_fire.visible = true
		_revived_fire.set_process(true)
	AudioManager.set_chapter1_mix(0.85, 0.35)


func _on_dialogue_finished(node_id: String) -> void:
	match node_id:
		"ridge_opening":
			GameState.set_objective("Speak with Dayê under the makeshift shelter.")
		"daye_first_kelim", "daye_first_photograph", "daye_first_nothing":
			if GameState.has_wood:
				GameState.set_objective("Bring the dry firewood to Xaltîka Şîrîn at the fire ring.")
			else:
				GameState.set_objective("Speak with Xaltîka Şîrîn beside the campfire and çaydan.")
		"sirin_need_wood":
			GameState.set_objective("Gather dry oak firewood beneath the northern berû trees.")
		"gather_wood":
			GameState.set_objective("Return the dry firewood to Xaltîka Şîrîn at the campfire.")
		"sirin_fire_restored":
			GameState.set_objective("Bring the warm nanê tîrî back to Dayê under the shelter.")
		"daye_bring_bread", "daye_bring_bread_and_water":
			chapter_transition.play_chapter1_ending()


func _on_resume_explore() -> void:
	GameState.set_objective("Act I Complete — Explore the ridge or press [I] to inspect keepsakes.")


func _on_replay_from_prologue() -> void:
	get_tree().change_scene_to_file("res://scenes/prologue/Prologue.tscn")
