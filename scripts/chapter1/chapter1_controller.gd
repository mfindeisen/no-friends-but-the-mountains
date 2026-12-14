extends ChapterBase
class_name Chapter1Controller

## Act I — Chapter I: The Ridge
## Explorable high Zagros limestone ledge hub beside a wide rushing snowmelt
## mountain river and framed by towering mist-shrouded Zagros mountain peaks.

const DAYE_SCENE: PackedScene = preload("res://assets/models/daye.glb")
const SIRIN_SCENE: PackedScene = preload("res://assets/models/xaltika_sirin.glb")
const ROSTEM_SCENE: PackedScene = preload("res://assets/models/mam_rostem.glb")
const HESEN_SCENE: PackedScene = preload("res://assets/models/bapir_hesen.glb")
const CEHTER_SCENE: PackedScene = preload("res://assets/models/cehter_thyme_bundle.glb")
const TIZBI_SCENE: PackedScene = preload("res://assets/models/carved_tizbi.glb")
const SHELTER_SCENE: PackedScene = preload("res://assets/models/lean_to_shelter.glb")
const CAMPFIRE_SCENE: PackedScene = preload("res://assets/models/campfire_caydan.glb")
const FIREWOOD_SCENE: PackedScene = preload("res://assets/models/firewood_bundle.glb")
const KELIM_SCENE: PackedScene = preload("res://assets/models/kelim_rolled.glb")
const OAK_SCENE: PackedScene = preload("res://assets/models/beru_oak.glb")
const ROCK_SCENE: PackedScene = preload("res://assets/models/limestone_rock.glb")
const WALL_SCENE: PackedScene = preload("res://assets/models/dry_stone_wall.glb")
const MTN_PEAK: PackedScene = preload("res://assets/models/zagros_mountain_peak.glb")
const CLIFF_WALL: PackedScene = preload("res://assets/models/zagros_cliff_wall.glb")
const TUFT_SCENE: PackedScene = preload("res://assets/models/cozy_foliage_tuft.glb")
const FLOWER_SCENE: PackedScene = preload("res://assets/models/mountain_flowers.glb")
const STEPPING_STONES_SCENE: PackedScene = preload("res://assets/models/river_stepping_stones.glb")
## Stepping-stone river ford: across the mountain stream at z = 1.5, linking both banks.
const CROSSING_X: float = -12.6
const CROSSING_Z: float = 1.5
## Walkable surface profile across the stepping stones (local x from CROSSING_X, world y).
const CROSSING_PROFILE: Array[Vector2] = [
	Vector2(-3.55, -0.18),
	Vector2(-2.55, -0.36),
	Vector2(-1.62, -0.48),
	Vector2( 0.00, -0.49),
	Vector2( 1.78, -0.47),
	Vector2( 2.64, -0.35),
	Vector2( 3.55, -0.16),
]
const BREAD_STATION_SCENE: PackedScene = preload("res://assets/models/kurdish_bread_station.glb")
const TEA_TRAY_SCENE: PackedScene = preload("res://assets/models/kurdish_tea_tray.glb")
const DAYE_BEDDING_SCENE: PackedScene = preload("res://assets/models/daye_bedding_cushions.glb")
const DAYE_SIMPLE_BLANKET_SCENE: PackedScene = preload("res://assets/models/daye_simple_blanket.glb")
const HANGING_KELIM_SCENE: PackedScene = preload("res://assets/models/hanging_kelim_rug.glb")
const CIRA_LAMP_SCENE: PackedScene = preload("res://assets/models/kurdish_cira_lamp.glb")
const KUZE_JUGS_SCENE: PackedScene = preload("res://assets/models/copper_kuze_jugs.glb")
const FLEEING_BUNDLES_SCENE: PackedScene = preload("res://assets/models/fleeing_bundles_suitcase.glb")
const CAMP_TARP_SCENE: PackedScene = preload("res://assets/models/camp_tarp_shelter.glb")
const GNARLED_OAK_SCENE: PackedScene = preload("res://assets/models/zagros_oak_gnarled.glb")
const PISTACHIO_SCENE: PackedScene = preload("res://assets/models/zagros_pistachio_scrub.glb")
const JUNIPER_SCENE: PackedScene = preload("res://assets/models/zagros_juniper_ledge.glb")
const DEADWOOD_SCENE: PackedScene = preload("res://assets/models/zagros_deadwood_branches.glb")
const SHRUB_THYME_SCENE: PackedScene = preload("res://assets/models/zagros_shrub_thyme.glb")
const STONE_RUIN_SCENE: PackedScene = preload("res://assets/models/stone_ruin_arch.glb")

const RIVER_SHADER: Shader = preload("res://assets/shaders/alpine_river.gdshader")
const FIRE_SCENE: PackedScene = preload("res://scenes/prologue/FireEmitter.tscn")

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
var _hesen_pos: Vector3 = Vector3.ZERO
var _gule_pos: Vector3 = Vector3.ZERO
## Çira lamps that stay cold by day and are lit when the dusk falls: {lamp, light}.
var _dusk_lamps: Array[Dictionary] = []


func _ready() -> void:
	var is_loading: bool = GameState.has_pending_load()
	if not is_loading:
		GameState.start_chapter1_state()

	_build_ridge_terrain()
	_build_ridge_boundaries()
	_build_camp_and_environment()
	_build_cozy_ridge_details()
	_build_mountain_river()
	_build_zagros_mountains()
	_build_npcs_and_interactables()
	WorldStyle.stylize(self)

	avin.set_carrying_kelim(false)
	avin.set_cold_breath(true)
	_connect_common_signals()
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
		chapter_transition.play_opening_card("Act I  ·  Chapter I", "The Ridge", "The ledge above the valley, next morning")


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


func _build_ridge_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var x_min: float = -36.0
	var x_max: float = 26.0
	var z_min: float = -28.0
	var z_max: float = 20.0
	var cols: int = 52
	var rows: int = 38

	var verts: Array[Vector3] = []
	var colors: Array[Color] = []

	for r in range(rows + 1):
		var vz: float = lerpf(z_max, z_min, float(r) / float(rows))
		for c in range(cols + 1):
			var vx: float = lerpf(x_min, x_max, float(c) / float(cols))
			var vy: float = ridge_y(vx, vz)

			# Steep eastern canyon drop-off past x > 14.0
			if vx > 14.0:
				vy -= (vx - 14.0) * 1.65
			# Steep western cliff wall rising beyond the explorable west terrace (x < -24.2)
			if vx < -24.2:
				vy += (-24.2 - vx) * 1.05
			# Rugged northern rocky ridge rising behind the beru grove
			if vz < -17.5:
				vy += (-17.5 - vz) * 0.72

			verts.append(Vector3(vx, vy, vz))

			# Sun-baked Iraqi Kurdistan limestone, buff earth, and marl bands (late summer / early autumn).
			var limestone := Color("#C4BBA9")
			var ochre := Color("#B2A189")
			var marl := Color("#9E8E76")
			var dry_lichen := Color("#838068")
			var bank_stone := Color("#92897B")

			var camp_dist: float = Vector2(vx - 0.5, vz - 2.0).length()
			var path_t: float = clampf(1.0 - camp_dist / 10.5, 0.0, 1.0)
			var col: Color = limestone.lerp(ochre, path_t * 0.65)

			var slope_zone: float = clampf((-vz - 2.5) / 9.0, 0.0, 1.0) * clampf(1.0 - absf(vx + 3.0) / 13.0, 0.0, 1.0)
			col = col.lerp(marl, slope_zone * 0.55)

			# Dry weathered limestone slabs along the stream banks, with only sparse muted olive-lichen
			var dx_river: float = absf(vx - (-12.6))
			if dx_river < 4.5:
				var wet_t: float = clampf(1.0 - dx_river / 4.5, 0.0, 1.0)
				col = col.lerp(bank_stone, wet_t * 0.68)
			elif dx_river < 6.2:
				col = col.lerp(dry_lichen, 0.30)

			if vx > 14.0:
				col = col.darkened(0.22)
			# Wildness for GroundKit: the trampled camp floor and stream bed stay bare,
			# open limestone ledges carry dry late-summer tufts and scree.
			var wild: float = clampf(1.0 - path_t * 1.35, 0.0, 1.0)
			if dx_river < 2.6:
				wild *= 0.15
			col.a = wild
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
	# Overcast late-summer morning ledge: dry sun-baked limestone & buff earth,
	# sparse parched steppe grass on flat open ground.
	mesh.surface_set_material(0, GroundKit.terrain_material({
		"grass_color": Color("#827B58"),
		"grass_amount": 0.42,
		"dark_mul": Vector3(0.86, 0.84, 0.80),
		"light_mul": Vector3(1.06, 1.04, 0.99),
		"macro_size": 13.0,
	}))
	_ground = GroundKit.Grid.new(x_min, x_max, z_min, z_max, cols, rows, verts, colors)
	_scatter_ground_life()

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


