extends Node3D
class_name Chapter2Controller

## Act I — Chapter II: The Trail to the Şikeft (1988)
## Dusk ascent along a narrow, misty Zagros limestone goat trail carrying a handheld
## brass çira oil lamp (F Cover / Uncover beneath shawl when helicopter searchlights
## sweep the gorge), helping Dayê up a steep scree step, passing ancient shepherd
## cairns (kevirê rê), and reaching the warm hidden limestone cave (şikeft) for the
## Act I council.

const CAVE_SCENE: PackedScene = preload("res://assets/models/zagros_sikeft_cave.glb")
const CAIRN_SCENE: PackedScene = preload("res://assets/models/shepherd_cairn_marker.glb")
const HEARTH_SCENE: PackedScene = preload("res://assets/models/cave_hearth_blankets.glb")
const WINDBREAK_SCENE: PackedScene = preload("res://assets/models/sikeft_shepherd_windbreak.glb")
const CUTAWAY_SHADER: Shader = preload("res://assets/shaders/occlusion_cutaway.gdshader")
const MTN_PEAK: PackedScene = preload("res://assets/models/zagros_mountain_peak.glb")
const CLIFF_WALL: PackedScene = preload("res://assets/models/zagros_cliff_wall.glb")
const ROCK_SCENE: PackedScene = preload("res://assets/models/limestone_rock.glb")
const OAK_SCENE: PackedScene = preload("res://assets/models/beru_oak.glb")
const GNARLED_OAK_SCENE: PackedScene = preload("res://assets/models/zagros_oak_gnarled.glb")
const SHRUB_THYME_SCENE: PackedScene = preload("res://assets/models/zagros_shrub_thyme.glb")
const STONE_RUIN_SCENE: PackedScene = preload("res://assets/models/stone_ruin_arch.glb")
const CIRA_LAMP_SCENE: PackedScene = preload("res://assets/models/kurdish_cira_lamp.glb")
const FLEEING_BUNDLES_SCENE: PackedScene = preload("res://assets/models/fleeing_bundles_suitcase.glb")
const KUZE_JUGS_SCENE: PackedScene = preload("res://assets/models/copper_kuze_jugs.glb")
const TEA_TRAY_SCENE: PackedScene = preload("res://assets/models/kurdish_tea_tray.glb")
const DAYE_BEDDING_SCENE: PackedScene = preload("res://assets/models/daye_bedding_cushions.glb")
const DAYE_SIMPLE_BLANKET_SCENE: PackedScene = preload("res://assets/models/daye_simple_blanket.glb")

const DAYE_SCENE: PackedScene = preload("res://assets/models/daye.glb")
const SIRIN_SCENE: PackedScene = preload("res://assets/models/xaltika_sirin.glb")
const ROSTEM_SCENE: PackedScene = preload("res://assets/models/mam_rostem.glb")
const HESEN_SCENE: PackedScene = preload("res://assets/models/bapir_hesen.glb")

const FIRE_SCENE: PackedScene = preload("res://scenes/prologue/FireEmitter.tscn")
const INTERACTABLE_SCRIPT: Script = preload("res://scripts/prologue/interactable_zone.gd")
const SEARCHLIGHT_SCRIPT: Script = preload("res://scripts/prologue/searchlight_sweep.gd")
## Where Dapîr Gulê sits in the şikeft (the cave floor is flat at trail_y(-54)).
const GULE_CAVE_POS := Vector3(-3.1, 9.6, -56.9)

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var dusk_light: DirectionalLight3D = $DuskMoonLight
@onready var avin: AvinController = $Avin
@onready var camera_rig: CameraRig = $CameraRig
@onready var dialogue_box: DialogueController = $DialogueBox
@onready var hud: GameHUD = $HUD
@onready var pause_menu: SettingsPauseMenu = $SettingsPauseMenu
@onready var chapter_transition: ChapterTransition = $ChapterTransition
@onready var env_root: Node3D = $EnvironmentRoot
var _ground: GroundKit.Grid = null
@onready var npcs_root: Node3D = $NPCsRoot
@onready var interactables_root: Node3D = $InteractablesRoot

var _npc_animators: Array[HumanoidAnimator] = []
var _daye_trail_node: Node3D = null
var _daye_cave_node: Node3D = null
var _daye_step_zone: InteractableZone = null
var _rostem_scout_zone: InteractableZone = null
var _rostem_scout_node: Node3D = null
var _rostem_cave_node: Node3D = null
var _rostem_cave_zone: InteractableZone = null
var _cairn_zone: InteractableZone = null
var _cave_hearth_zone: InteractableZone = null
var _sirin_cave_zone: InteractableZone = null
var _gule_cave_zone: InteractableZone = null
var _sirin_cave_node: Node3D = null
var _cave_fire: FireEmitter = null
var _cave_warm_light: OmniLight3D = null
var _cave_cira_prop: Node3D = null
var _cave_tea_prop: Node3D = null
var _sway_nodes: Array[Node3D] = []
var _cave_cutaway_mats: Array[ShaderMaterial] = []
var _cave_cut_strength: float = 0.0

