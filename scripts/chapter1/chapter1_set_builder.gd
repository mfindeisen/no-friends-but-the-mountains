extends RefCounted
class_name Chapter1SetBuilder

## Builds the Chapter I 3D environment: limestone ridge terrain, river ford boundaries,
## camp shelter & hearth, dwarf oak grove, mountain stream, and backdrop mountain ranges.

const CEHTER_SCENE: PackedScene = preload("res://assets/models/cehter_thyme_bundle.glb")
const TIZBI_SCENE: PackedScene = preload("res://assets/models/carved_tizbi.glb")
const SHELTER_SCENE: PackedScene = preload("res://assets/models/lean_to_shelter.glb")
const CAMPFIRE_SCENE: PackedScene = preload("res://assets/models/campfire_caydan.glb")
const FIREWOOD_SCENE: PackedScene = preload("res://assets/models/firewood_bundle.glb")
const KELIM_SCENE: PackedScene = preload("res://assets/models/kelim_rolled.glb")
const OAK_SCENE: PackedScene = preload("res://assets/models/beru_oak.glb")
const ROCK_SCENE: PackedScene = preload("res://assets/models/limestone_rock.glb")
const WALL_SCENE: PackedScene = preload("res://assets/models/dry_stone_wall.glb")
const TUFT_SCENE: PackedScene = preload("res://assets/models/cozy_foliage_tuft.glb")
const FLOWER_SCENE: PackedScene = preload("res://assets/models/mountain_flowers.glb")
const STEPPING_STONES_SCENE: PackedScene = preload("res://assets/models/river_stepping_stones.glb")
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


static func build(ctrl: Chapter1Controller) -> void:
	for step in build_steps(ctrl):
		step.call()


static func build_steps(ctrl: Chapter1Controller) -> Array[Callable]:
	return [
		func() -> void: _build_ridge_terrain(ctrl),
		func() -> void: _scatter_ground_life(ctrl),
		func() -> void:
			_build_ridge_boundaries(ctrl)
			_build_camp_and_environment(ctrl),
		func() -> void: _build_ridge_details(ctrl),
		func() -> void: _build_mountain_river(ctrl),
		func() -> void: _build_zagros_mountains(ctrl),
	]


static func _build_ridge_terrain(ctrl: Chapter1Controller) -> void:
	var x_min: float = -36.0
	var x_max: float = 26.0
	var z_min: float = -28.0
	var z_max: float = 20.0
	var cols: int = 84
	var rows: int = 64

	var verts: Array[Vector3] = []
	var colors: Array[Color] = []

	for r in range(rows + 1):
		var vz: float = lerpf(z_max, z_min, float(r) / float(rows))
		for c in range(cols + 1):
			var vx: float = lerpf(x_min, x_max, float(c) / float(cols))
			var vy: float = Chapter1Controller.ridge_y(vx, vz)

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
			# Open ground is dusty, tawny earth between the rocks; only the rocks themselves
			# keep the pale chalky limestone (a near-white floor read as snow under the grey sky).
			var limestone := Color("#A6967A")
			var ochre := Color("#927D62")
			var marl := Color("#8A785F")
			var dry_lichen := Color("#7A7459")
			var bank_stone := Color("#8E8576")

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

	var mat: ShaderMaterial = GroundKit.terrain_material({
		"grass_color": Color("#857A52"),
		"grass_amount": 0.55,
		"dark_mul": Vector3(0.86, 0.84, 0.80),
		"light_mul": Vector3(1.06, 1.04, 0.99),
		"macro_size": 13.0,
	})
	ctrl._ground = GroundKit.build_terrain(
		ctrl.env_root, x_min, x_max, z_min, z_max, cols, rows, verts, colors, mat,
		"ZagrosRidgeTerrain", "RidgeCollider"
	)