## Dry late-summer steppe grass and thorny cushions across the open limestone ledge;
## a noticeably greener, denser narrow riparian band along the snowmelt stream banks;
## fractured pale limestone pebbles and talus scree along the stream and cliff bases.
func _scatter_ground_life() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1989
	# 1. Open semi-arid limestone forest-steppe: parched straw-tan, bleached-gold & thorny scrub
	GroundKit.scatter_tufts(env_root, _ground, rng, 2100, [
		[GroundKit.Tuft.DRY_GRASS, 6.5, Color("#B8A47A")],
		[GroundKit.Tuft.DRY_GRASS, 2.5, Color("#C4B28A")],
		[GroundKit.Tuft.GRASS, 1.4, Color("#6E7554")],
		[GroundKit.Tuft.THORN, 2.4, Color("#8E886D")],
	])
	# 2. Narrow riparian green band along the snowmelt stream (x = -12.6, banks at 1.9..5.6m)
	var riparian_band := func(x: float, z: float) -> float:
		var d: float = absf(x - (-12.6))
		if d < 1.9 or d > 5.8:
			return 0.0
		var t: float = 1.0 - absf(d - 3.4) / 2.4
		return clampf(t, 0.0, 1.0) * (0.35 + 0.65 * _ground.wild_at(x, z))
	GroundKit.scatter_tufts(env_root, _ground, rng, 650, [
		[GroundKit.Tuft.GRASS, 5.2, Color("#64744F")],
		[GroundKit.Tuft.GRASS, 2.4, Color("#768463")],
		[GroundKit.Tuft.FLOWERS, 2.2, Color("#7F8A73")], # wild cehter & dusty-lavender stream herbs
		[GroundKit.Tuft.DRY_GRASS, 1.2, Color("#9F9670")],
	], riparian_band, Vector2(0.36, 0.58), 0.78, 6, 0.65)
	var near_river_or_cliff := func(x: float, z: float) -> float:
		var r: float = clampf(1.0 - (absf(x + 12.6) - 1.8) / 4.0, 0.0, 1.0)
		var west_talus: float = clampf((-x - 19.0) / 5.0, 0.0, 1.0)
		var north_talus: float = clampf((-z - 12.0) / 6.0, 0.0, 1.0)
		return clampf(maxf(r, maxf(west_talus, north_talus)), 0.0, 1.0)
	GroundKit.scatter_pebbles(env_root, _ground, rng, 1500, [Color("#CFC6B6"), Color("#BEB3A0"), Color("#C7B599"), Color("#A59987")],
		func(x: float, z: float) -> float: return 0.22 + 0.78 * near_river_or_cliff.call(x, z))