var _searchlight_warned: bool = false
var _entered_cave: bool = false
var _env_time: float = 0.0
var _default_cam_offset := Vector3(8.2, 9.8, 11.2)
var _cave_cam_offset := Vector3(3.8, 4.3, 8.6)


func _ready() -> void:
	var is_loading: bool = GameState.has_pending_load()
	if not is_loading:
		GameState.start_chapter2_state()

	_build_trail_terrain()
	_build_trail_boundaries()
	_build_goat_trail_environment()
	_build_sikeft_cave_sanctuary()
	_build_searchlight()
	_build_npcs_and_interactables()
	_build_trail_triggers()
	WorldStyle.stylize(self)

	avin.set_carrying_kelim(false)
	avin.set_holding_cira(not GameState.cave_fire_lit)
	avin.set_camera(camera_rig.camera)
	camera_rig.set_target(avin)

	avin.nearest_interactable_changed.connect(_on_nearest_interactable_changed)
	dialogue_box.choice_selected.connect(_on_dialogue_choice_selected)
	dialogue_box.dialogue_finished.connect(_on_dialogue_finished)
	pause_menu.save_requested.connect(_on_save_requested)
	GameState.cira_covered_changed.connect(_on_cira_covered_changed)
	chapter_transition.opening_card_finished.connect(_on_opening_card_finished)
	chapter_transition.resume_explore_requested.connect(_on_resume_explore)

	AudioManager.start_chapter2_ambience()

	if is_loading:
		var saved: Dictionary = GameState.consume_pending_load()
		_restore_loaded_state(saved)
	else:
		avin.global_position = Vector3(trail_center_x(7.5), trail_y(7.5) + 0.15, 7.5)
		chapter_transition.play_opening_card(
			"Act I  ·  Chapter II",
			"The Trail to the Şikeft",
			"The goat path, at dusk",
			Color(0.08, 0.11, 0.16, 1.0)
		)


func _restore_loaded_state(saved: Dictionary) -> void:
	var pos_arr: Variant = saved.get("player_pos", [])
	if pos_arr is Array and pos_arr.size() >= 3:
		var px: float = float(pos_arr[0])
		var pz: float = float(pos_arr[2])
		var py: float = maxf(float(pos_arr[1]), trail_y(pz) + 0.15)
		avin.global_position = Vector3(px, py, pz)
	else:
		avin.global_position = Vector3(trail_center_x(7.5), trail_y(7.5) + 0.15, 7.5)
	avin.visual_root.rotation.y = float(saved.get("player_yaw", 0.0))

	if GameState.helped_daye_trail and _daye_step_zone != null:
		_daye_step_zone.available = false
	if GameState.found_cairn and _cairn_zone != null:
		_cairn_zone.available = false
	if GameState.cave_fire_lit:
		_activate_cave_sanctuary_visuals(true)
	if GameState.current_objective != "":
		GameState.set_objective(GameState.current_objective)
	else:
		GameState.set_objective("Lead Dayê up the Zagros goat trail toward the şikeft. Press F to cover your çira.")


func _on_save_requested() -> void:
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, false)


## Gentle S-curve mountain goat path meandering uphill from z = +9 to the cave mouth at z = -55.
static func trail_center_x(z: float) -> float:
	if z <= -50.0:
		return lerpf(sin(-50.0 * 0.115) * 3.1, 0.0, clampf((-50.0 - z) / 6.0, 0.0, 1.0))
	if z >= 5.0:
		return lerpf(sin(5.0 * 0.115) * 3.1, 0.0, clampf((z - 5.0) / 4.0, 0.0, 1.0))
	return sin(z * 0.115) * 3.1


## Climbing Zagros limestone trail height profile, leveling out cleanly inside the şikeft cave (z <= -54).
static func trail_y(z: float) -> float:
	if z >= 6.0:
		return 0.0
	if z <= -54.0:
		return (6.0 - (-54.0)) * 0.16
	return (6.0 - z) * 0.16