## Dry late-summer steppe grass and thorny cushions across the open limestone ledge;
## a noticeably greener, denser narrow riparian band along the snowmelt stream banks;
## fractured pale limestone pebbles and talus scree along the stream and cliff bases.
static func _scatter_ground_life(ctrl: Chapter1Controller) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1989
	# 1. Open semi-arid limestone forest-steppe: parched straw-tan, bleached-gold & thorny scrub
	GroundKit.scatter_tufts(ctrl.env_root, ctrl._ground, rng, 2100, [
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
		return clampf(t, 0.0, 1.0) * (0.35 + 0.65 * ctrl._ground.wild_at(x, z))
	GroundKit.scatter_tufts(ctrl.env_root, ctrl._ground, rng, 650, [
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
	GroundKit.scatter_pebbles(ctrl.env_root, ctrl._ground, rng, 1100, [Color("#BDB3A1"), Color("#AA9F8B"), Color("#B5A487"), Color("#968B78")],
		func(x: float, z: float) -> float: return 0.22 + 0.78 * near_river_or_cliff.call(x, z))


static func _build_ridge_boundaries(ctrl: Chapter1Controller) -> void:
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
		ctrl._add_boundary_wall("RidgeBoundary", b["pos"], b["size"])

	# Walkable stepping-stone crossing surface (GROUND layer = walkable & click-to-move).
	# Runs smoothly across the flat tops of the river stones and tapers slightly under
	# both banks so Avîn walks onto and across them without snagging on any ledge.
	var ford_body := StaticBody3D.new()
	ford_body.name = "RiverSteppingStonesPath"
	ford_body.collision_layer = CollisionLayers.GROUND
	ford_body.collision_mask = CollisionLayers.NONE
	var thickness: float = 0.3
	var pts: Array[Vector2] = []
	pts.append(Vector2(CROSSING_X - 4.6, Chapter1Controller.ridge_y(CROSSING_X - 4.6, CROSSING_Z) - 0.08))
	for p in CROSSING_PROFILE:
		pts.append(Vector2(CROSSING_X + p.x, p.y))
	pts.append(Vector2(CROSSING_X + 4.6, Chapter1Controller.ridge_y(CROSSING_X + 4.6, CROSSING_Z) - 0.08))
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
	ctrl.env_root.add_child(ford_body)


static func _build_camp_and_environment(ctrl: Chapter1Controller) -> void:
	# --- Daye's Lean-to Shelter ---
	var shelter_pos := Vector3(-5.6, Chapter1Controller.ridge_y(-5.6, 3.8), 3.8)
	ctrl._place_prop(SHELTER_SCENE, shelter_pos, -135.0, Vector3(1.05, 1.05, 1.05), Vector3(3.6, 2.2, 1.2))
	if GameState.prologue_choice == "kelim":
		ctrl._place_prop(KELIM_SCENE, Vector3(-4.7, Chapter1Controller.ridge_y(-4.7, 4.3), 4.3), 38.0)

	# --- Central Stone Campfire Ring & Stacked Metal Caydan ---
	var fire_pos := Vector3(1.8, Chapter1Controller.ridge_y(1.8, 2.2), 2.2)
	ctrl._place_prop(CAMPFIRE_SCENE, fire_pos, -25.0, Vector3.ONE, Vector3(1.15, 0.65, 1.15))

	# Two fires that others left before light ("the ones with strong legs"): cold ash and
	# burnt ends, on the way to the oaks and on the way to Mam Rostem's edge.
	for pit: Array in [[Vector2(-2.6, -3.4), 6101], [Vector2(8.6, 2.6), 6114]]:
		var at: Vector2 = pit[0]
		var cold: Node3D = OrganicFX.cold_fire_pit(int(pit[1]))
		cold.position = Vector3(at.x, Chapter1Controller.ridge_y(at.x, at.y), at.y)
		ctrl.env_root.add_child(cold)

	ctrl._dying_ember_light = OmniLight3D.new()
	ctrl._dying_ember_light.name = "DyingEmbers"
	ctrl._dying_ember_light.light_color = Color("#C44B1E")
	ctrl._dying_ember_light.light_energy = 0.85
	ctrl._dying_ember_light.omni_range = 4.5
	ctrl._dying_ember_light.position = fire_pos + Vector3(0.0, 0.45, 0.0)
	ctrl.env_root.add_child(ctrl._dying_ember_light)

	ctrl._revived_fire = FIRE_SCENE.instantiate() as FireEmitter
	ctrl._revived_fire.position = fire_pos + Vector3(0.0, 0.08, 0.0)
	ctrl._revived_fire.base_energy = 5.4
	ctrl._revived_fire.light_range = 13.0
	ctrl._revived_fire.fire_scale = 0.58
	ctrl._revived_fire.cast_shadows = true
	ctrl._revived_fire.visible = false
	ctrl._revived_fire.set_process(false)
	ctrl.env_root.add_child(ctrl._revived_fire)

	# Curling tea steam rising from the stacked metal caydan teapot
	ctrl._caydan_steam = GPUParticles3D.new()
	ctrl._caydan_steam.name = "CaydanSteam"
	ctrl._caydan_steam.position = fire_pos + Vector3(0.75, 0.54, 0.25)
	ctrl._caydan_steam.amount = 14
	ctrl._caydan_steam.lifetime = 2.4
	ctrl._caydan_steam.preprocess = 1.5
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
	ctrl._caydan_steam.process_material = st_proc
	ctrl._caydan_steam.draw_pass_1 = OrganicFX.soft_puff_mesh(0.6)
	ctrl._caydan_steam.emitting = false
	ctrl.env_root.add_child(ctrl._caydan_steam)
	ctrl._shader_warmup_nodes.append_array([ctrl._revived_fire, ctrl._caydan_steam])

	# --- Northern Beru Dwarf Oak Grove & Far-Bank Oaks ---
	var oak_spots: Array[Dictionary] = [
		{"scene": GNARLED_OAK_SCENE, "pos": Vector3(-3.8, Chapter1Controller.ridge_y(-3.8, -12.8), -12.8),  "rot": 15.0,  "sc": Vector3(1.12, 1.12, 1.12), "blk": Vector3(0.9, 3.0, 0.9)},
		{"scene": OAK_SCENE,         "pos": Vector3(1.8, Chapter1Controller.ridge_y(1.8, -13.6), -13.6),    "rot": -42.0, "sc": Vector3(1.25, 1.2, 1.25),  "blk": Vector3(0.9, 3.0, 0.9)},
		{"scene": GNARLED_OAK_SCENE, "pos": Vector3(6.2, Chapter1Controller.ridge_y(6.2, -11.4), -11.4),    "rot": 70.0,  "sc": Vector3(1.05, 1.08, 1.05), "blk": Vector3(0.9, 3.0, 0.9)},
		{"scene": OAK_SCENE,         "pos": Vector3(-23.2, Chapter1Controller.ridge_y(-23.2, -7.8), -7.8),  "rot": -25.0, "sc": Vector3(1.25, 1.2, 1.25),  "blk": Vector3(1.0, 3.0, 1.0)},
		{"scene": GNARLED_OAK_SCENE, "pos": Vector3(-22.8, Chapter1Controller.ridge_y(-22.8, 6.2), 6.2),    "rot": 48.0,  "sc": Vector3(1.18, 1.18, 1.18), "blk": Vector3(1.0, 3.0, 1.0)},
	]
	for op in oak_spots:
		var oak_inst: Node3D = ctrl._place_prop(op["scene"], op["pos"], op["rot"], op["sc"], op["blk"])
		ctrl._sway_nodes.append(oak_inst)

	var wood_pos := Vector3(0.8, Chapter1Controller.ridge_y(0.8, -11.4), -11.4)
	ctrl._firewood_prop = ctrl._place_prop(FIREWOOD_SCENE, wood_pos, 26.0, Vector3(1.15, 1.15, 1.15))

	# Fallen dry oak deadwood collecting naturally beneath the northern berû oaks & rock overhangs
	var deadwood_spots: Array[Dictionary] = [
		{"pos": Vector3(-2.6, Chapter1Controller.ridge_y(-2.6, -12.1), -12.1), "rot": 18.0,  "sc": Vector3(0.95, 0.95, 0.95)},
		{"pos": Vector3(4.8, Chapter1Controller.ridge_y(4.8, -12.2), -12.2),   "rot": -64.0, "sc": Vector3(1.05, 1.0, 1.05)},
		{"pos": Vector3(-5.2, Chapter1Controller.ridge_y(-5.2, -14.2), -14.2), "rot": 112.0, "sc": Vector3(0.90, 0.90, 0.90)},
		{"pos": Vector3(-21.8, Chapter1Controller.ridge_y(-21.8, 5.6), 5.6),   "rot": -28.0, "sc": Vector3(0.92, 0.92, 0.92)},
	]
	for dw in deadwood_spots:
		ctrl._place_prop(DEADWOOD_SCENE, dw["pos"], dw["rot"], dw["sc"])

	# Speckled forest-steppe secondary flora: wild pistachio scrub & hardy ledge juniper on rocky rims
	var steppe_scrub: Array[Dictionary] = [
		{"scene": PISTACHIO_SCENE, "pos": Vector3(8.8, Chapter1Controller.ridge_y(8.8, -9.8), -9.8),     "rot": 22.0,  "sc": Vector3(0.92, 0.92, 0.92)},
		{"scene": PISTACHIO_SCENE, "pos": Vector3(-7.6, Chapter1Controller.ridge_y(-7.6, -11.2), -11.2), "rot": -55.0, "sc": Vector3(0.88, 0.88, 0.88)},
		{"scene": PISTACHIO_SCENE, "pos": Vector3(-21.6, Chapter1Controller.ridge_y(-21.6, -1.8), -1.8), "rot": 110.0, "sc": Vector3(0.96, 0.92, 0.96)},
		{"scene": JUNIPER_SCENE,   "pos": Vector3(10.4, Chapter1Controller.ridge_y(10.4, 4.6), 4.6),     "rot": -85.0, "sc": Vector3(0.95, 0.95, 0.95)},
		{"scene": JUNIPER_SCENE,   "pos": Vector3(9.8, Chapter1Controller.ridge_y(9.8, -11.4), -11.4),   "rot": 35.0,  "sc": Vector3(1.0, 1.0, 1.0)},
		{"scene": JUNIPER_SCENE,   "pos": Vector3(-22.0, Chapter1Controller.ridge_y(-22.0, 2.2), 2.2),   "rot": 145.0, "sc": Vector3(0.90, 0.90, 0.90)},
	]
	for ss in steppe_scrub:
		var ss_inst: Node3D = ctrl._place_prop(ss["scene"], ss["pos"], ss["rot"], ss["sc"])
		ctrl._sway_nodes.append(ss_inst)

	# --- Stepped Limestone Rocks & Windbreak Wall ---
	var rock_spots: Array[Dictionary] = [
		{"pos": Vector3(-6.8, Chapter1Controller.ridge_y(-6.8, -15.8), -15.8), "rot": 12.0,  "sc": Vector3(2.4, 2.3, 1.8)},
		{"pos": Vector3(3.6, Chapter1Controller.ridge_y(3.6, -15.5), -15.5),   "rot": -48.0, "sc": Vector3(2.2, 2.5, 1.9)},
		{"pos": Vector3(10.8, Chapter1Controller.ridge_y(10.8, -12.0), -12.0), "rot": 60.0,  "sc": Vector3(1.7, 1.6, 1.5)},
		{"pos": Vector3(9.5, Chapter1Controller.ridge_y(9.5, 8.8), 8.8),       "rot": -15.0, "sc": Vector3(1.5, 1.4, 1.4)},
		{"pos": Vector3(-5.8, Chapter1Controller.ridge_y(-5.8, 10.5), 10.5),   "rot": 40.0,  "sc": Vector3(1.4, 1.2, 1.3)},
	]
	for rp in rock_spots:
		ctrl._place_prop(ROCK_SCENE, rp["pos"], rp["rot"], rp["sc"])

	# Windbreak along the east bank, south of Dayê's shelter: out of the way of the ford
	# (it used to stand right across the approach to the stepping stones at z = 1.5).
	ctrl._place_prop(WALL_SCENE, Vector3(-7.7, Chapter1Controller.ridge_y(-7.7, 7.4), 7.4), 82.0)

	# Distant smoke plumes rising from the burned village & orchards down in the eastern valley
	# (placed squarely inside the eastern valley view right past Mam Rostem's cliff rim).
	var smoke_specs: Array[Dictionary] = [
		{"name": "DistantValleySmoke",    "pos": Vector3(22.5, -11.0, -6.5),  "amt": 26, "life": 11.0, "vel": Vector2(1.5, 2.3), "sc": Vector2(3.8, 8.2), "alpha": 0.46},
		{"name": "DistantValleySmokeFar", "pos": Vector3(31.0, -14.0, -13.5), "amt": 20, "life": 13.0, "vel": Vector2(1.4, 2.1), "sc": Vector2(4.6, 9.6), "alpha": 0.34},
	]
	for sp in smoke_specs:
		var valley_smoke := GPUParticles3D.new()
		valley_smoke.name = String(sp["name"])
		valley_smoke.position = sp["pos"] as Vector3
		valley_smoke.amount = int(sp["amt"])
		valley_smoke.lifetime = float(sp["life"])
		valley_smoke.preprocess = 7.0
		var proc := ParticleProcessMaterial.new()
		proc.direction = Vector3(-0.18, 1.0, 0.08)
		proc.spread = 16.0
		var vrange: Vector2 = sp["vel"] as Vector2
		proc.initial_velocity_min = vrange.x
		proc.initial_velocity_max = vrange.y
		proc.gravity = Vector3(-0.08, 0.06, 0.04)
		var srange: Vector2 = sp["sc"] as Vector2
		proc.scale_min = srange.x
		proc.scale_max = srange.y
		var a: float = float(sp["alpha"])
		var sgrad := Gradient.new()
		sgrad.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
		sgrad.colors = PackedColorArray([
			Color("#5E656E", 0.0),
			Color("#6E7680", a),
			Color("#848C96", a * 0.65),
			Color("#8C949E", 0.0),
		])
		var stex := GradientTexture1D.new()
		stex.gradient = sgrad
		proc.color_ramp = stex
		OrganicFX.randomize_puff_rotation(proc)
		valley_smoke.process_material = proc
		valley_smoke.draw_pass_1 = OrganicFX.soft_puff_mesh(1.85)
		ctrl.env_root.add_child(valley_smoke)


static func _build_ridge_details(ctrl: Chapter1Controller) -> void:
	# Natural Zagros limestone stepping-stone ford across the rushing snowmelt river
	ctrl._place_prop(STEPPING_STONES_SCENE, Vector3(CROSSING_X, 0.0, CROSSING_Z), 0.0, Vector3.ONE)

	# Dayê's Makeshift Sanctuary: kelîm bedding only if Avin carried the kelîm uphill.
	var bedding_scene: PackedScene = DAYE_BEDDING_SCENE if GameState.prologue_choice == "kelim" else DAYE_SIMPLE_BLANKET_SCENE
	ctrl._place_prop(bedding_scene, Vector3(-5.15, Chapter1Controller.ridge_y(-5.15, 3.85), 3.85), -132.0, Vector3(1.05, 1.05, 1.05))
	ctrl._place_prop(FLEEING_BUNDLES_SCENE, Vector3(-6.45, Chapter1Controller.ridge_y(-6.45, 3.05), 3.05), -68.0, Vector3(1.0, 1.0, 1.0))
	_add_unlit_lamp(ctrl, Vector3(-4.15, Chapter1Controller.ridge_y(-4.15, 4.35), 4.35), 25.0, 1.1, 1.65, 5.8, true)

	# Xaltîka Şîrîn's Campfire Hearth
	ctrl._place_prop(BREAD_STATION_SCENE, Vector3(2.85, Chapter1Controller.ridge_y(2.85, 2.55), 2.55), -145.0, Vector3(1.08, 1.08, 1.08))
	ctrl._tea_tray_node = ctrl._place_prop(TEA_TRAY_SCENE, Vector3(1.92, Chapter1Controller.ridge_y(1.92, 3.28), 3.28), 22.0, Vector3(1.12, 1.12, 1.12))
	ctrl._tea_tray_node.visible = GameState.fire_restored
	ctrl._place_prop(KUZE_JUGS_SCENE, Vector3(3.75, Chapter1Controller.ridge_y(3.75, 1.85), 1.85), -45.0, Vector3(1.05, 1.05, 1.05))
	ctrl._place_prop(KUZE_JUGS_SCENE, Vector3(-7.45, Chapter1Controller.ridge_y(-7.45, -5.85), -5.85), 55.0, Vector3(0.95, 0.95, 0.95))
	_add_unlit_lamp(ctrl, Vector3(0.92, Chapter1Controller.ridge_y(0.92, 2.68), 2.68), -18.0, 1.05, 1.25, 4.6, true)

	# Neighboring Refugee Shelter & Hardy High-Alpine Zagros Terrain
	ctrl._place_prop(CAMP_TARP_SCENE, Vector3(7.1, Chapter1Controller.ridge_y(7.1, -7.8), -7.8), -32.0, Vector3(1.0, 1.0, 1.0), Vector3(3.0, 1.9, 2.0))
	ctrl._place_prop(HANGING_KELIM_SCENE, Vector3(8.55, Chapter1Controller.ridge_y(8.55, -7.3), -7.3), -122.0, Vector3(1.0, 1.0, 1.0))
	ctrl._place_prop(FLEEING_BUNDLES_SCENE, Vector3(6.2, Chapter1Controller.ridge_y(6.2, -6.2), -6.2), 38.0, Vector3(1.0, 1.0, 1.0))
	ctrl._place_prop(STONE_RUIN_SCENE, Vector3(10.0, Chapter1Controller.ridge_y(10.0, -5.8), -5.8), -108.0, Vector3(1.08, 1.08, 1.08))
	ctrl._place_prop(STONE_RUIN_SCENE, Vector3(7.4, Chapter1Controller.ridge_y(7.4, 8.2), 8.2), 28.0, Vector3(1.05, 1.0, 1.05))
	ctrl._place_prop(ROCK_SCENE, Vector3(-8.4, Chapter1Controller.ridge_y(-8.4, 5.2), 5.2), 34.0, Vector3(1.15, 1.05, 1.10))
	var south_oak: Node3D = ctrl._place_prop(GNARLED_OAK_SCENE, Vector3(-5.2, Chapter1Controller.ridge_y(-5.2, 9.4), 9.4), 45.0, Vector3(0.92, 0.92, 0.92))
	ctrl._sway_nodes.append(south_oak)

	# West Bank Terrace: Wild Cehter Thyme, Shepherd's Ruin & Tizbî Keepsake
	ctrl._place_prop(STONE_RUIN_SCENE, Vector3(-21.2, Chapter1Controller.ridge_y(-21.2, -5.4), -5.4), 52.0, Vector3(1.12, 1.12, 1.12))
	ctrl._tizbi_prop = ctrl._place_prop(TIZBI_SCENE, Vector3(-20.15, Chapter1Controller.ridge_y(-20.15, -4.85) + 0.06, -4.85), 35.0, Vector3(1.45, 1.45, 1.45))
	ctrl._cehter_prop = ctrl._place_prop(CEHTER_SCENE, Vector3(-20.2, Chapter1Controller.ridge_y(-20.2, 4.4), 4.4), 22.0, Vector3(1.45, 1.45, 1.45))
	ctrl._place_prop(SHRUB_THYME_SCENE, Vector3(-20.9, Chapter1Controller.ridge_y(-20.9, 4.9), 4.9), -30.0, Vector3(1.1, 1.1, 1.1))
	ctrl._place_prop(SHRUB_THYME_SCENE, Vector3(-19.5, Chapter1Controller.ridge_y(-19.5, 5.2), 5.2), 68.0, Vector3(0.95, 0.95, 0.95))
	ctrl._place_prop(SHRUB_THYME_SCENE, Vector3(-18.6, Chapter1Controller.ridge_y(-18.6, -2.6), -2.6), 115.0, Vector3(1.05, 1.05, 1.05))
	ctrl._place_prop(ROCK_SCENE, Vector3(-22.2, Chapter1Controller.ridge_y(-22.2, 0.4), 0.4), -24.0, Vector3(1.3, 1.2, 1.2))

	# Spare brass çira near Mam Rostem's lookout (stays dark)
	_add_unlit_lamp(ctrl, Vector3(9.45, Chapter1Controller.ridge_y(9.45, -0.75), -0.75), -40.0, 1.05, 0.0, 0.0, false)

	# Zagros highland thyme shrubs & weathered mountain grass tufts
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
		var t_inst: Node3D = ctrl._place_prop(f_scene, Vector3(pt.x, Chapter1Controller.ridge_y(pt.x, pt.y), pt.y), float(i * 41), Vector3(s, s, s))
		ctrl._sway_nodes.append(t_inst)

	# Sparse dry mountain thistles tucked against shaded stream rocks.
	var flower_pts: Array[Vector2] = [
		Vector2(-7.8, -5.2), Vector2(-1.2, -10.4),
	]
	for i in range(flower_pts.size()):
		var pt: Vector2 = flower_pts[i]
		var s: float = 0.88 + float(i % 3) * 0.14
		var f_inst: Node3D = ctrl._place_prop(FLOWER_SCENE, Vector3(pt.x, Chapter1Controller.ridge_y(pt.x, pt.y), pt.y), float(i * 59), Vector3(s, s, s))
		ctrl._sway_nodes.append(f_inst)

	# Handcrafted limestone stepping stones connecting the camp landmarks
	var step_mat := StandardMaterial3D.new()
	step_mat.albedo_color = Color("#CBC1B0")
	step_mat.roughness = 0.96
	OrganicFX.apply_ground_detail(step_mat, 0.06)
	var paths: Array[Array] = [
		[Vector2(-0.6, 7.2), Vector2(-2.2, 5.5), Vector2(-3.8, 4.2)],
		[Vector2(-3.0, 3.6), Vector2(-1.2, 3.0), Vector2(0.4, 2.5)],
		[Vector2(2.8, 1.0), Vector2(5.4, 0.2), Vector2(8.2, -0.8), Vector2(10.2, -1.4)],
		[Vector2(1.4, -0.2), Vector2(1.2, -3.4), Vector2(1.0, -6.8), Vector2(0.9, -9.6)],
		[Vector2(-2.4, 2.0), Vector2(-5.2, 1.8), Vector2(-7.6, 1.6)],
		[Vector2(-17.4, 1.8), Vector2(-18.8, 3.0), Vector2(-19.6, 4.0)],
		[Vector2(-17.6, 0.4), Vector2(-18.8, -1.8), Vector2(-19.8, -4.0)],
		[Vector2(-5.0, -1.5), Vector2(-6.6, -4.0), Vector2(-7.6, -6.0)],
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
			slab.position = Vector3(pv.x, Chapter1Controller.ridge_y(pv.x, pv.y) + 0.015, pv.y)
			slab.rotation_degrees = Vector3(shape_rng.randf_range(-2.0, 2.0), rng.randf_range(-28.0, 28.0), shape_rng.randf_range(-2.0, 2.0))
			ctrl.env_root.add_child(slab)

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
	ctrl.env_root.add_child(canyon_mist)


## A brass çira that starts cold: its flame surface is hidden and its light is off.
static func _add_unlit_lamp(ctrl: Chapter1Controller, pos: Vector3, rot_y: float, sc: float, energy: float, light_range: float, dusk: bool) -> void:
	var lamp: Node3D = ctrl._place_prop(CIRA_LAMP_SCENE, pos, rot_y, Vector3.ONE * sc)
	ctrl._hide_surfaces_with_material(lamp, "Mat_LampFlame")
	if not dusk:
		return
	var lt := OmniLight3D.new()
	lt.light_color = Color("#FFAA4A")
	lt.light_energy = energy
	lt.omni_range = light_range
	lt.position = pos + Vector3(0.0, 0.5, 0.0)
	lt.visible = false
	ctrl.env_root.add_child(lt)
	ctrl._dusk_lamps.append({"lamp": lamp, "light": lt})


static func _build_mountain_river(ctrl: Chapter1Controller) -> void:
	var river_mat := ShaderMaterial.new()
	river_mat.shader = RIVER_SHADER
	river_mat.set_shader_parameter("flow_speed", 0.62)
	river_mat.set_shader_parameter("foam_amount", 0.4)
	river_mat.set_shader_parameter("deep_color", Color(0.17, 0.23, 0.27))
	river_mat.set_shader_parameter("mid_color", Color(0.25, 0.32, 0.36))
	river_mat.set_shader_parameter("shallow_color", Color(0.36, 0.43, 0.45))
	river_mat.set_shader_parameter("streak_color", Color(0.52, 0.59, 0.61))
	river_mat.set_shader_parameter("foam_color", Color(0.78, 0.81, 0.82))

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
		var bend_x: float = sin(vz * 0.14) * 0.75
		var water_y: float = Chapter1Controller.ridge_y(river_x, vz) + 0.58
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
	ctrl.env_root.add_child(river_inst)
	for sz: float in [11.0, -1.0, -13.0]:
		var sx: float = river_x + sin(sz * 0.14) * 0.75
		var water := AudioManager.make_spatial_loop("river", -1.0, 32.0)
		water.position = Vector3(sx, Chapter1Controller.ridge_y(sx, sz) + 0.6, sz)
		ctrl.env_root.add_child(water)

	var river_boulders: Array[Dictionary] = [
		{"pos": Vector3(-11.2, Chapter1Controller.ridge_y(-11.2, -13.5), -13.5), "rot": 18.0,  "sc": Vector3(1.1, 0.9, 1.0)},
		{"pos": Vector3(-14.1, Chapter1Controller.ridge_y(-14.1, -9.2), -9.2),   "rot": -40.0, "sc": Vector3(1.3, 1.0, 1.1)},
		{"pos": Vector3(-11.8, Chapter1Controller.ridge_y(-11.8, -4.5), -4.5),   "rot": 55.0,  "sc": Vector3(0.95, 0.8, 0.9)},
		{"pos": Vector3(-13.6, Chapter1Controller.ridge_y(-13.6, -1.6), -1.6),   "rot": -22.0, "sc": Vector3(1.25, 0.95, 1.1)},
		{"pos": Vector3(-11.0, Chapter1Controller.ridge_y(-11.0, 7.2), 7.2),     "rot": 32.0,  "sc": Vector3(1.15, 0.85, 1.0)},
		{"pos": Vector3(-9.5,  Chapter1Controller.ridge_y(-9.5, -11.0), -11.0),  "rot": 12.0,  "sc": Vector3(1.4, 1.1, 1.2)},
		{"pos": Vector3(-9.4,  Chapter1Controller.ridge_y(-9.4, -1.8), -1.8),    "rot": -35.0, "sc": Vector3(1.3, 1.0, 1.2)},
		{"pos": Vector3(-16.2, Chapter1Controller.ridge_y(-16.2, -6.0), -6.0),   "rot": 42.0,  "sc": Vector3(1.8, 1.6, 1.5)},
		{"pos": Vector3(-16.4, Chapter1Controller.ridge_y(-16.4, 4.0), 4.0),     "rot": -15.0, "sc": Vector3(1.7, 1.5, 1.4)},
	]
	for rb in river_boulders:
		ctrl._place_prop(ROCK_SCENE, rb["pos"], rb["rot"], rb["sc"])

	var spray := GPUParticles3D.new()
	spray.name = "RiverMistSpray"
	spray.position = Vector3(-12.5, Chapter1Controller.ridge_y(-12.5, -6.5) + 0.9, -6.5)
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
	ctrl.env_root.add_child(spray)


static func _build_zagros_mountains(ctrl: Chapter1Controller) -> void:
	# The same valley walls the Prologue shows around this plateau (MountainRange), in
	# Chapter I's coordinates: the western wall wrapping round behind the ridge as the
	# northern massif, the far side of the open eastern valley, and distant ranges north.
	# Each foot line runs with the valley on its left.
	var foot_y := func(x: float, z: float) -> float:
		return ctrl._ground.height(x, z) - 0.4
	var mat: ShaderMaterial = MountainRange.default_material()
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(84.0, 0.0, -54.0), Vector3(34.0, 0.0, -44.0), Vector3(-4.0, 0.0, -40.0),
		Vector3(-60.0, 0.0, -36.0),
	]), {
		"seed": 3105, "foot_y": foot_y, "material": mat, "ground_color": Color("#978972"), "name": "NorthMassif",
		"talus": Vector2(12.0, 6.0),
		"bands": [Vector3(16.0, 8.0, 4.0), Vector3(28.0, 14.0, 6.0), Vector3(18.0, 10.0, 6.0), Vector3(14.0, 0.0, 0.0)],
		"crest": Vector2(22.0, 10.0), "taper": Vector2(30.0, 6.0),
	}))
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(-37.0, 0.0, -68.0), Vector3(-37.0, 0.0, -12.0), Vector3(-34.0, 0.0, 20.0),
		Vector3(-35.0, 0.0, 60.0), Vector3(-30.0, 0.0, 110.0),
	]), {
		"seed": 3101, "foot_y": foot_y, "material": mat, "ground_color": Color("#978972"), "name": "WestValleyWall",
		"talus": Vector2(12.0, 6.0),
		"bands": [Vector3(14.0, 8.0, 4.0), Vector3(26.0, 14.0, 6.0), Vector3(18.0, 10.0, 6.0), Vector3(14.0, 0.0, 0.0)],
		"crest": Vector2(22.0, 10.0), "taper": Vector2(6.0, 30.0),
	}))
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(154.0, -30.0, 156.0), Vector3(144.0, -30.0, 76.0), Vector3(132.0, -30.0, -4.0),
		Vector3(114.0, -30.0, -84.0), Vector3(64.0, -30.0, -134.0),
	]), {
		"seed": 3103, "material": mat, "ground_color": Color("#978972"), "name": "FarEastRange", "shadows": false, "step": 4.0,
		"talus": Vector2(20.0, 8.0),
		"bands": [Vector3(20.0, 14.0, 8.0), Vector3(34.0, 18.0, 10.0), Vector3(24.0, 0.0, 0.0)],
		"crest": Vector2(30.0, 14.0), "taper": Vector2(10.0, 50.0), "valley_floor": Vector2(112.0, 16.0),
		"block": 1.8, "fold": 12.0, "scatter_scale": 1.6,
	}))
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(304.0, -32.0, -214.0), Vector3(164.0, -32.0, -184.0), Vector3(44.0, -32.0, -174.0),
		Vector3(-76.0, -32.0, -184.0), Vector3(-196.0, -32.0, -214.0),
	]), {
		"seed": 3104, "material": mat, "ground_color": Color("#978972"), "name": "FarNorthRange", "shadows": false, "step": 6.0,
		"talus": Vector2(30.0, 12.0),
		"bands": [Vector3(30.0, 24.0, 12.0), Vector3(46.0, 26.0, 14.0), Vector3(30.0, 0.0, 0.0)],
		"crest": Vector2(40.0, 24.0), "taper": 0.0, "valley_floor": Vector2(140.0, 0.0),
		"block": 2.6, "fold": 20.0, "scatter_scale": 2.4,
	}))