func _build_ridge_boundaries() -> void:
	# Keep Avin safely on the east camp ridge, across the stepping-stone ford (z = 0.3..2.7),
	# and along the explorable western mossy limestone terrace!
	var bounds: Array[Dictionary] = [
		{"pos": Vector3(13.6, 3.0, -3.0),   "size": Vector3(1.0, 10.0, 36.0)},  # East cliff drop
		{"pos": Vector3(0.0, 3.0, -17.0),   "size": Vector3(32.0, 10.0, 1.0)},  # North ridge wall
		{"pos": Vector3(0.0, 3.0, 11.5),    "size": Vector3(32.0, 10.0, 1.0)},  # South ridge edge
		# East riverbank safety wall — split cleanly around the stepping-stone crossing (z = 0.3..2.7)!
		{"pos": Vector3(-9.2, 3.0, -8.9),   "size": Vector3(0.8, 10.0, 18.2)},
		{"pos": Vector3(-9.2, 3.0, 7.6),    "size": Vector3(0.8, 10.0, 9.6)},
		# West riverbank safety wall — split cleanly around the west crossing landing (z = 0.3..2.7)!
		{"pos": Vector3(-16.0, 3.0, -8.9),  "size": Vector3(0.8, 10.0, 18.2)},
		{"pos": Vector3(-16.0, 3.0, 7.6),   "size": Vector3(0.8, 10.0, 9.6)},
		# River crossing side safety walls so Avin stays on the stepping stones and cannot slip into the rapids
		{"pos": Vector3(-12.6, 2.2, 0.25),  "size": Vector3(7.4, 5.0, 0.35)},
		{"pos": Vector3(-12.6, 2.2, 2.75),  "size": Vector3(7.4, 5.0, 0.35)},
		# Outer West Terrace bounds (x = -23.6, z = -9.6 .. +8.0)
		{"pos": Vector3(-23.6, 3.0, -0.8),  "size": Vector3(1.0, 10.0, 20.0)},
		{"pos": Vector3(-19.8, 3.0, -9.8),  "size": Vector3(9.0, 10.0, 1.0)},
		{"pos": Vector3(-19.8, 3.0, 8.2),   "size": Vector3(9.0, 10.0, 1.0)},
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

	# Walkable stepping-stone crossing surface (layer 1 = walkable & click-to-move).
	# Runs smoothly across the flat tops of the river stones and tapers slightly under
	# both banks so Avîn walks onto and across them without snagging on any ledge.
	var ford_body := StaticBody3D.new()
	ford_body.name = "RiverSteppingStonesPath"
	ford_body.collision_layer = 1
	ford_body.collision_mask = 0
	var thickness: float = 0.3
	var pts: Array[Vector2] = []
	pts.append(Vector2(CROSSING_X - 4.6, ridge_y(CROSSING_X - 4.6, CROSSING_Z) - 0.08))
	for p in CROSSING_PROFILE:
		pts.append(Vector2(CROSSING_X + p.x, p.y))
	pts.append(Vector2(CROSSING_X + 4.6, ridge_y(CROSSING_X + 4.6, CROSSING_Z) - 0.08))
	for i in range(pts.size() - 1):
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[i + 1]
		var seg: Vector2 = p1 - p0
		var ang: float = atan2(seg.y, seg.x)
		var normal := Vector2(-sin(ang), cos(ang))
		var mid: Vector2 = (p0 + p1) * 0.5 - normal * thickness * 0.5
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(seg.length() + 0.14, thickness, 2.35)
		cs.shape = box
		cs.position = Vector3(mid.x, mid.y, CROSSING_Z)
		cs.rotation.z = ang
		ford_body.add_child(cs)
	env_root.add_child(ford_body)


func _build_camp_and_environment() -> void:
	# --- Daye's Lean-to Shelter ---
	var shelter_pos := Vector3(-5.6, ridge_y(-5.6, 3.8), 3.8)
	_place_prop(SHELTER_SCENE, shelter_pos, -135.0, Vector3(1.05, 1.05, 1.05), Vector3(3.6, 2.2, 1.2))
	if GameState.prologue_choice == "kelim":
		_place_prop(KELIM_SCENE, Vector3(-4.7, ridge_y(-4.7, 4.3), 4.3), 38.0)

	# --- Central Stone Campfire Ring & Stacked Metal Caydan ---
	var fire_pos := Vector3(1.8, ridge_y(1.8, 2.2), 2.2)
	_place_prop(CAMPFIRE_SCENE, fire_pos, -25.0, Vector3.ONE, Vector3(1.5, 0.7, 1.5))

	_dying_ember_light = OmniLight3D.new()
	_dying_ember_light.name = "DyingEmbers"
	_dying_ember_light.light_color = Color("#C44B1E")
	_dying_ember_light.light_energy = 0.85
	_dying_ember_light.omni_range = 4.5
	_dying_ember_light.position = fire_pos + Vector3(0.0, 0.45, 0.0)
	env_root.add_child(_dying_ember_light)

	_revived_fire = FIRE_SCENE.instantiate() as FireEmitter
	_revived_fire.position = fire_pos + Vector3(0.0, 0.08, 0.0)
	_revived_fire.base_energy = 5.4
	_revived_fire.light_range = 13.0
	_revived_fire.fire_scale = 0.58
	_revived_fire.cast_shadows = true
	_revived_fire.visible = false
	_revived_fire.set_process(false)
	env_root.add_child(_revived_fire)

	# Cozy curling tea steam rising from the stacked metal caydan teapot!
	_caydan_steam = GPUParticles3D.new()
	_caydan_steam.name = "CaydanSteam"
	_caydan_steam.position = fire_pos + Vector3(0.75, 0.54, 0.25)
	_caydan_steam.amount = 14
	_caydan_steam.lifetime = 2.4
	_caydan_steam.preprocess = 1.5
	var st_proc := ParticleProcessMaterial.new()
	st_proc.direction = Vector3(0.1, 1.0, -0.05)
	st_proc.spread = 16.0
	st_proc.initial_velocity_min = 0.28
	st_proc.initial_velocity_max = 0.55
	st_proc.gravity = Vector3(0.15, 0.08, 0.0)
	st_proc.scale_min = 0.14
	st_proc.scale_max = 0.36
	var st_grad := Gradient.new()
	st_grad.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	st_grad.colors = PackedColorArray([Color("#F2ECE2", 0.0), Color("#F0ECE4", 0.42), Color("#DCE4EA", 0.0)])
	var st_tex := GradientTexture1D.new()
	st_tex.gradient = st_grad
	st_proc.color_ramp = st_tex
	OrganicFX.randomize_puff_rotation(st_proc)
	_caydan_steam.process_material = st_proc
	_caydan_steam.draw_pass_1 = OrganicFX.soft_puff_mesh(0.6)
	_caydan_steam.emitting = false
	env_root.add_child(_caydan_steam)

	# --- Northern Beru Dwarf Oak Grove & Far-Bank Oaks (mixed standard & windswept gnarled variants!) ---
	var oak_spots: Array[Dictionary] = [
		{"scene": GNARLED_OAK_SCENE, "pos": Vector3(-3.8, ridge_y(-3.8, -12.8), -12.8),  "rot": 15.0,  "sc": Vector3(1.12, 1.12, 1.12), "blk": Vector3(0.9, 3.0, 0.9)},
		{"scene": OAK_SCENE,         "pos": Vector3(1.8, ridge_y(1.8, -13.6), -13.6),    "rot": -42.0, "sc": Vector3(1.25, 1.2, 1.25),  "blk": Vector3(0.9, 3.0, 0.9)},
		{"scene": GNARLED_OAK_SCENE, "pos": Vector3(6.2, ridge_y(6.2, -11.4), -11.4),    "rot": 70.0,  "sc": Vector3(1.05, 1.08, 1.05), "blk": Vector3(0.9, 3.0, 0.9)},
		{"scene": OAK_SCENE,         "pos": Vector3(-23.2, ridge_y(-23.2, -7.8), -7.8), "rot": -25.0, "sc": Vector3(1.25, 1.2, 1.25), "blk": Vector3(1.0, 3.0, 1.0)},
		{"scene": GNARLED_OAK_SCENE, "pos": Vector3(-22.8, ridge_y(-22.8, 6.2), 6.2),   "rot": 48.0,  "sc": Vector3(1.18, 1.18, 1.18),"blk": Vector3(1.0, 3.0, 1.0)},
	]
	for op in oak_spots:
		var oak_inst: Node3D = _place_prop(op["scene"], op["pos"], op["rot"], op["sc"], op["blk"])
		_sway_nodes.append(oak_inst)

	var wood_pos := Vector3(0.8, ridge_y(0.8, -11.4), -11.4)
	_firewood_prop = _place_prop(FIREWOOD_SCENE, wood_pos, 26.0, Vector3(1.15, 1.15, 1.15))

	# Fallen dry oak deadwood collecting naturally beneath the northern berû oaks & rock overhangs
	var deadwood_spots: Array[Dictionary] = [
		{"pos": Vector3(-2.6, ridge_y(-2.6, -12.1), -12.1), "rot": 18.0,  "sc": Vector3(0.95, 0.95, 0.95)},
		{"pos": Vector3(4.8, ridge_y(4.8, -12.2), -12.2),   "rot": -64.0, "sc": Vector3(1.05, 1.0, 1.05)},
		{"pos": Vector3(-5.2, ridge_y(-5.2, -14.2), -14.2), "rot": 112.0, "sc": Vector3(0.90, 0.90, 0.90)},
		{"pos": Vector3(-21.8, ridge_y(-21.8, 5.6), 5.6),   "rot": -28.0, "sc": Vector3(0.92, 0.92, 0.92)},
	]
	for dw in deadwood_spots:
		_place_prop(DEADWOOD_SCENE, dw["pos"], dw["rot"], dw["sc"])

	# Speckled forest-steppe secondary flora: wild pistachio scrub & hardy ledge juniper on rocky rims
	var steppe_scrub: Array[Dictionary] = [
		{"scene": PISTACHIO_SCENE, "pos": Vector3(8.8, ridge_y(8.8, -9.8), -9.8),     "rot": 22.0,  "sc": Vector3(0.92, 0.92, 0.92)},
		{"scene": PISTACHIO_SCENE, "pos": Vector3(-7.6, ridge_y(-7.6, -11.2), -11.2), "rot": -55.0, "sc": Vector3(0.88, 0.88, 0.88)},
		{"scene": PISTACHIO_SCENE, "pos": Vector3(-21.6, ridge_y(-21.6, -1.8), -1.8), "rot": 110.0, "sc": Vector3(0.96, 0.92, 0.96)},
		{"scene": JUNIPER_SCENE,   "pos": Vector3(10.4, ridge_y(10.4, 4.6), 4.6),     "rot": -85.0, "sc": Vector3(0.95, 0.95, 0.95)},
		{"scene": JUNIPER_SCENE,   "pos": Vector3(9.8, ridge_y(9.8, -11.4), -11.4),   "rot": 35.0,  "sc": Vector3(1.0, 1.0, 1.0)},
		{"scene": JUNIPER_SCENE,   "pos": Vector3(-22.0, ridge_y(-22.0, 2.2), 2.2),   "rot": 145.0, "sc": Vector3(0.90, 0.90, 0.90)},
	]
	for ss in steppe_scrub:
		var ss_inst: Node3D = _place_prop(ss["scene"], ss["pos"], ss["rot"], ss["sc"])
		_sway_nodes.append(ss_inst)

	# --- Stepped Limestone Rocks & Windbreak Wall ---
	var rock_spots: Array[Dictionary] = [
		{"pos": Vector3(-6.8, ridge_y(-6.8, -15.8), -15.8), "rot": 12.0,  "sc": Vector3(2.4, 2.3, 1.8)},
		{"pos": Vector3(3.6, ridge_y(3.6, -15.5), -15.5),   "rot": -48.0, "sc": Vector3(2.2, 2.5, 1.9)},
		{"pos": Vector3(10.8, ridge_y(10.8, -12.0), -12.0), "rot": 60.0,  "sc": Vector3(1.7, 1.6, 1.5)},
		{"pos": Vector3(9.5, ridge_y(9.5, 8.8), 8.8),       "rot": -15.0, "sc": Vector3(1.5, 1.4, 1.4)},
		{"pos": Vector3(-5.8, ridge_y(-5.8, 10.5), 10.5),   "rot": 40.0,  "sc": Vector3(1.4, 1.2, 1.3)},
	]
	for rp in rock_spots:
		_place_prop(ROCK_SCENE, rp["pos"], rp["rot"], rp["sc"], Vector3(2.4, 2.0, 2.0))

	_place_prop(WALL_SCENE, Vector3(-7.4, ridge_y(-7.4, 1.6), 1.6), 75.0)

	# Distant faint smoke plume rising far below in the valley
	var valley_smoke := GPUParticles3D.new()
	valley_smoke.name = "DistantValleySmoke"
	valley_smoke.position = Vector3(28.0, -16.0, -8.0)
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
	proc.color = Color("#6C737A", 0.3)
	OrganicFX.randomize_puff_rotation(proc)
	valley_smoke.process_material = proc
	valley_smoke.draw_pass_1 = OrganicFX.soft_puff_mesh(1.8)
	env_root.add_child(valley_smoke)


func _build_cozy_ridge_details() -> void:
	# Natural Zagros limestone stepping-stone ford across the rushing snowmelt river
	_place_prop(STEPPING_STONES_SCENE, Vector3(CROSSING_X, 0.0, CROSSING_Z), 0.0, Vector3.ONE)

	# === ISLAND 1 OF "ZERBRECHLICHE WÄRME": Dayê's Makeshift Sanctuary (1988 Plausible!) ===
	# Reflects Avin's actual Prologue choice: ornate kelîm bedding ONLY if Avin carried the kelîm uphill;
	# otherwise a humble weathered wool refugee blanket (and no tembûr carried up during flight).
	var bedding_scene: PackedScene = DAYE_BEDDING_SCENE if GameState.prologue_choice == "kelim" else DAYE_SIMPLE_BLANKET_SCENE
	_place_prop(bedding_scene, Vector3(-5.15, ridge_y(-5.15, 3.85), 3.85), -132.0, Vector3(1.05, 1.05, 1.05))
	_place_prop(FLEEING_BUNDLES_SCENE, Vector3(-6.45, ridge_y(-6.45, 3.05), 3.05), -68.0, Vector3(1.0, 1.0, 1.0))
	# Brass çira on the stone beside Dayê's lean-to: cold by day (nobody burns oil in
	# daylight at a hiding place); it is lit when the dusk falls.
	_add_unlit_lamp(Vector3(-4.15, ridge_y(-4.15, 4.35), 4.35), 25.0, 1.1, 1.65, 5.8, true)

	# === ISLAND 2 OF "ZERBRECHLICHE WÄRME": Xaltîka Şîrîn's Campfire Hearth ===
	# Unlit iron sêl & wooden kneading board with raw dough; tea tray appears once the fire is restored!
	_place_prop(BREAD_STATION_SCENE, Vector3(2.85, ridge_y(2.85, 2.55), 2.55), -145.0, Vector3(1.08, 1.08, 1.08))
	_tea_tray_node = _place_prop(TEA_TRAY_SCENE, Vector3(1.92, ridge_y(1.92, 3.28), 3.28), 22.0, Vector3(1.12, 1.12, 1.12))
	_tea_tray_node.visible = GameState.fire_restored
	# Copper & earthen kûze water jugs beside the hearth & river bank
	_place_prop(KUZE_JUGS_SCENE, Vector3(3.75, ridge_y(3.75, 1.85), 1.85), -45.0, Vector3(1.05, 1.05, 1.05))
	_place_prop(KUZE_JUGS_SCENE, Vector3(-7.45, ridge_y(-7.45, -5.85), -5.85), 55.0, Vector3(0.95, 0.95, 0.95))
	# Brass çira resting beside the campfire stones, lit at dusk from the fire.
	_add_unlit_lamp(Vector3(0.92, ridge_y(0.92, 2.68), 2.68), -18.0, 1.05, 1.25, 4.6, true)

	# === QUIET SOLIDARITY IN EXILE: Neighboring Refugee Shelter & Hardy High-Alpine Zagros Terrain ===
	_place_prop(CAMP_TARP_SCENE, Vector3(7.1, ridge_y(7.1, -7.8), -7.8), -32.0, Vector3(1.0, 1.0, 1.0), Vector3(3.0, 1.9, 2.0))
	_place_prop(HANGING_KELIM_SCENE, Vector3(8.55, ridge_y(8.55, -7.3), -7.3), -122.0, Vector3(1.0, 1.0, 1.0))
	_place_prop(FLEEING_BUNDLES_SCENE, Vector3(6.2, ridge_y(6.2, -6.2), -6.2), 38.0, Vector3(1.0, 1.0, 1.0))
	# Old weathered shepherd stone walls & hardy windswept berû oak (no valley pomegranate trees or village fountains up here!)
	_place_prop(STONE_RUIN_SCENE, Vector3(10.0, ridge_y(10.0, -5.8), -5.8), -108.0, Vector3(1.08, 1.08, 1.08), Vector3(1.8, 1.2, 1.2))
	_place_prop(STONE_RUIN_SCENE, Vector3(7.4, ridge_y(7.4, 8.2), 8.2), 28.0, Vector3(1.05, 1.0, 1.05), Vector3(1.8, 1.2, 1.2))
	_place_prop(ROCK_SCENE, Vector3(-8.4, ridge_y(-8.4, 5.2), 5.2), 34.0, Vector3(1.15, 1.05, 1.10), Vector3(1.4, 1.4, 1.4))
	var south_oak: Node3D = _place_prop(GNARLED_OAK_SCENE, Vector3(-5.2, ridge_y(-5.2, 9.4), 9.4), 45.0, Vector3(0.92, 0.92, 0.92))
	_sway_nodes.append(south_oak)

	# No torches on the ridge: people hiding from the valley road do not burn them.
	# The only warm light by day is the fire Avîn helps to revive.

	# === WEST BANK TERRACE (Across the Stepping Stones): Wild Cehter Thyme, Shepherd's Ruin & Tizbî Keepsake ===
	# Old mossy shepherd's dry-stone ruin with the carved olive-wood tizbî tucked on its stones
	_place_prop(STONE_RUIN_SCENE, Vector3(-21.2, ridge_y(-21.2, -5.4), -5.4), 52.0, Vector3(1.12, 1.12, 1.12), Vector3(1.8, 1.2, 1.2))
	_tizbi_prop = _place_prop(TIZBI_SCENE, Vector3(-20.15, ridge_y(-20.15, -4.85) + 0.06, -4.85), 35.0, Vector3(1.45, 1.45, 1.45))
	# Wild Zagros mountain thyme (cehter) growing among mossy stones south of the river crossing landing
	_cehter_prop = _place_prop(CEHTER_SCENE, Vector3(-20.2, ridge_y(-20.2, 4.4), 4.4), 22.0, Vector3(1.45, 1.45, 1.45))
	_place_prop(SHRUB_THYME_SCENE, Vector3(-20.9, ridge_y(-20.9, 4.9), 4.9), -30.0, Vector3(1.1, 1.1, 1.1))
	_place_prop(SHRUB_THYME_SCENE, Vector3(-19.5, ridge_y(-19.5, 5.2), 5.2), 68.0, Vector3(0.95, 0.95, 0.95))
	_place_prop(SHRUB_THYME_SCENE, Vector3(-18.6, ridge_y(-18.6, -2.6), -2.6), 115.0, Vector3(1.05, 1.05, 1.05))
	_place_prop(ROCK_SCENE, Vector3(-22.2, ridge_y(-22.2, 0.4), 0.4), -24.0, Vector3(1.3, 1.2, 1.2), Vector3(1.6, 1.4, 1.4))

	# A spare brass çira on a stone near Mam Rostem's lookout. It stays dark: a light at
	# the cliff edge would show from the road. ("Take a brass çira from the stones.")
	_add_unlit_lamp(Vector3(9.45, ridge_y(9.45, -0.75), -0.75), -40.0, 1.05, 0.0, 0.0, false)

	# Grounded Zagros highland thyme shrubs & weathered mountain grass tufts (dignified alpine flora)
	var flora_pts: Array[Vector2] = [
		Vector2(-7.8, 4.8), Vector2(-6.5, 6.4), Vector2(-3.2, 6.2), Vector2(3.4, 5.8),
		Vector2(6.5, 3.8), Vector2(9.2, 2.4), Vector2(10.5, -5.2), Vector2(6.8, -8.5),
		Vector2(2.4, -10.5), Vector2(-2.5, -11.2), Vector2(-5.5, -9.8), Vector2(-8.0, -8.5),
		Vector2(-8.2, -3.5), Vector2(-8.3, 0.2), Vector2(-8.1, 6.8), Vector2(0.5, -6.2),
		Vector2(-4.2, -2.8), Vector2(5.2, -2.5),
	]
	for i in range(flora_pts.size()):
		var pt: Vector2 = flora_pts[i]
		var s: float = 0.82 + float(i % 4) * 0.16
		var f_scene: PackedScene = SHRUB_THYME_SCENE if (i % 2 == 0) else TUFT_SCENE
		var t_inst: Node3D = _place_prop(f_scene, Vector3(pt.x, ridge_y(pt.x, pt.y), pt.y), float(i * 41), Vector3(s, s, s))
		_sway_nodes.append(t_inst)

	# Sparse dry mountain thistles tucked against shaded stream rocks.
	var flower_pts: Array[Vector2] = [
		Vector2(-7.8, -5.2), Vector2(-1.2, -10.4),
	]
	for i in range(flower_pts.size()):
		var pt: Vector2 = flower_pts[i]
		var s: float = 0.88 + float(i % 3) * 0.14
		var f_inst: Node3D = _place_prop(FLOWER_SCENE, Vector3(pt.x, ridge_y(pt.x, pt.y), pt.y), float(i * 59), Vector3(s, s, s))
		_sway_nodes.append(f_inst)

	# Handcrafted limestone stepping stones connecting the camp landmarks
	var step_mat := StandardMaterial3D.new()
	step_mat.albedo_color = Color("#CBC1B0")
	step_mat.roughness = 0.96
	OrganicFX.apply_ground_detail(step_mat, 0.06)
	var paths: Array[Array] = [
		[Vector2(-0.6, 7.2), Vector2(-2.2, 5.5), Vector2(-3.8, 4.2)], # Entry -> Daye shelter
		[Vector2(-3.0, 3.6), Vector2(-1.2, 3.0), Vector2(0.4, 2.5)],  # Shelter -> Campfire
		[Vector2(2.8, 1.0), Vector2(5.4, 0.2), Vector2(8.2, -0.8), Vector2(10.2, -1.4)], # Fire -> Mam Rostem
		[Vector2(1.4, -0.2), Vector2(1.2, -3.4), Vector2(1.0, -6.8), Vector2(0.9, -9.6)], # Fire -> Beru oaks
		[Vector2(-2.4, 2.0), Vector2(-5.2, 1.8), Vector2(-7.6, 1.6)], # Camp -> Stepping stones
		[Vector2(-17.4, 1.8), Vector2(-18.8, 3.0), Vector2(-19.6, 4.0)], # West Crossing -> Cehter thyme
		[Vector2(-17.6, 0.4), Vector2(-18.8, -1.8), Vector2(-19.8, -4.0)], # West Crossing -> Shepherd ruin
		[Vector2(-5.0, -1.5), Vector2(-6.6, -4.0), Vector2(-7.6, -6.0)], # Camp -> River kneeling bank
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var shape_rng := RandomNumberGenerator.new()
	shape_rng.seed = 4040
	step_mat.vertex_color_use_as_albedo = true
	for p_list in paths:
		for pt_v in p_list:
			var pv: Vector2 = pt_v
			var slab := MeshInstance3D.new()
			var footprint := Vector2(rng.randf_range(0.65, 1.05), rng.randf_range(0.55, 0.92)) * shape_rng.randf_range(0.85, 1.15)
			slab.mesh = OrganicFX.flagstone_mesh(shape_rng, footprint, 0.07)
			slab.material_override = step_mat
			slab.position = Vector3(pv.x, ridge_y(pv.x, pv.y) + 0.015, pv.y)
			slab.rotation_degrees = Vector3(shape_rng.randf_range(-2.0, 2.0), rng.randf_range(-28.0, 28.0), shape_rng.randf_range(-2.0, 2.0))
			env_root.add_child(slab)

	# Drifting misty alpine clouds floating lazily through the deep eastern canyon below Mam Rostem
	var canyon_mist := GPUParticles3D.new()
	canyon_mist.name = "CanyonCloudWisps"
	canyon_mist.position = Vector3(26.0, -7.5, -8.0)
	canyon_mist.amount = 22
	canyon_mist.lifetime = 14.0
	canyon_mist.preprocess = 9.0
	var cp := ParticleProcessMaterial.new()
	cp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	cp.emission_box_extents = Vector3(12.0, 2.5, 22.0)
	cp.direction = Vector3(0.15, 0.05, 1.0)
	cp.spread = 15.0
	cp.initial_velocity_min = 0.65
	cp.initial_velocity_max = 1.35
	cp.gravity = Vector3(0.0, 0.02, 0.0)
	cp.scale_min = 4.5
	cp.scale_max = 9.5
	var cgrad := Gradient.new()
	cgrad.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
	cgrad.colors = PackedColorArray([Color("#C8D4DE", 0.0), Color("#C4D0DA", 0.24), Color("#B0BECB", 0.18), Color("#9EAAB5", 0.0)])
	var ctex := GradientTexture1D.new()
	ctex.gradient = cgrad
	cp.color_ramp = ctex
	OrganicFX.randomize_puff_rotation(cp)
	canyon_mist.process_material = cp
	canyon_mist.draw_pass_1 = OrganicFX.soft_puff_mesh(2.5)
	env_root.add_child(canyon_mist)


## A brass çira that starts cold: its flame surface is hidden and its light is off.
## `dusk` lamps are lit by _light_dusk_lamps(); the others stay dark.
func _add_unlit_lamp(pos: Vector3, rot_y: float, sc: float, energy: float, light_range: float, dusk: bool) -> void:
	var lamp: Node3D = _place_prop(CIRA_LAMP_SCENE, pos, rot_y, Vector3.ONE * sc)
	_hide_surfaces_with_material(lamp, "Mat_LampFlame")
	if not dusk:
		return
	var lt := OmniLight3D.new()
	lt.light_color = Color("#FFAA4A")
	lt.light_energy = energy
	lt.omni_range = light_range
	lt.position = pos + Vector3(0.0, 0.5, 0.0)
	lt.visible = false
	env_root.add_child(lt)
	_dusk_lamps.append({"lamp": lamp, "light": lt})


## Dusk: Dayê's lamp and the hearth lamp are lit for the climb ahead.
func _light_dusk_lamps(instant: bool) -> void:
	for entry in _dusk_lamps:
		var lamp: Node3D = entry["lamp"]
		var lt: OmniLight3D = entry["light"]
		_show_surfaces_with_material(lamp, "Mat_LampFlame")
		lt.visible = true
		if not instant:
			var target: float = lt.light_energy
			lt.light_energy = 0.0
			create_tween().tween_property(lt, "light_energy", target, 2.5)


func _build_mountain_river() -> void:
	# Wide, cascading snowmelt Zagros mountain river (6.4m wide x 44m long!)
	var river_mat := ShaderMaterial.new()
	river_mat.shader = RIVER_SHADER
	river_mat.set_shader_parameter("flow_speed", 0.62)
	river_mat.set_shader_parameter("foam_amount", 0.4)
	# Cold, slate-coloured snowmelt under an overcast sky rather than a bright turquoise.
	river_mat.set_shader_parameter("deep_color", Color(0.17, 0.23, 0.27))
	river_mat.set_shader_parameter("mid_color", Color(0.25, 0.32, 0.36))
	river_mat.set_shader_parameter("shallow_color", Color(0.36, 0.43, 0.45))
	river_mat.set_shader_parameter("streak_color", Color(0.52, 0.59, 0.61))
	river_mat.set_shader_parameter("foam_color", Color(0.78, 0.81, 0.82))

	# Build sloped river ribbon following the stepped terrain elevation from north (z=-25) to south (z=+17)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_cols: int = 16
	var r_rows: int = 44
	var half_w: float = 3.4
	var z_start: float = 17.0
	var z_end: float = -25.0
	var river_x: float = -12.6

	var rverts: Array[Vector3] = []
	var ruvs: Array[Vector2] = []
	for rr in range(r_rows + 1):
		var v: float = float(rr) / float(r_rows)
		var vz: float = lerpf(z_start, z_end, v)
		# Gentle natural river curve & stepped cascade elevation
		var bend_x: float = sin(vz * 0.14) * 0.75
		var water_y: float = ridge_y(river_x, vz) + 0.58
		for cc in range(r_cols + 1):
			var u: float = float(cc) / float(r_cols)
			var vx: float = river_x + bend_x + lerpf(-half_w, half_w, u)
			rverts.append(Vector3(vx, water_y, vz))
			ruvs.append(Vector2(u, v))

	var stride: int = r_cols + 1
	for rr in range(r_rows):
		for cc in range(r_cols):
			var i0: int = rr * stride + cc
			var i1: int = i0 + 1
			var i2: int = i0 + stride
			var i3: int = i2 + 1
			st.set_uv(ruvs[i0]); st.add_vertex(rverts[i0])
			st.set_uv(ruvs[i2]); st.add_vertex(rverts[i2])
			st.set_uv(ruvs[i1]); st.add_vertex(rverts[i1])
			st.set_uv(ruvs[i1]); st.add_vertex(rverts[i1])
			st.set_uv(ruvs[i2]); st.add_vertex(rverts[i2])
			st.set_uv(ruvs[i3]); st.add_vertex(rverts[i3])

	st.generate_normals()
	var river_mesh: ArrayMesh = st.commit()
	var river_inst := MeshInstance3D.new()
	river_inst.name = "ZagrosMountainRiver"
	river_inst.mesh = river_mesh
	river_inst.material_override = river_mat
	env_root.add_child(river_inst)
	# The river heard along its course, not from everywhere at once.
	for sz: float in [11.0, -1.0, -13.0]:
		var sx: float = river_x + sin(sz * 0.14) * 0.75
		var water := AudioManager.make_spatial_loop("river", -1.0, 32.0)
		water.position = Vector3(sx, ridge_y(sx, sz) + 0.6, sz)
		env_root.add_child(water)

	# Mossy Zagros limestone boulders protruding in the rapids & lining both rocky banks
	var river_boulders: Array[Dictionary] = [
		{"pos": Vector3(-11.2, ridge_y(-11.2, -13.5), -13.5), "rot": 18.0,  "sc": Vector3(1.1, 0.9, 1.0)},
		{"pos": Vector3(-14.1, ridge_y(-14.1, -9.2), -9.2),   "rot": -40.0, "sc": Vector3(1.3, 1.0, 1.1)},
		{"pos": Vector3(-11.8, ridge_y(-11.8, -4.5), -4.5),   "rot": 55.0,  "sc": Vector3(0.95, 0.8, 0.9)},
		{"pos": Vector3(-13.6, ridge_y(-13.6, -1.6), -1.6),   "rot": -22.0, "sc": Vector3(1.25, 0.95, 1.1)}, # just upstream of the stepping stones
		{"pos": Vector3(-11.0, ridge_y(-11.0, 7.2), 7.2),     "rot": 32.0,  "sc": Vector3(1.15, 0.85, 1.0)},
		# Bank framing ledges
		{"pos": Vector3(-9.5,  ridge_y(-9.5, -11.0), -11.0),  "rot": 12.0,  "sc": Vector3(1.4, 1.1, 1.2)},
		{"pos": Vector3(-9.4,  ridge_y(-9.4, -1.8), -1.8),    "rot": -35.0, "sc": Vector3(1.3, 1.0, 1.2)},
		{"pos": Vector3(-16.2, ridge_y(-16.2, -6.0), -6.0),   "rot": 42.0,  "sc": Vector3(1.8, 1.6, 1.5)},
		{"pos": Vector3(-16.4, ridge_y(-16.4, 4.0), 4.0),     "rot": -15.0, "sc": Vector3(1.7, 1.5, 1.4)},
	]
	for rb in river_boulders:
		_place_prop(ROCK_SCENE, rb["pos"], rb["rot"], rb["sc"])

	# Soft rushing waterfall spray/mist drifting above the rapids
	var spray := GPUParticles3D.new()
	spray.name = "RiverMistSpray"
	spray.position = Vector3(-12.5, ridge_y(-12.5, -6.5) + 0.9, -6.5)
	spray.amount = 14
	spray.lifetime = 3.8
	spray.preprocess = 2.0
	var sproc := ParticleProcessMaterial.new()
	sproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sproc.emission_box_extents = Vector3(2.4, 0.3, 10.0)
	sproc.direction = Vector3(0.15, 1.0, 0.25)
	sproc.spread = 25.0
	sproc.initial_velocity_min = 0.45
	sproc.initial_velocity_max = 1.1
	sproc.gravity = Vector3(0.0, 0.08, 0.0)
	sproc.scale_min = 0.8
	sproc.scale_max = 2.1
	var sgrad := Gradient.new()
	sgrad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	sgrad.colors = PackedColorArray([Color("#DCE8EE", 0.0), Color("#D6E2E8", 0.09), Color("#9EAAB5", 0.0)])
	var stex := GradientTexture1D.new()
	stex.gradient = sgrad
	sproc.color_ramp = stex
	OrganicFX.randomize_puff_rotation(sproc)
	spray.process_material = sproc
	spray.draw_pass_1 = OrganicFX.soft_puff_mesh(1.4)
	env_root.add_child(spray)


func _build_zagros_mountains() -> void:
	# Continuous parallel folded Zagros anticlinal ridges & stepped limestone plateaus
	# framing an open, wide mountain valley (Amedi / Barzan / Rawanduz geology).
	var formations: Array[Dictionary] = [
		# Layered sedimentary limestone escarpment rising west of the mountain stream
		{"scene": CLIFF_WALL, "pos": Vector3(-36.0, 1.5, -14.0),  "rot": 84.0,   "sc": Vector3(1.9, 1.7, 1.5)},
		{"scene": CLIFF_WALL, "pos": Vector3(-34.0, 0.0, 14.0),   "rot": 92.0,   "sc": Vector3(1.7, 1.5, 1.4)},
		# Broad parallel folded limestone ridges & terraced plateaus behind the camp
		{"scene": MTN_PEAK,   "pos": Vector3(-22.0, 1.5, -72.0),  "rot": 12.0,   "sc": Vector3(2.2, 2.0, 1.8)},
		{"scene": MTN_PEAK,   "pos": Vector3(26.0, -1.0, -82.0),  "rot": -14.0,  "sc": Vector3(2.4, 2.1, 1.9)},
		{"scene": MTN_PEAK,   "pos": Vector3(-64.0, 3.0, -56.0),  "rot": 38.0,   "sc": Vector3(2.1, 1.9, 1.8)},
		# Distant parallel Zagros fold ranges receding across the wide valley into pale mist
		{"scene": MTN_PEAK,   "pos": Vector3(-4.0, 3.0, -144.0),  "rot": -6.0,   "sc": Vector3(3.2, 2.6, 2.4)},
		{"scene": MTN_PEAK,   "pos": Vector3(78.0, -6.0, -124.0), "rot": -24.0,  "sc": Vector3(2.9, 2.4, 2.2)},
		# Opposite stepped limestone escarpment across the open eastern valley beyond Mam Rostem
		{"scene": CLIFF_WALL, "pos": Vector3(64.0, -15.0, -24.0), "rot": -88.0,  "sc": Vector3(2.3, 1.9, 1.7)},
		{"scene": CLIFF_WALL, "pos": Vector3(68.0, -17.0, 12.0),  "rot": -94.0,  "sc": Vector3(2.2, 1.8, 1.6)},
	]
	for fm in formations:
		_place_prop(fm["scene"], fm["pos"], fm["rot"], fm["sc"])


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
	# 1. Daye seated under the shelter
	_daye_pos = Vector3(-5.2, ridge_y(-5.2, 3.6), 3.6)
	var daye := DAYE_SCENE.instantiate() as Node3D
	daye.name = "Daye"
	daye.position = _daye_pos
	daye.rotation_degrees.y = -132.0
	npcs_root.add_child(daye)
	daye.add_child(OrganicFX.make_cold_breath(Vector3(0.0, 0.92, -0.22)))
	_daye_animator = _attach_npc_animator(daye, "daye")
	_daye_zone = _add_interact_zone("DayeZone", _daye_pos + Vector3(0.9, 0.9, -0.5), 2.3, "Speak with Dayê", false, _on_interact_daye)

	# 2. Xaltika Sirin by the campfire ring & caydan
	_sirin_pos = Vector3(3.0, ridge_y(3.0, 1.4), 1.4)
	var sirin := SIRIN_SCENE.instantiate() as Node3D
	sirin.name = "XaltikaSirin"
	sirin.position = _sirin_pos
	sirin.rotation_degrees.y = 48.0
	npcs_root.add_child(sirin)
	sirin.add_child(OrganicFX.make_cold_breath(Vector3(0.0, 1.38, -0.20)))
	_sirin_animator = _attach_npc_animator(sirin, "sirin")
	_sirin_zone = _add_interact_zone("SirinZone", _sirin_pos + Vector3(-0.6, 0.9, 0.5), 2.5, "Speak with Xaltîka Şîrîn", false, _on_interact_sirin)

	# 3. Mam Rostem standing watch at the eastern cliff edge overlooking the canyon
	_rostem_pos = Vector3(11.6, ridge_y(11.6, -1.6), -1.6)
	var rostem := ROSTEM_SCENE.instantiate() as Node3D
	rostem.name = "MamRostem"
	rostem.position = _rostem_pos
	rostem.rotation_degrees.y = -82.0
	npcs_root.add_child(rostem)
	rostem.add_child(OrganicFX.make_cold_breath(Vector3(0.0, 1.48, -0.20)))
	_rostem_animator = _attach_npc_animator(rostem, "rostem")
	_rostem_zone = _add_interact_zone("RostemZone", _rostem_pos + Vector3(-0.8, 0.9, 0.0), 2.4, "Speak with Mam Rostem", false, _on_interact_rostem)

	# 4. Bapîr Hesen seated beneath the neighboring refugee tarp shelter (dengbêj storyteller)
	_hesen_pos = Vector3(6.95, ridge_y(6.95, -7.25), -7.25)
	var hesen := HESEN_SCENE.instantiate() as Node3D
	hesen.name = "BapirHesen"
	hesen.position = _hesen_pos
	hesen.rotation_degrees.y = 148.0
	npcs_root.add_child(hesen)
	hesen.add_child(OrganicFX.make_cold_breath(Vector3(0.0, 0.92, -0.22)))
	_hesen_animator = _attach_npc_animator(hesen, "hesen")
	# Subtle pale overcast mist wisps drifting along the eastern & southern cliff rims.
	var east_mist: GPUParticles3D = OrganicFX.make_cliff_mist(2.4, 8.5)
	east_mist.position = Vector3(14.8, ridge_y(13.0, -1.5) - 0.4, -1.5)
	env_root.add_child(east_mist)
	var south_mist: GPUParticles3D = OrganicFX.make_cliff_mist(9.0, 2.2)
	south_mist.position = Vector3(1.5, ridge_y(1.5, 11.5) - 0.5, 12.6)
	env_root.add_child(south_mist)
	_hesen_zone = _add_interact_zone("HesenZone", _hesen_pos + Vector3(-0.6, 0.9, 0.9), 2.5, "Speak with Bapîr Hesen", false, _on_interact_hesen)

	# 4b. Dapîr Gulê and her grandchildren, whom Avîn walked out of the burning alley. Their
	# mother was not at the shepherds' huts; they sit against the old stone ruin near where
	# Avîn wakes, Hêvî standing and watching the slope for a red scarf.
	_gule_pos = Vector3(5.95, ridge_y(5.95, 7.45), 7.45)
	var family := GuleFamily.new()
	family.name = "GuleFamily"
	family.members = [
		{"who": "gule", "pose": StrandedVillager.Pose.SIT_WALL, "at": _gule_pos, "face": 40.0},
		{"who": "azad", "pose": StrandedVillager.Pose.SIT_WALL, "at": Vector3(5.35, ridge_y(5.35, 7.95), 7.95), "face": 48.0},
		{"who": "hevi", "pose": "stand", "at": Vector3(6.3, ridge_y(6.3, 6.3), 6.3), "face": -45.0},
	]
	npcs_root.add_child(family)
	_gule_zone = _add_interact_zone("GuleZone", _gule_pos + Vector3(-0.7, 0.9, -0.6), 2.4, "Speak with Dapîr Gulê", false, _on_interact_gule)

	# 5. Dry beru oak firewood bundle
	var wood_pos := Vector3(0.8, ridge_y(0.8, -11.4), -11.4)
	_firewood_zone = _add_interact_zone("FirewoodZone", wood_pos + Vector3(0.0, 0.6, 0.0), 2.2, "Gather dry berû firewood", true, _on_gather_firewood)

	# 6. Optional wide rushing mountain river bank interaction
	var stream_pos := Vector3(-8.2, ridge_y(-8.2, -6.5), -6.5)
	_stream_zone = _add_interact_zone("StreamZone", stream_pos + Vector3(0.0, 0.7, 0.0), 2.5, "Kneel by the mountain river", true, _on_interact_stream)

	# 7. West Bank Terrace: Wild Zagros mountain thyme (cehter) for mountain tea
	var cehter_pos := Vector3(-20.2, ridge_y(-20.2, 4.4), 4.4)
	_cehter_zone = _add_interact_zone("CehterZone", cehter_pos + Vector3(0.0, 0.6, 0.0), 2.3, "Gather wild mountain thyme (cehter)", true, _on_gather_cehter)

	# 8. West Bank Terrace: Shepherd's olive-wood prayer beads (tizbî) in the mossy stone ruin
	var tizbi_pos := Vector3(-20.15, ridge_y(-20.15, -4.85), -4.85)
	_tizbi_zone = _add_interact_zone("TizbiZone", tizbi_pos + Vector3(0.0, 0.6, 0.0), 2.3, "Examine the weathered prayer beads (tizbî)", true, _on_find_tizbi)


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
	hud.hide_interact_prompt()
	if _rostem_animator != null:
		_rostem_animator.trigger_npc_acknowledge(1.3)
	avin.play_interaction("greet_talk", _rostem_pos, false, false)
	if GameState.ridge_dusk_alert and not GameState.chapter1_completed:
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


func _shift_to_dusk_atmosphere(instant: bool = false) -> void:
	# The grey day sinks into a cold blue dusk as truck dust rises below; the campfire and
	# the two lamps lit for the climb are now the only warm light on the ridge.
	_light_dusk_lamps(instant)
	if world_env == null or world_env.environment == null:
		return
	var env: Environment = world_env.environment
	var target_amb := Color(0.40, 0.45, 0.56, 1.0)
	var target_fog := Color(0.36, 0.41, 0.50, 1.0)
	var target_sun := Color(0.62, 0.64, 0.74, 1.0)
	const AMB_E: float = 0.46
	const SUN_E: float = 0.26
	if instant:
		env.ambient_light_color = target_amb
		env.ambient_light_energy = AMB_E
		env.fog_light_color = target_fog
		if overcast_sun != null:
			overcast_sun.light_color = target_sun
			overcast_sun.light_energy = SUN_E
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(env, "ambient_light_color", target_amb, 3.8)
	tw.tween_property(env, "ambient_light_energy", AMB_E, 3.8)
	tw.tween_property(env, "fog_light_color", target_fog, 3.8)
	if overcast_sun != null:
		tw.tween_property(overcast_sun, "light_color", target_sun, 3.8)
		tw.tween_property(overcast_sun, "light_energy", SUN_E, 3.8)


## What Avîn answers Dayê about Father comes back on the trail (cairn_memory).
func _on_dialogue_choice_selected(choice_id: String) -> void:
	match choice_id:
		"father_hope":
			GameState.father_answer = "hope"
		"father_silence":
			GameState.father_answer = "silence"


func _on_dialogue_finished(node_id: String) -> void:
	avin.release_interaction_hold()
	match node_id:
		"ridge_opening":
			GameState.set_objective("Speak with Dayê under the makeshift shelter.")
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		"daye_first_kelim", "daye_first_photograph", "daye_first_nothing":
			if GameState.has_wood:
				GameState.set_objective("Bring the dry firewood to Xaltîka Şîrîn at the fire ring.")
			else:
				GameState.set_objective("Speak with Xaltîka Şîrîn beside the campfire and çaydan.")
		"sirin_need_wood":
			GameState.set_objective("Gather dry berû wood up north — or cross the stepping stones for wild cehter thyme.")
		"gather_wood":
			GameState.set_objective("Return the dry firewood to Xaltîka Şîrîn at the campfire.")
		"sirin_fire_restored", "sirin_fire_and_tea":
			GameState.set_objective("Bring warm nanê tîrî to Dayê — or share warmth with Bapîr Hesen.")
		"sirin_brew_mountain_tea":
			if not GameState.daye_fed:
				GameState.set_objective("Bring warm nanê tîrî and çayê çiyayê back to Dayê.")
			elif not GameState.shared_with_hesen:
				GameState.set_objective("Share warm çayê çiyayê with Bapîr Hesen — or join Mam Rostem at the cliff.")
		"daye_father_hope", "daye_father_silence":
			if not GameState.ridge_dusk_alert:
				GameState.ridge_dusk_alert = true
				_shift_to_dusk_atmosphere(false)
				GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
				hud.show_whisper("Mam Rostem", "#8E9683", "Avîn—come to the eastern cliff edge when you can. Dust is rising on the valley road below.", 6.5)
				GameState.set_objective("Join Mam Rostem at the eastern cliff edge before dusk.")
		"mam_rostem_dusk_group_reply", "mam_rostem_dusk_daye_reply":
			chapter_transition.play_chapter1_ending()


func _on_continue_to_chapter2() -> void:
	SceneFader.change_scene("res://scenes/chapter2/Chapter2.tscn")


func _on_resume_explore() -> void:
	GameState.set_objective("Act I Complete — Explore the ridge or press I to inspect keepsakes.")