func _build_trail_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var x_min: float = -28.0
	var x_max: float = 28.0
	var z_min: float = -72.0
	var z_max: float = 16.0
	var cols: int = 38
	var rows: int = 56

	var verts: Array[Vector3] = []
	var colors: Array[Color] = []

	for r in range(rows + 1):
		var vz: float = lerpf(z_max, z_min, float(r) / float(rows))
		var base_y: float = trail_y(vz)
		var cx: float = trail_center_x(vz)
		for c in range(cols + 1):
			var vx: float = lerpf(x_min, x_max, float(c) / float(cols))
			var dx: float = vx - cx
			var vy: float = base_y

			# Cave flat chamber floor around z = -54..-66
			var in_cave_z: bool = vz < -53.0 and vz > -66.0
			if in_cave_z and absf(dx) < 5.2:
				vy = base_y
			else:
				# High rugged limestone cliff rising on west flank (dx < -3.6)
				if dx < -3.6:
					vy += (-3.6 - dx) * 0.52
				# Steep eastern gorge drop-off (dx > 3.6)
				elif dx > 3.6:
					vy -= (dx - 3.6) * 0.85
				var scree_noise: float = sin(vx * 0.7 + vz * 0.5) * 0.10 * clampf((absf(dx) - 2.4) / 3.5, 0.0, 1.0)
				vy += scree_noise

			verts.append(Vector3(vx, vy, vz))

			var path_stone := Color("#6E6B64")
			var cold_slate := Color("#464D56")
			var moss_edge := Color("#3D493B")
			var cave_dark := Color("#323438")

			var edge_t: float = clampf((absf(dx) - 2.1) / 3.2, 0.0, 1.0)
			var col: Color = path_stone.lerp(cold_slate, edge_t)
			if dx < -2.2 and dx > -6.0:
				col = col.lerp(moss_edge, 0.35)
			# Wildness for GroundKit: the goat trail itself and the cave floor stay bare.
			col.a = edge_t
			if vz < -54.0 and absf(dx) < 5.5:
				col = cave_dark
				col.a = 0.0
			colors.append(col)

	var stride: int = cols + 1
	for r in range(rows):
		for c in range(cols):
			var i0: int = r * stride + c
			var i1: int = i0 + 1
			var i2: int = i0 + stride
			var i3: int = i2 + 1
			st.set_color(colors[i0]); st.add_vertex(verts[i0])
			st.set_color(colors[i2]); st.add_vertex(verts[i2])
			st.set_color(colors[i1]); st.add_vertex(verts[i1])

			st.set_color(colors[i1]); st.add_vertex(verts[i1])
			st.set_color(colors[i2]); st.add_vertex(verts[i2])
			st.set_color(colors[i3]); st.add_vertex(verts[i3])

	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	# Night trail: cold scree with dark mountain grass between the rocks.
	mesh.surface_set_material(0, GroundKit.terrain_material({
		"grass_color": Color("#3B4A3A"),
		"grass_amount": 0.7,
		"dark_mul": Vector3(0.76, 0.78, 0.84),
		"light_mul": Vector3(1.16, 1.16, 1.12),
		"macro_size": 12.0,
	}))
	_ground = GroundKit.Grid.new(x_min, x_max, z_min, z_max, cols, rows, verts, colors)
	_scatter_ground_life()

	var ground := MeshInstance3D.new()
	ground.name = "GoatTrailTerrain"
	ground.mesh = mesh
	env_root.add_child(ground)

	var body := StaticBody3D.new()
	body.name = "TrailCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var tri: ConcavePolygonShape3D = mesh.create_trimesh_shape()
	tri.backface_collision = true
	cs.shape = tri
	body.add_child(cs)
	ground.add_child(body)


## Thorn cushions, dry and dark grass beside the trail; scree everywhere, thicker
## towards the cliff foot and the gorge rim.
func _scatter_ground_life() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1990
	var near_trail := func(x: float, z: float) -> float:
		return clampf(1.0 - (absf(x - trail_center_x(z)) - 7.0) / 6.0, 0.0, 1.0)
	GroundKit.scatter_tufts(env_root, _ground, rng, 2200, [
		[GroundKit.Tuft.DRY_GRASS, 4.0, Color("#8E8A74")],
		[GroundKit.Tuft.GRASS, 3.0, Color("#5E7058")],
		[GroundKit.Tuft.THORN, 2.5, Color("#77806A")],
	], func(x: float, z: float) -> float: return _ground.wild_at(x, z) * near_trail.call(x, z))
	GroundKit.scatter_pebbles(env_root, _ground, rng, 1500, [Color("#6A6D72"), Color("#565A60"), Color("#7C7A74"), Color("#4A4E55")],
		func(x: float, z: float) -> float: return (0.3 + 0.7 * _ground.wild_at(x, z)) * near_trail.call(x, z))


func _build_trail_boundaries() -> void:
	# Segmented invisible cliff safety walls following the S-curved goat path cleanly
	var z_step: float = 4.0
	var z: float = 10.0
	while z > -54.0:
		var z_mid: float = z - z_step * 0.5
		var cx: float = trail_center_x(z_mid)
		var cy: float = trail_y(z_mid) + 2.5
		for side in [-1.0, 1.0]:
			var sb := StaticBody3D.new()
			sb.collision_layer = 4
			sb.collision_mask = 0
			sb.position = Vector3(cx + side * 3.7, cy, z_mid)
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.9, 8.0, z_step + 0.8)
			cs.shape = box
			sb.add_child(cs)
			env_root.add_child(sb)
		z -= z_step

	# Start south stopper + inside-cave chamber safety bounds (x = -4.2..+4.2, z = -54..-62.5)
	var caps: Array[Dictionary] = [
		{"pos": Vector3(0.0, 2.5, 10.5),               "size": Vector3(12.0, 8.0, 1.0)},
		{"pos": Vector3(-4.4, trail_y(-58.0) + 2.5, -58.5), "size": Vector3(1.0, 8.0, 10.0)},
		{"pos": Vector3(4.4, trail_y(-58.0) + 2.5, -58.5),  "size": Vector3(1.0, 8.0, 10.0)},
		{"pos": Vector3(0.0, trail_y(-62.5) + 2.5, -62.8),  "size": Vector3(10.0, 8.0, 1.0)},
	]
	for cap in caps:
		var sb := StaticBody3D.new()
		sb.collision_layer = 4
		sb.collision_mask = 0
		sb.position = cap["pos"]
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = cap["size"]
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