## The trucks Mam Rostem warns of: a dust plume crawling along the valley road far below the
## eastern edge (the valley floor lies about 30 m under the ledge). Returned unmoved; the
## controller drives it along the road.
static func make_valley_dust(ctrl: Chapter1Controller) -> Node3D:
	var holder := Node3D.new()
	holder.name = "ValleyDust"
	holder.position = Chapter1Controller.VALLEY_ROAD_FROM
	ctrl.env_root.add_child(holder)
	var p := GPUParticles3D.new()
	p.name = "TruckDust"
	p.amount = 46
	p.lifetime = 10.0
	p.preprocess = 4.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-40.0, -6.0, -40.0), Vector3(80.0, 30.0, 80.0))
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 1.6
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 35.0
	proc.initial_velocity_min = 0.5
	proc.initial_velocity_max = 1.3
	proc.gravity = Vector3(0.25, 0.05, 0.0)
	proc.damping_min = 0.2
	proc.damping_max = 0.4
	proc.scale_min = 3.0
	proc.scale_max = 6.5
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.15, 0.7, 1.0])
	grad.colors = PackedColorArray([
		Color(0.66, 0.58, 0.47, 0.0), Color(0.64, 0.57, 0.46, 0.42),
		Color(0.6, 0.55, 0.48, 0.22), Color(0.58, 0.55, 0.5, 0.0),
	])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	proc.color_ramp = gtex
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	p.process_material = proc
	p.draw_pass_1 = quad
	holder.add_child(p)
	return holder