func _build_goat_trail_environment() -> void:
	# Stepping stones guiding the player's çira light along the narrow limestone goat trail
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color("#7C7A74")
	stone_mat.roughness = 0.92
	OrganicFX.apply_ground_detail(stone_mat, 0.06)
	stone_mat.vertex_color_use_as_albedo = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 19882
	var shape_rng := RandomNumberGenerator.new()
	shape_rng.seed = 198820
	var z: float = 8.2
	while z > -55.0:
		var cx: float = trail_center_x(z) + rng.randf_range(-1.1, 1.1)
		var slab := MeshInstance3D.new()
		var footprint := Vector2(rng.randf_range(0.65, 1.15), rng.randf_range(0.55, 0.95)) * shape_rng.randf_range(0.85, 1.15)
		slab.mesh = OrganicFX.flagstone_mesh(shape_rng, footprint, 0.08)
		slab.material_override = stone_mat
		slab.position = Vector3(cx, trail_y(z) + 0.015, z)
		slab.rotation_degrees = Vector3((-9.0 if z < 6.0 and z > -54.0 else 0.0) + shape_rng.randf_range(-2.0, 2.0), rng.randf_range(-24.0, 24.0), shape_rng.randf_range(-2.0, 2.0))
		env_root.add_child(slab)
		z -= rng.randf_range(1.45, 2.05)

	# Traditional Kurdish shepherd trail cairns (kevirê rê) marking the switchbacks in the mist!
	for cz in [2.5, -14.0, -28.0, -41.5, -51.5]:
		var side: float = -2.45 if int(absf(cz)) % 2 == 0 else 2.45
		var cpos := Vector3(trail_center_x(cz) + side, trail_y(cz), cz)
		_place_prop(CAIRN_SCENE, cpos, randf_range(-40.0, 40.0), Vector3(1.05, 1.05, 1.05))

	# Weathered limestone rock outcrops, windswept berû oaks, shepherd ruins & thyme shrubs flanking the trail
	for i in range(13):
		var rz: float = 4.0 - float(i) * 4.4
		var cx: float = trail_center_x(rz)
		var ry: float = trail_y(rz)
		_place_prop(ROCK_SCENE, Vector3(cx - 4.8, ry + 0.6, rz), float(i * 37), Vector3(1.5, 1.6, 1.4))
		if i % 2 == 0:
			var oak_sc: PackedScene = GNARLED_OAK_SCENE if (i % 4 == 0) else OAK_SCENE
			var oak_inst: Node3D = _place_prop(oak_sc, Vector3(cx - 5.4, ry + 0.8, rz - 1.2), float(i * 53), Vector3(1.05, 1.05, 1.05))
			_sway_nodes.append(oak_inst)
		if i % 3 == 1:
			var sh_inst: Node3D = _place_prop(SHRUB_THYME_SCENE, Vector3(cx + 2.8, ry - 0.1, rz), float(i * 61), Vector3(0.95, 0.95, 0.95))
			_sway_nodes.append(sh_inst)

	# Crumbling old shepherd stone windbreak near the searchlight crouch ledge
	_place_prop(STONE_RUIN_SCENE, Vector3(trail_center_x(-29.5) - 2.6, trail_y(-29.5), -29.5), 22.0, Vector3(1.05, 1.05, 1.05))

	# Monumental Zagros limestone cliff walls & peaks towering in the cold twilight mist
	var peaks: Array[Dictionary] = [
		{"scene": CLIFF_WALL, "pos": Vector3(-22.0, 4.0, -18.0), "rot": 82.0,  "sc": Vector3(1.8, 2.5, 1.6)},
		{"scene": CLIFF_WALL, "pos": Vector3(-20.0, 8.0, -48.0), "rot": 78.0,  "sc": Vector3(2.0, 2.8, 1.8)},
		{"scene": MTN_PEAK,   "pos": Vector3(-18.0, 8.0, -96.0), "rot": 18.0,  "sc": Vector3(2.8, 3.2, 2.4)},
		{"scene": MTN_PEAK,   "pos": Vector3(24.0, 4.0, -104.0), "rot": -24.0, "sc": Vector3(3.1, 3.4, 2.6)},
		{"scene": CLIFF_WALL, "pos": Vector3(44.0, -14.0, -24.0),"rot": -88.0, "sc": Vector3(2.4, 2.8, 2.0)},
	]
	for p in peaks:
		_place_prop(p["scene"], p["pos"], p["rot"], p["sc"])

	# Drifting cold dusk mist wisps floating up out of the eastern gorge
	var mist := GPUParticles3D.new()
	mist.name = "DuskGorgeMist"
	mist.position = Vector3(14.0, 2.0, -24.0)
	mist.amount = 24
	mist.lifetime = 12.0
	mist.preprocess = 7.0
	var mp := ParticleProcessMaterial.new()
	mp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mp.emission_box_extents = Vector3(10.0, 3.5, 32.0)
	mp.direction = Vector3(-0.25, 0.12, 0.35)
	mp.spread = 22.0
	mp.initial_velocity_min = 0.5
	mp.initial_velocity_max = 1.2
	mp.gravity = Vector3(0.0, 0.03, 0.0)
	mp.scale_min = 3.8
	mp.scale_max = 7.8
	var mg := Gradient.new()
	mg.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
	mg.colors = PackedColorArray([Color("#4B5B72", 0.0), Color("#697D96", 0.16), Color("#5D7088", 0.12), Color("#4B5B72", 0.0)])
	var mgt := GradientTexture1D.new()
	mgt.gradient = mg
	mp.color_ramp = mgt
	OrganicFX.randomize_puff_rotation(mp)
	mist.process_material = mp
	var mm := OrganicFX.soft_puff_mesh(1.6)
	mist.draw_pass_1 = mm
	env_root.add_child(mist)


## Box blockers following the windbreak's arc (radius 2.6 m, 200°–340° in Blender = valley side in Godot).
func _build_windbreak_collision(center: Vector3, yaw_deg: float = 0.0) -> void:
	var radius: float = 2.6
	var segments: int = 7
	var a0: float = deg_to_rad(200.0)
	var a1: float = deg_to_rad(340.0)
	var seg_len: float = radius * (a1 - a0) / float(segments)
	for i in segments:
		var a: float = lerpf(a0, a1, (float(i) + 0.5) / float(segments))
		# Blender (x, y) -> Godot (x, -z)
		var local := Vector3(cos(a) * radius, 0.6, -sin(a) * radius).rotated(Vector3.UP, deg_to_rad(yaw_deg))
		var sb := StaticBody3D.new()
		sb.collision_layer = 4
		sb.collision_mask = 0
		sb.position = center + local
		sb.rotation.y = a + PI * 0.5 + deg_to_rad(yaw_deg)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(seg_len + 0.05, 1.2, 0.5)
		cs.shape = box
		sb.add_child(cs)
		env_root.add_child(sb)


## The cave shell is one mesh, so its near (camera-side) wall cannot simply be hidden.
## Each mesh is split into a shadow-only copy with the original materials (keeps the
## cave's shadows intact) and a visible copy using the dithered cutaway shader, which
## opens a soft window between the camera and Avîn while she is inside the şikeft.
func _setup_cave_cutaway(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var src := mi as MeshInstance3D
		if src.mesh == null:
			continue
		var visible_copy := MeshInstance3D.new()
		visible_copy.mesh = src.mesh
		visible_copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in src.mesh.get_surface_count():
			var orig: Material = src.get_active_material(i)
			var mat := ShaderMaterial.new()
			mat.shader = CUTAWAY_SHADER
			if orig is BaseMaterial3D:
				var bm := orig as BaseMaterial3D
				mat.set_shader_parameter("albedo", bm.albedo_color)
				mat.set_shader_parameter("roughness", bm.roughness)
			visible_copy.set_surface_override_material(i, mat)
			_cave_cutaway_mats.append(mat)
		src.add_child(visible_copy)
		src.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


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


func _build_sikeft_cave_sanctuary() -> void:
	# Monumental ancient Kurdish shepherd's limestone cave (şikeft) crowning the top of the goat trail!
	var cave_z: float = -55.8
	var cave_y: float = trail_y(cave_z)
	var cave := _place_prop(CAVE_SCENE, Vector3(0.0, cave_y, cave_z), 0.0, Vector3(1.12, 1.08, 1.12))
	_setup_cave_cutaway(cave)

	# Sheltered stone hearth & refugee blankets hidden inside the cave bend
	var hearth_pos := Vector3(0.0, cave_y, -58.8)
	_place_prop(HEARTH_SCENE, hearth_pos, 0.0, Vector3(1.0, 1.0, 1.0))

	# Shepherd's dry-stone windbreak with berû brushwood and black goat-hair cloth, built against
	# the left side of the cave mouth. Kept off the camera's right-front sight line so the hearth
	# and the council stay visible.
	var windbreak_pos := Vector3(-2.9, cave_y, -54.3)
	var windbreak_yaw: float = -28.0
	_place_prop(WINDBREAK_SCENE, windbreak_pos, windbreak_yaw)
	_build_windbreak_collision(windbreak_pos, windbreak_yaw)
	_place_prop(FLEEING_BUNDLES_SCENE, Vector3(-2.8, cave_y, -60.2), 38.0)
	_place_prop(KUZE_JUGS_SCENE, Vector3(2.5, cave_y, -59.8), -45.0)
	var daye_mat_scene: PackedScene = DAYE_BEDDING_SCENE if GameState.prologue_choice == "kelim" else DAYE_SIMPLE_BLANKET_SCENE
	_place_prop(daye_mat_scene, Vector3(-2.1, cave_y, -58.4), -35.0, Vector3(0.95, 0.95, 0.95))

	# Brass çira lamp & tea tray appear warmly once Avîn sets her lamp down and wakes the cave hearth
	_cave_cira_prop = _place_prop(CIRA_LAMP_SCENE, Vector3(-0.78, cave_y, -58.1), 15.0, Vector3(1.05, 1.05, 1.05))
	_cave_cira_prop.visible = false
	_cave_tea_prop = _place_prop(TEA_TRAY_SCENE, Vector3(0.75, cave_y, -58.2), -20.0, Vector3(1.05, 1.05, 1.05))
	_cave_tea_prop.visible = false

	# Faint welcoming amber candle glow tucked deep inside the cave mouth before fire is lit
	_cave_warm_light = OmniLight3D.new()
	_cave_warm_light.name = "CaveSanctuaryLight"
	_cave_warm_light.light_color = Color("#FF9D3E")
	_cave_warm_light.light_energy = 1.4
	_cave_warm_light.omni_range = 8.5
	_cave_warm_light.position = hearth_pos + Vector3(0.0, 0.95, 0.0)
	env_root.add_child(_cave_warm_light)

	_cave_fire = FIRE_SCENE.instantiate() as FireEmitter
	_cave_fire.position = hearth_pos + Vector3(0.0, 0.10, 0.0)
	_cave_fire.base_energy = 5.2
	_cave_fire.light_range = 12.5
	_cave_fire.fire_scale = 0.48
	_cave_fire.cast_shadows = true
	_cave_fire.visible = false
	_cave_fire.set_process(false)
	env_root.add_child(_cave_fire)


func _build_searchlight() -> void:
	# Distant helicopter searchlight sweeping across the exposed mid-trail cliff bend (z = -28..-35)!
	var sl := SEARCHLIGHT_SCRIPT.new() as SearchlightSweep
	sl.name = "GorgeSearchlight"
	sl.position = Vector3(16.0, trail_y(-31.0) + 16.0, -28.0)
	sl.sweep_center = Vector3(trail_center_x(-31.0), trail_y(-31.0), -31.0)
	sl.sweep_span_x = 6.5
	sl.sweep_span_z = 7.5
	env_root.add_child(sl)


func _attach_npc_animator(npc_node: Node3D, style: String) -> HumanoidAnimator:
	var anim := HumanoidAnimator.new()
	anim.name = "NpcAnimator"
	anim.npc_idle_style = style
	npc_node.add_child(anim)
	anim.bind_to_model(npc_node)
	anim.set_look_target(avin)
	_npc_animators.append(anim)
	return anim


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
	# 1. Dayê resting briefly at the steep scree step (z = -14.5)
	var daye_step_pos := Vector3(trail_center_x(-14.5) - 1.35, trail_y(-14.5), -14.5)
	_daye_trail_node = DAYE_SCENE.instantiate() as Node3D
	_daye_trail_node.name = "DayeOnTrail"
	_daye_trail_node.position = daye_step_pos
	_daye_trail_node.rotation_degrees.y = -68.0
	npcs_root.add_child(_daye_trail_node)
	_attach_npc_animator(_daye_trail_node, "daye")
	_daye_step_zone = _add_interact_zone("HelpDayeZone", daye_step_pos + Vector3(0.9, 0.8, 0.6), 2.5, "Help Dayê over the rocky step", true, _on_help_daye_step)

	# 2. Mam Rostem scouting beside the limestone outcrop before the searchlight bend (z = -24.5)
	var rostem_scout_pos := Vector3(trail_center_x(-24.5) - 1.85, trail_y(-24.5), -24.5)
	_rostem_scout_node = ROSTEM_SCENE.instantiate() as Node3D
	_rostem_scout_node.name = "MamRostemScout"
	_rostem_scout_node.position = rostem_scout_pos
	_rostem_scout_node.rotation_degrees.y = -110.0
	npcs_root.add_child(_rostem_scout_node)
	_attach_npc_animator(_rostem_scout_node, "rostem")
	_rostem_scout_zone = _add_interact_zone("RostemScoutZone", rostem_scout_pos + Vector3(0.9, 0.9, 0.4), 2.5, "Whisper with Mam Rostem", false, _on_rostem_scout)

	# 3. Optional ancient shepherd's cairn (kevirê rê) reflection at z = -41.5
	var cairn_pos := Vector3(trail_center_x(-41.5) + 2.2, trail_y(-41.5), -41.5)
	_cairn_zone = _add_interact_zone("CairnZone", cairn_pos + Vector3(-0.7, 0.7, 0.0), 2.5, "Examine the shepherd's cairn (kevirê rê)", true, _on_examine_cairn)

	# 4. Inside the Şikeft Cave: Xaltîka Şîrîn, Bapîr Hesen, and (once hearth is lit) Dayê & Mam Rostem!
	var cave_y: float = trail_y(-58.8)

	_sirin_cave_node = SIRIN_SCENE.instantiate() as Node3D
	_sirin_cave_node.name = "SirinInCave"
	_sirin_cave_node.position = Vector3(1.55, cave_y, -59.2)
	_sirin_cave_node.rotation_degrees.y = 35.0
	npcs_root.add_child(_sirin_cave_node)
	_attach_npc_animator(_sirin_cave_node, "sirin")

	var hesen := HESEN_SCENE.instantiate() as Node3D
	hesen.name = "HesenInCave"
	hesen.position = Vector3(1.35, cave_y, -57.4)
	hesen.rotation_degrees.y = 110.0
	npcs_root.add_child(hesen)
	_attach_npc_animator(hesen, "hesen")

	_daye_cave_node = DAYE_SCENE.instantiate() as Node3D
	_daye_cave_node.name = "DayeInCave"
	_daye_cave_node.position = Vector3(-1.95, cave_y, -58.5)
	_daye_cave_node.rotation_degrees.y = -115.0
	_daye_cave_node.visible = false
	npcs_root.add_child(_daye_cave_node)
	_attach_npc_animator(_daye_cave_node, "daye")

	_rostem_cave_node = ROSTEM_SCENE.instantiate() as Node3D
	_rostem_cave_node.name = "RostemInCave"
	_rostem_cave_node.position = Vector3(-1.45, cave_y, -60.2)
	_rostem_cave_node.rotation_degrees.y = -155.0
	_rostem_cave_node.visible = false
	npcs_root.add_child(_rostem_cave_node)
	_attach_npc_animator(_rostem_cave_node, "rostem")

	# Dapîr Gulê (carried up by Mam Rostem) against the left wall, facing the hearth, with
	# Azad asleep beside her; Hêvî sits by the windbreak at the mouth, watching the dark
	# for her mother.
	var family := GuleFamily.new()
	family.name = "GuleFamilyInCave"
	family.members = [
		{"who": "gule", "pose": StrandedVillager.Pose.SIT_WALL, "at": GULE_CAVE_POS, "face": -58.0},
		{"who": "azad", "pose": StrandedVillager.Pose.LIE_SIDE, "at": Vector3(-3.0, cave_y, -55.9), "face": -150.0},
		{"who": "hevi", "pose": StrandedVillager.Pose.SIT_WALL, "at": Vector3(-1.7, cave_y, -55.3), "face": 175.0},
	]
	npcs_root.add_child(family)

	# Quiet moments by the fire once it is lit: Xaltîka Şîrîn, and Dapîr Gulê with the children.
	_sirin_cave_zone = _add_interact_zone("SirinCaveZone", Vector3(2.05, cave_y + 0.9, -58.9), 1.6, "Sit with Xaltîka Şîrîn", false, _on_sit_with_sirin)
	_sirin_cave_zone.available = false
	_gule_cave_zone = _add_interact_zone("GuleCaveZone", GULE_CAVE_POS + Vector3(0.75, 0.9, -0.2), 1.5, "Sit with Dapîr Gulê and the children", false, _on_sit_with_gule)
	_gule_cave_zone.available = false

	# Cave hearth interaction to set down the çira & light the hidden fire
	_cave_hearth_zone = _add_interact_zone("CaveHearthZone", Vector3(0.0, cave_y + 0.7, -58.6), 2.5, "Light the sheltered cave hearth", true, _on_light_cave_hearth)
	# Final Act I council interaction with Mam Rostem (activates once the cave hearth is lit!)
	_rostem_cave_zone = _add_interact_zone("CaveCouncilZone", Vector3(-1.1, cave_y + 0.9, -59.6), 2.6, "Join the cave council", false, _on_cave_council)
	_rostem_cave_zone.available = false


func _add_trail_trigger(tname: String, z_pos: float, callback: Callable) -> void:
	var area := Area3D.new()
	area.name = tname
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = Vector3(trail_center_x(z_pos), trail_y(z_pos) + 1.5, z_pos)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(9.0, 4.0, 2.2)
	cs.shape = box
	area.add_child(cs)
	var fired: Array[bool] = [false]
	area.body_entered.connect(func(body: Node3D) -> void:
		if body == avin and not fired[0]:
			fired[0] = true
			callback.call()
	)
	interactables_root.add_child(area)


func _build_trail_triggers() -> void:
	_add_trail_trigger("HelicopterSwellTrigger", -25.5, func() -> void:
		AudioManager.set_chapter2_mix(0.05, 0.75, false)
		hud.show_whisper("Mam Rostem", "#8E9683", "Rotors over the gorge—cover the flame, Avîn! (F)", 6.0)
	)
	_add_trail_trigger("ExposedLedgeCheckTrigger", -31.5, func() -> void:
		if not GameState.is_cira_covered and not _searchlight_warned:
			_searchlight_warned = true
			hud.show_whisper("Mam Rostem", "#8E9683", "Shield the flame! Keep to the cliff shadow! (F)", 5.5)
		elif GameState.is_cira_covered:
			hud.show_whisper("Mam Rostem", "#8E9683", "Good—stay dark and steady. The beam is passing below us.", 5.0)
	)
	_add_trail_trigger("PastSearchlightTrigger", -39.5, func() -> void:
		AudioManager.set_chapter2_mix(0.05, 0.25, false)
		hud.show_whisper("Avîn", "#2E7485", "The rotors are fading south. You can uncover the çira (F)—the şikeft mouth is just ahead.", 5.5)
	)
	_add_trail_trigger("CaveMouthTrigger", -53.8, func() -> void:
		_entered_cave = true
		AudioManager.set_chapter2_mix(0.25, 0.0, true)
		if GameState.is_cira_covered:
			GameState.set_cira_covered(false)
		if not GameState.cave_fire_lit:
			GameState.set_objective("Light the sheltered hearth inside the şikeft.")
	)


func _process(delta: float) -> void:
	_env_time += delta
	for anim in _npc_animators:
		anim.update_npc_idle(delta)
	for i in range(_sway_nodes.size()):
		var n: Node3D = _sway_nodes[i]
		if is_instance_valid(n):
			n.rotation.z = sin(_env_time * 1.55 + float(i) * 0.7) * 0.025

	# Smoothly transition elevated camera down into intimate cave framing when Avîn enters the şikeft!
	var in_cave_now: bool = avin != null and avin.global_position.z < -53.0
	var target_off: Vector3 = _cave_cam_offset if in_cave_now else _default_cam_offset
	camera_rig.follow_offset = camera_rig.follow_offset.lerp(target_off, clampf(delta * 2.4, 0.0, 1.0))
	_update_cave_cutaway(delta)

	if _cave_warm_light != null:
		var base_e: float = 2.6 if GameState.cave_fire_lit else 1.35
		_cave_warm_light.light_energy = base_e + sin(_env_time * 5.2) * 0.22


func _on_cira_covered_changed(covered: bool) -> void:
	if covered:
		hud.show_whisper("Avîn", "#2E7485", "Çira lamp shielded beneath your shawl. (F to uncover)", 2.8)
	else:
		hud.show_whisper("Avîn", "#2E7485", "Çira flame uncovered. (F to shield)", 2.8)


func _on_opening_card_finished() -> void:
	dialogue_box.start_dialogue("trail_opening")


func _on_nearest_interactable_changed(interactable: Node) -> void:
	if interactable != null and interactable.has_method("get_prompt_text"):
		hud.show_interact_prompt(String(interactable.call("get_prompt_text")))
	else:
		hud.hide_interact_prompt()


func _on_help_daye_step() -> void:
	hud.hide_interact_prompt()
	GameState.helped_daye_trail = true
	avin.play_interaction("offer_warmth", _daye_trail_node.global_position, true, false)
	AudioManager.play_choice_chime()
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
	if GameState.has_tea:
		dialogue_box.start_dialogue("help_daye_step_tea")
	else:
		dialogue_box.start_dialogue("help_daye_step")


func _on_rostem_scout() -> void:
	hud.hide_interact_prompt()
	avin.play_interaction("greet_talk", _rostem_scout_node.global_position, false, false)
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
			AudioManager.play_choice_chime()
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true),
		func() -> void:
			dialogue_box.start_dialogue("sikeft_light_hearth")
	)


func _activate_cave_sanctuary_visuals(instant: bool) -> void:
	avin.set_holding_cira(false)
	if _cave_fire != null:
		_cave_fire.visible = true
		_cave_fire.set_process(true)
	if _cave_cira_prop != null:
		_cave_cira_prop.visible = true
	if _cave_tea_prop != null:
		_cave_tea_prop.visible = true
	if _daye_trail_node != null:
		_daye_trail_node.visible = false
	if _rostem_scout_node != null:
		_rostem_scout_node.visible = false
	if _daye_cave_node != null:
		_daye_cave_node.visible = true
	if _rostem_cave_node != null:
		_rostem_cave_node.visible = true
	if _cave_hearth_zone != null:
		_cave_hearth_zone.available = false
	if _rostem_cave_zone != null:
		_rostem_cave_zone.available = true
	if _sirin_cave_zone != null:
		_sirin_cave_zone.available = true
	if _gule_cave_zone != null:
		_gule_cave_zone.available = true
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
		AudioManager.play_choice_chime()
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


func _on_cave_council() -> void:
	hud.hide_interact_prompt()
	avin.play_interaction("kneel_listen", _rostem_cave_node.global_position, true, false)
	dialogue_box.start_dialogue("sikeft_council")


func _on_dialogue_choice_selected(choice_id: String) -> void:
	if choice_id == "border_pass" or choice_id == "wait_neighbors":
		GameState.chapter2_choice = choice_id
		GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)


func _on_dialogue_finished(node_id: String) -> void:
	avin.release_interaction_hold()
	match node_id:
		"trail_opening":
			GameState.set_objective("Lead Dayê uphill along the stone cairns. Press F to cover your çira.")
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		"help_daye_step", "help_daye_step_tea":
			GameState.set_objective("Continue uphill toward Mam Rostem and the şikeft.")
		"sikeft_light_hearth":
			GameState.set_objective("Speak with Mam Rostem and Dayê around the cave hearth.")
		"council_border_pass", "council_wait_neighbors":
			chapter_transition.play_chapter2_ending(GameState.chapter2_choice)


func _on_resume_explore() -> void:
	GameState.set_objective("Act I Complete — Rest inside the şikeft or press I to inspect keepsakes.")

