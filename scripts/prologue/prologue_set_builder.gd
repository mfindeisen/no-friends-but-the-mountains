extends RefCounted
class_name PrologueSetBuilder

## Builds the Prologue 3D environment: stepped Hawraman village terrain, corridor boundaries,
## terraced houses, courtyard & alley details, cobblestones, wall rubble, embers, and Zagros backdrop.

const HOUSE_EYWAN: PackedScene = preload("res://assets/models/kurdish_house.glb")
const HOUSE_TOWER: PackedScene = preload("res://assets/models/kurdish_house_stone_tower.glb")
const HOUSE_TOWER_BURNED: PackedScene = preload("res://assets/models/kurdish_house_stone_tower_burned.glb")
const HOUSE_HUT: PackedScene = preload("res://assets/models/kurdish_house_low_hut.glb")
const HOUSE_HUT_BURNED: PackedScene = preload("res://assets/models/kurdish_house_low_hut_burned.glb")
const HOUSE_TERRACE: PackedScene = preload("res://assets/models/kurdish_house_terrace.glb")
const MTN_PEAK: PackedScene = preload("res://assets/models/zagros_mountain_peak.glb")
const CLIFF_WALL: PackedScene = preload("res://assets/models/zagros_cliff_wall.glb")

const WALL_SCENE: PackedScene = preload("res://assets/models/dry_stone_wall.glb")
const TANUR_SCENE: PackedScene = preload("res://assets/models/tanur_oven.glb")
const CART_SCENE: PackedScene = preload("res://assets/models/wooden_cart.glb")
const OAK_SCENE: PackedScene = preload("res://assets/models/beru_oak.glb")
const ROCK_SCENE: PackedScene = preload("res://assets/models/limestone_rock.glb")
const KELIM_SCENE: PackedScene = preload("res://assets/models/kelim_rolled.glb")
const PHOTO_SCENE: PackedScene = preload("res://assets/models/family_photo.glb")
const TUFT_SCENE: PackedScene = preload("res://assets/models/cozy_foliage_tuft.glb")
const FLOWER_SCENE: PackedScene = preload("res://assets/models/mountain_flowers.glb")
const TORCH_MESALE_SCENE: PackedScene = preload("res://assets/models/kurdish_torch_mesale.glb")
const HANGING_KELIM_SCENE: PackedScene = preload("res://assets/models/hanging_kelim_rug.glb")
const CIRA_LAMP_SCENE: PackedScene = preload("res://assets/models/kurdish_cira_lamp.glb")
const TEMBUR_SCENE: PackedScene = preload("res://assets/models/kurdish_tembur.glb")
const KUZE_JUGS_SCENE: PackedScene = preload("res://assets/models/copper_kuze_jugs.glb")
const STONE_KANI_SCENE: PackedScene = preload("res://assets/models/stone_kani_fountain.glb")
const WOODEN_LADDER_SCENE: PackedScene = preload("res://assets/models/kurdish_wooden_ladder.glb")
const DRIED_POM_SCENE: PackedScene = preload("res://assets/models/dried_pomegranates_peppers.glb")
const FLEEING_BUNDLES_SCENE: PackedScene = preload("res://assets/models/fleeing_bundles_suitcase.glb")
const POM_TREE_SCENE: PackedScene = preload("res://assets/models/zagros_pomegranate_tree.glb")
const POPLAR_SCENE: PackedScene = preload("res://assets/models/zagros_poplar_spindar.glb")
const WALNUT_SCENE: PackedScene = preload("res://assets/models/zagros_orchard_walnut.glb")
const GNARLED_OAK_SCENE: PackedScene = preload("res://assets/models/zagros_oak_gnarled.glb")
const PISTACHIO_SCENE: PackedScene = preload("res://assets/models/zagros_pistachio_scrub.glb")
const JUNIPER_SCENE: PackedScene = preload("res://assets/models/zagros_juniper_ledge.glb")
const DEADWOOD_SCENE: PackedScene = preload("res://assets/models/zagros_deadwood_branches.glb")
const SHRUB_THYME_SCENE: PackedScene = preload("res://assets/models/zagros_shrub_thyme.glb")
const STONE_RUIN_SCENE: PackedScene = preload("res://assets/models/stone_ruin_arch.glb")


static func build(ctrl: PrologueController) -> void:
	_build_terrain(ctrl)
	_build_corridor_boundaries(ctrl)
	_build_village_props(ctrl)
	ctrl._drifting_ash = OrganicFX.make_drifting_ash()
	ctrl._drifting_ash.position = Vector3(0.0, PrologueController.slope_y(0.0) + 3.6, 0.0)
	ctrl.env_root.add_child(ctrl._drifting_ash)
	_build_village_details(ctrl)
	_build_cobblestone_path(ctrl)
	_build_wall_rubble(ctrl)
	_build_global_embers(ctrl)
	_build_zagros_backdrop_mountains(ctrl)


static func _build_terrain(ctrl: PrologueController) -> void:
	var x_min: float = -34.0
	var x_max: float = 34.0
	var z_min: float = -108.0
	var z_max: float = 20.0
	var cols: int = 64
	var rows: int = 120

	var verts: Array[Vector3] = []
	var colors: Array[Color] = []

	for r in range(rows + 1):
		var vz: float = lerpf(z_max, z_min, float(r) / float(rows))
		var base_y: float = PrologueController.slope_y(vz)
		for c in range(cols + 1):
			var vx: float = lerpf(x_min, x_max, float(c) / float(cols))
			var dist_from_road: float = absf(vx)
			# Steeper amphitheater Zagros hillside rising on both flanks; deepens through the upper stone pass
			var gorge_t: float = clampf((-vz - 42.0) / 36.0, 0.0, 1.0)
			var corridor_half: float = lerpf(4.8, 3.8, gorge_t)
			var flank_slope: float = lerpf(0.34, 0.62, gorge_t)
			var edge_rise: float = maxf(0.0, dist_from_road - corridor_half) * flank_slope
			var rocky_noise: float = sin(vx * 0.55 + vz * 0.4) * 0.14 * clampf((dist_from_road - 3.5) / 6.0, 0.0, 1.0)
			var vy: float = base_y + edge_rise + rocky_noise
			verts.append(Vector3(vx, vy, vz))

			var pass_t: float = clampf((-vz - 36.0) / 28.0, 0.0, 1.0)
			# Sun-baked dry limestone & dusty earth: retains chalky-warm undertone even at night.
			var road_col: Color = Color("#5A4F44").lerp(Color("#8E8375"), pass_t)
			var verge_col: Color = Color("#4B443C").lerp(Color("#7A7063"), pass_t)
			var col_mix: float = clampf((dist_from_road - 2.6) / 4.0, 0.0, 1.0)
			var col: Color = road_col.lerp(verge_col, col_mix)
			col.a = col_mix # wildness for GroundKit: trodden alley 0, verges 1
			colors.append(col)

	var mat: ShaderMaterial = GroundKit.terrain_material({
		"grass_color": Color("#59543D"),
		"grass_amount": 0.38,
		"dark_mul": Vector3(0.80, 0.78, 0.75),
		"light_mul": Vector3(1.12, 1.09, 1.02),
	})
	ctrl._ground = GroundKit.build_terrain(
		ctrl.env_root, x_min, x_max, z_min, z_max, cols, rows, verts, colors, mat,
		"ZagrosTerrain", "TerrainCollider"
	)
	_scatter_ground_life(ctrl)


## Dry grass and thorn cushions on the verges, pebbles and fallen wall stones
## everywhere along the alley.
static func _scatter_ground_life(ctrl: PrologueController) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1988
	var near_alley := func(x: float, z: float) -> float:
		return clampf(1.0 - (absf(x) - 9.0) / 8.0, 0.0, 1.0)
	GroundKit.scatter_tufts(ctrl.env_root, ctrl._ground, rng, 2200, [
		[GroundKit.Tuft.DRY_GRASS, 6.0, Color("#A4946E")],
		[GroundKit.Tuft.GRASS, 1.8, Color("#6C6B4B")],
		[GroundKit.Tuft.THORN, 2.0, Color("#817A5C")],
	], func(x: float, z: float) -> float: return ctrl._ground.wild_at(x, z) * near_alley.call(x, z))
	GroundKit.scatter_pebbles(ctrl.env_root, ctrl._ground, rng, 1000, [Color("#9E9282"), Color("#897E70"), Color("#B0A28C"), Color("#786E62")],
		func(x: float, z: float) -> float: return (0.35 + 0.65 * ctrl._ground.wild_at(x, z)) * near_alley.call(x, z))


static func _build_corridor_boundaries(ctrl: PrologueController) -> void:
	# Lower village alley (x = ±5.2) tapering smoothly into the upper limestone passage (x = ±4.1)
	var walls: Array[Dictionary] = [
		{"pos": Vector3(-5.2, 6.5, -17.0),  "size": Vector3(1.0, 18.0, 58.0), "rot": 0.0},
		{"pos": Vector3(5.2, 6.5, -17.0),   "size": Vector3(1.0, 18.0, 58.0), "rot": 0.0},
		{"pos": Vector3(-4.65, 11.0, -46.0),"size": Vector3(1.0, 18.0, 3.6),  "rot": -20.0},
		{"pos": Vector3(4.65, 11.0, -46.0), "size": Vector3(1.0, 18.0, 3.6),  "rot": 20.0},
		{"pos": Vector3(-4.1, 14.0, -68.5), "size": Vector3(1.0, 22.0, 45.0), "rot": 0.0},
		{"pos": Vector3(4.1, 14.0, -68.5),  "size": Vector3(1.0, 22.0, 45.0), "rot": 0.0},
		{"pos": Vector3(0.0, 2.0, 11.2),    "size": Vector3(14.0, 6.0, 1.0),  "rot": 0.0},
		{"pos": Vector3(0.0, 18.0, -90.5),  "size": Vector3(14.0, 14.0, 1.0), "rot": 0.0},
	]
	for w in walls:
		ctrl._add_boundary_wall("CorridorBoundary", w["pos"], w["size"], float(w["rot"]))


static func _build_village_props(ctrl: PrologueController) -> void:
	# --- Beat 1: Family Courtyard (z = 10 to 2) ---
	ctrl._place_prop(HOUSE_EYWAN, Vector3(-6.8, PrologueController.slope_y(4.5), 4.5), -90.0, Vector3.ONE, Vector3(6.0, 4.4, 4.8))
	var courtyard_hut: Node3D = ctrl._place_prop(HOUSE_HUT_BURNED, Vector3(6.6, PrologueController.slope_y(6.4), 6.4), 102.0, Vector3(1.05, 1.05, 1.05), Vector3(4.6, 3.0, 3.6))
	ctrl._burning_houses["courtyard_hut"] = courtyard_hut
	ctrl._setup_house_cutaway(courtyard_hut)
	ctrl._place_prop(TANUR_SCENE, Vector3(3.5, PrologueController.slope_y(5.8), 5.8), -25.0, Vector3.ONE, Vector3(1.2, 1.0, 1.2))
	ctrl._place_prop(WALL_SCENE, Vector3(4.2, PrologueController.slope_y(9.2), 9.2), 18.0)
	ctrl._place_prop(WALL_SCENE, Vector3(-3.8, PrologueController.slope_y(9.6), 9.6), -12.0)
	ctrl._place_prop(WALL_SCENE, Vector3(4.5, PrologueController.slope_y(2.4), 2.4), 88.0)

	# Doorstep Choice objects on the family stone threshold
	ctrl._doorstep_kelim_node = ctrl._place_prop(KELIM_SCENE, Vector3(-3.2, PrologueController.slope_y(4.9), 4.9), 22.0)
	ctrl._doorstep_photo_node = ctrl._place_prop(PHOTO_SCENE, Vector3(-3.15, PrologueController.slope_y(3.85) + 0.06, 3.85), 80.0, Vector3(1.5, 1.5, 1.5))
	ctrl._doorstep_photo_node.rotation_degrees = Vector3(-76.0, 75.0, 0.0)

	ctrl._doorstep_light = OmniLight3D.new()
	ctrl._doorstep_light.name = "DoorstepGlow"
	ctrl._doorstep_light.light_color = Color("#F2A93B")
	ctrl._doorstep_light.light_energy = 2.6
	ctrl._doorstep_light.omni_range = 6.5
	ctrl._doorstep_light.position = Vector3(-2.9, PrologueController.slope_y(4.3) + 1.4, 4.3)
	ctrl.env_root.add_child(ctrl._doorstep_light)

	ctrl._doorstep_zone = ctrl._add_interact_zone(
		"DoorstepChoiceZone",
		Vector3(-2.6, PrologueController.slope_y(4.3) + 0.9, 4.3),
		1.0,
		"Pause at the family doorstep",
		false,
		ctrl._on_doorstep_interacted,
		ctrl.triggers_root
	)

	# --- Beat 2: Varied Hawraman Stepped Amphitheater Alley ---
	var house_placements: Array[Dictionary] = [
		{"key": "alley_tower", "scene": HOUSE_TOWER_BURNED, "pos": Vector3(-7.0, PrologueController.slope_y(-3.8) + 0.4, -3.8), "rot": -82.0, "sc": Vector3(1.0, 1.0, 1.0), "blk": Vector3(4.3, 5.4, 4.0)},
		{"scene": HOUSE_TERRACE, "pos": Vector3(7.6, PrologueController.slope_y(-2.8) + 0.5, -2.8), "rot": 94.0, "sc": Vector3(0.98, 1.0, 0.98), "blk": Vector3(6.4, 4.8, 4.8)},
		{"scene": HOUSE_TERRACE, "pos": Vector3(-7.8, PrologueController.slope_y(-12.5) + 0.6, -12.5), "rot": -94.0, "sc": Vector3(1.02, 1.05, 1.0), "blk": Vector3(6.4, 4.8, 4.8)},
		{"key": "mid_hut", "scene": HOUSE_HUT_BURNED, "pos": Vector3(6.8, PrologueController.slope_y(-11.0) + 0.4, -11.0), "rot": 82.0, "sc": Vector3(1.08, 1.05, 1.0), "blk": Vector3(4.8, 3.0, 3.8)},
		{"key": "upper_eywan", "scene": HOUSE_EYWAN, "pos": Vector3(-7.6, PrologueController.slope_y(-21.5) + 0.5, -21.5), "rot": -86.0, "sc": Vector3(0.95, 1.02, 0.95), "blk": Vector3(6.0, 4.4, 4.8)},
		{"scene": HOUSE_TOWER, "pos": Vector3(7.2, PrologueController.slope_y(-19.5) + 0.5, -19.5), "rot": 98.0, "sc": Vector3(1.04, 1.08, 1.04), "blk": Vector3(4.4, 5.6, 4.2)},
		{"scene": HOUSE_HUT, "pos": Vector3(-6.8, PrologueController.slope_y(-29.5) + 0.4, -29.5), "rot": -78.0, "sc": Vector3(1.0, 1.0, 1.0), "blk": Vector3(4.6, 3.0, 3.6)},

		{"scene": HOUSE_EYWAN, "pos": Vector3(-13.8, PrologueController.slope_y(-1.0) + 3.6, -1.0), "rot": -85.0, "sc": Vector3(1.0, 1.05, 1.0), "blk": Vector3.ZERO},
		{"key": "hill_tower", "scene": HOUSE_TOWER_BURNED, "pos": Vector3(-14.2, PrologueController.slope_y(-10.0) + 4.0, -10.0), "rot": -92.0, "sc": Vector3(1.05, 1.1, 1.05), "blk": Vector3.ZERO},
		{"scene": HOUSE_HUT, "pos": Vector3(-13.5, PrologueController.slope_y(-18.5) + 3.8, -18.5), "rot": -80.0, "sc": Vector3(1.1, 1.05, 1.1), "blk": Vector3.ZERO},
		{"scene": HOUSE_TERRACE, "pos": Vector3(14.0, PrologueController.slope_y(-7.5) + 3.7, -7.5), "rot": 96.0, "sc": Vector3(1.05, 1.05, 1.05), "blk": Vector3.ZERO},
		{"scene": HOUSE_EYWAN, "pos": Vector3(14.5, PrologueController.slope_y(-17.0) + 4.1, -17.0), "rot": 88.0, "sc": Vector3(1.0, 1.0, 1.0), "blk": Vector3.ZERO},
		{"scene": HOUSE_TOWER, "pos": Vector3(-20.5, PrologueController.slope_y(-13.0) + 7.2, -13.0), "rot": -84.0, "sc": Vector3(1.1, 1.15, 1.1), "blk": Vector3.ZERO},
		{"scene": HOUSE_TERRACE, "pos": Vector3(20.5, PrologueController.slope_y(-12.5) + 7.0, -12.5), "rot": 92.0, "sc": Vector3(1.08, 1.1, 1.08), "blk": Vector3.ZERO},
	]
	for hp in house_placements:
		var inst: Node3D = ctrl._place_prop(hp["scene"], hp["pos"], hp["rot"], hp["sc"], hp["blk"])
		if hp.has("key"):
			ctrl._burning_houses[String(hp["key"])] = inst
		var hpos: Vector3 = hp["pos"] as Vector3
		if hpos.x > 0.0 and hpos.x < 10.0:
			ctrl._setup_house_cutaway(inst)

	for z_wall in [-0.5, -8.5, -17.5, -25.0, -33.0]:
		ctrl._place_prop(WALL_SCENE, Vector3(-4.5, PrologueController.slope_y(z_wall), z_wall), 90.0)
		ctrl._place_prop(WALL_SCENE, Vector3(4.5, PrologueController.slope_y(z_wall + 1.4), z_wall + 1.4), 90.0)

	# --- Beat 3: Overturned Cart Bottleneck (z = -27) ---
	ctrl._place_prop(CART_SCENE, Vector3(-1.35, PrologueController.slope_y(-27.0), -27.0), 28.0, Vector3.ONE, Vector3(2.2, 1.6, 2.8))
	ctrl._place_prop(TANUR_SCENE, Vector3(3.4, PrologueController.slope_y(-29.5), -29.5), 40.0, Vector3.ONE, Vector3(1.2, 1.0, 1.2))

	# --- Beat 4 & 5: Searchlight Ridge & Long Rocky Limestone Mountain Passage (z = -37 to -92) ---
	# Tier 1: continuous flanking angular limestone walls forming a genuine mountain defile
	# flush along the walkable corridor edge (|x| >= 3.55 + sc.x * 1.65 -> zero rock clipping),
	# rising taller as the trail climbs and widening past z = -84 toward the high Zagros ridges.
	var rock_placements: Array[Dictionary] = [
		{"pos": Vector3(-6.8, PrologueController.slope_y(-37.0), -37.0), "rot": 15.0,  "sc": Vector3(1.4, 1.3, 1.3)},
		{"pos": Vector3(6.8,  PrologueController.slope_y(-39.5), -39.5), "rot": -35.0, "sc": Vector3(1.4, 1.4, 1.3)},
		{"pos": Vector3(-6.9, PrologueController.slope_y(-46.5), -46.5), "rot": 60.0,  "sc": Vector3(1.7, 1.7, 1.6)},
		{"pos": Vector3(7.0,  PrologueController.slope_y(-48.0), -48.0), "rot": -20.0, "sc": Vector3(1.7, 1.8, 1.6)},
		{"pos": Vector3(-6.8, PrologueController.slope_y(-52.5), -52.5), "rot": 32.0,  "sc": Vector3(1.9, 2.1, 1.8)},
		{"pos": Vector3(6.9,  PrologueController.slope_y(-54.0), -54.0), "rot": -52.0, "sc": Vector3(1.9, 2.2, 1.8)},
		{"pos": Vector3(-7.0, PrologueController.slope_y(-58.5), -58.5), "rot": 12.0,  "sc": Vector3(2.0, 2.4, 2.0)},
		{"pos": Vector3(7.1,  PrologueController.slope_y(-60.0), -60.0), "rot": -38.0, "sc": Vector3(2.1, 2.5, 2.0)},
		{"pos": Vector3(-7.2, PrologueController.slope_y(-64.5), -64.5), "rot": 48.0,  "sc": Vector3(2.2, 2.7, 2.1)},
		{"pos": Vector3(7.3,  PrologueController.slope_y(-66.0), -66.0), "rot": -24.0, "sc": Vector3(2.2, 2.8, 2.1)},
		{"pos": Vector3(-7.5, PrologueController.slope_y(-71.0), -71.0), "rot": 22.0,  "sc": Vector3(2.3, 3.0, 2.2)},
		{"pos": Vector3(7.6,  PrologueController.slope_y(-72.5), -72.5), "rot": -44.0, "sc": Vector3(2.4, 3.1, 2.2)},
		{"pos": Vector3(-7.9, PrologueController.slope_y(-78.0), -78.0), "rot": 58.0,  "sc": Vector3(2.5, 3.3, 2.4)},
		{"pos": Vector3(8.0,  PrologueController.slope_y(-79.5), -79.5), "rot": -30.0, "sc": Vector3(2.6, 3.4, 2.4)},
		{"pos": Vector3(-9.2, PrologueController.slope_y(-85.5), -85.5), "rot": 18.0,  "sc": Vector3(2.7, 3.5, 2.5)},
		{"pos": Vector3(9.4,  PrologueController.slope_y(-87.0), -87.0), "rot": -36.0, "sc": Vector3(2.8, 3.6, 2.5)},
		{"pos": Vector3(-11.2, PrologueController.slope_y(-92.5), -92.5),"rot": 42.0,  "sc": Vector3(3.0, 3.7, 2.6)},
		{"pos": Vector3(11.4,  PrologueController.slope_y(-93.5), -93.5),"rot": -48.0, "sc": Vector3(3.0, 3.8, 2.6)},
		# Tier 2: upper stepped limestone benches rising along both gorge flanks into the cliff walls
		{"pos": Vector3(-12.2, PrologueController.slope_y(-54.0) + 3.4, -54.0), "rot": 70.0,  "sc": Vector3(2.6, 2.9, 2.3)},
		{"pos": Vector3(12.5,  PrologueController.slope_y(-56.0) + 3.6, -56.0), "rot": -65.0, "sc": Vector3(2.6, 3.0, 2.3)},
		{"pos": Vector3(-12.8, PrologueController.slope_y(-64.0) + 4.3, -64.0), "rot": 35.0,  "sc": Vector3(2.9, 3.4, 2.6)},
		{"pos": Vector3(13.2,  PrologueController.slope_y(-66.0) + 4.5, -66.0), "rot": -42.0, "sc": Vector3(3.0, 3.5, 2.6)},
		{"pos": Vector3(-13.6, PrologueController.slope_y(-74.0) + 5.0, -74.0), "rot": 52.0,  "sc": Vector3(3.2, 3.8, 2.8)},
		{"pos": Vector3(14.0,  PrologueController.slope_y(-76.0) + 5.2, -76.0), "rot": -55.0, "sc": Vector3(3.2, 3.9, 2.8)},
		{"pos": Vector3(-15.0, PrologueController.slope_y(-84.5) + 5.6, -84.5), "rot": 24.0,  "sc": Vector3(3.4, 4.1, 3.0)},
		{"pos": Vector3(15.4,  PrologueController.slope_y(-86.5) + 5.8, -86.5), "rot": -28.0, "sc": Vector3(3.4, 4.2, 3.0)},
	]
	for rp in rock_placements:
		ctrl._place_prop(ROCK_SCENE, rp["pos"], rp["rot"], rp["sc"])

	# Shepherd's angular limestone cairns marking the farewell spot and the mouth of the high pass
	Chapter2SetBuilder._build_limestone_cairn(ctrl, Vector3(2.95, PrologueController.slope_y(-63.5), -63.5), 0, false)
	Chapter2SetBuilder._build_limestone_cairn(ctrl, Vector3(-2.90, PrologueController.slope_y(-75.0), -75.0), 1, false)

	var oak_placements: Array[Dictionary] = [
		{"pos": Vector3(-5.6, PrologueController.slope_y(-42.5), -42.5), "rot": 20.0,  "sc": Vector3(1.05, 1.05, 1.05)},
		{"pos": Vector3(5.8,  PrologueController.slope_y(-45.5), -45.5), "rot": -45.0, "sc": Vector3(1.15, 1.1, 1.15)},
		{"pos": Vector3(-4.8, PrologueController.slope_y(-52.5), -52.5), "rot": 85.0,  "sc": Vector3(1.05, 1.05, 1.05)},
		{"pos": Vector3(5.0,  PrologueController.slope_y(-58.5), -58.5), "rot": -15.0, "sc": Vector3(0.92, 0.92, 0.92)},
		{"pos": Vector3(-4.9, PrologueController.slope_y(-68.0), -68.0), "rot": 35.0,  "sc": Vector3(0.84, 0.84, 0.84)},
	]
	for op in oak_placements:
		var oak_inst: Node3D = ctrl._place_prop(OAK_SCENE, op["pos"], op["rot"], op["sc"])
		ctrl._sway_nodes.append(oak_inst)

	# Ledge juniper scrub clinging to the high limestone pass walls
	for jz in [-56.0, -62.0, -69.5, -76.5, -83.5]:
		var side: float = -3.75 if int(absf(jz)) % 2 == 0 else 3.75
		var jun: Node3D = ctrl._place_prop(JUNIPER_SCENE, Vector3(side, PrologueController.slope_y(jz) + 0.12, jz), jz * 11.0, Vector3(0.92, 0.92, 0.92))
		ctrl._sway_nodes.append(jun)

	# Cool alpine moonlight & drifting pass mist guiding the eye out into the high mountains
	var pass_light := OmniLight3D.new()
	pass_light.name = "MountainPassGlow"
	pass_light.light_color = Color("#9EAAB5")
	pass_light.light_energy = 3.5
	pass_light.omni_range = 24.0
	pass_light.position = Vector3(0.0, PrologueController.slope_y(-78.0) + 4.2, -78.0)
	ctrl.env_root.add_child(pass_light)

	var pass_mist := GPUParticles3D.new()
	pass_mist.name = "UpperPassMist"
	pass_mist.position = Vector3(0.0, PrologueController.slope_y(-74.0) + 2.4, -74.0)
	pass_mist.amount = 28
	pass_mist.lifetime = 9.5
	pass_mist.preprocess = 5.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(8.5, 2.4, 22.0)
	pm.direction = Vector3(0.65, 0.08, 0.25)
	pm.spread = 18.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0.0, 0.02, 0.0)
	pm.scale_min = 3.2
	pm.scale_max = 6.5
	var pmg := Gradient.new()
	pmg.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
	pmg.colors = PackedColorArray([Color("#8998AA", 0.0), Color("#A4B4C6", 0.22), Color("#94A5B8", 0.16), Color("#8998AA", 0.0)])
	var pmgt := GradientTexture1D.new()
	pmgt.gradient = pmg
	pm.color_ramp = pmgt
	OrganicFX.randomize_puff_rotation(pm)
	pass_mist.process_material = pm
	pass_mist.draw_pass_1 = OrganicFX.soft_puff_mesh(1.8)
	ctrl.env_root.add_child(pass_mist)


static func _build_village_details(ctrl: PrologueController) -> void:
	# 1. Family Courtyard
	ctrl._place_prop(CIRA_LAMP_SCENE, Vector3(-3.45, PrologueController.slope_y(4.35), 4.35), 25.0, Vector3(1.15, 1.15, 1.15))
	ctrl._place_prop(TEMBUR_SCENE, Vector3(-4.15, PrologueController.slope_y(5.55), 5.55), 78.0, Vector3(1.05, 1.05, 1.05))
	ctrl._place_prop(KUZE_JUGS_SCENE, Vector3(2.95, PrologueController.slope_y(6.75), 6.75), -35.0, Vector3(1.05, 1.05, 1.05))
	ctrl._place_prop(DRIED_POM_SCENE, Vector3(-3.85, PrologueController.slope_y(3.35) + 0.65, 3.35), 90.0, Vector3(0.95, 0.95, 0.95))
	ctrl._place_prop(DRIED_POM_SCENE, Vector3(4.35, PrologueController.slope_y(6.15) + 0.45, 6.15), -82.0, Vector3(0.95, 0.95, 0.95))
	var pom_courtyard: Node3D = ctrl._place_prop(POM_TREE_SCENE, Vector3(4.2, PrologueController.slope_y(8.0), 8.0), 32.0, Vector3(1.05, 1.05, 1.05))
	ctrl._sway_nodes.append(pom_courtyard)

	# 2. Hanging woven Kurdish kelîm rugs draped over village balconies & walls
	ctrl._place_prop(HANGING_KELIM_SCENE, Vector3(-4.52, PrologueController.slope_y(4.5) + 1.48, 3.65), 90.0, Vector3(1.0, 1.0, 1.0))
	ctrl._place_prop(HANGING_KELIM_SCENE, Vector3(5.35, PrologueController.slope_y(-2.8) + 1.48, -2.10), -86.0, Vector3(1.0, 1.0, 1.0))
	ctrl._place_prop(HANGING_KELIM_SCENE, Vector3(-5.55, PrologueController.slope_y(-12.5) + 1.50, -11.75), 86.0, Vector3(1.0, 1.0, 1.0))

	# 3. Arched carved limestone village spring (kanî) with copper jugs & spîndar poplars
	ctrl._place_prop(STONE_KANI_SCENE, Vector3(4.35, PrologueController.slope_y(0.25), 0.25), -84.0, Vector3(1.0, 1.0, 1.0), Vector3(1.4, 1.6, 1.8))
	ctrl._place_prop(KUZE_JUGS_SCENE, Vector3(3.65, PrologueController.slope_y(1.15), 1.15), 40.0, Vector3(0.95, 0.95, 0.95))
	ctrl._place_prop(CIRA_LAMP_SCENE, Vector3(3.95, PrologueController.slope_y(0.25) + 0.50, 0.25), -40.0, Vector3(1.05, 1.05, 1.05))
	var village_trees: Array[Dictionary] = [
		{"scene": POPLAR_SCENE, "pos": Vector3(6.4, PrologueController.slope_y(1.8), 1.8),     "rot": 15.0,  "sc": Vector3(0.95, 1.02, 0.95)},
		{"scene": POPLAR_SCENE, "pos": Vector3(7.2, PrologueController.slope_y(-1.2), -1.2),   "rot": -42.0, "sc": Vector3(0.88, 0.92, 0.88)},
		{"scene": POPLAR_SCENE, "pos": Vector3(-7.4, PrologueController.slope_y(6.2), 6.2),    "rot": 65.0,  "sc": Vector3(0.92, 0.96, 0.92)},
		{"scene": WALNUT_SCENE, "pos": Vector3(8.4, PrologueController.slope_y(6.5), 6.5),     "rot": -28.0, "sc": Vector3(0.92, 0.90, 0.92)},
		{"scene": WALNUT_SCENE, "pos": Vector3(-8.2, PrologueController.slope_y(-5.5), -5.5),  "rot": 48.0,  "sc": Vector3(0.88, 0.86, 0.88)},
	]
	for vt in village_trees:
		var vt_inst: Node3D = ctrl._place_prop(vt["scene"], vt["pos"], vt["rot"], vt["sc"])
		ctrl._sway_nodes.append(vt_inst)
	var kani_lt := OmniLight3D.new()
	kani_lt.light_color = Color("#FFAE48")
	kani_lt.light_energy = 1.65
	kani_lt.omni_range = 6.2
	kani_lt.position = Vector3(3.75, PrologueController.slope_y(0.25) + 0.95, 0.25)
	ctrl.env_root.add_child(kani_lt)

	# 4. Hand-hewn Hawraman wooden roof ladders
	ctrl._place_prop(WOODEN_LADDER_SCENE, Vector3(-4.65, PrologueController.slope_y(-3.2), -3.2), 92.0, Vector3(1.0, 1.05, 1.0))
	ctrl._place_prop(WOODEN_LADDER_SCENE, Vector3(4.55, PrologueController.slope_y(-10.4), -10.4), -92.0, Vector3(0.98, 1.0, 0.98))
	ctrl._place_prop(WOODEN_LADDER_SCENE, Vector3(-4.55, PrologueController.slope_y(-20.8), -20.8), 88.0, Vector3(1.02, 1.08, 1.02))

	# 5. Dropped suitcases & tied bohçe bundles along the alley
	ctrl._place_prop(FLEEING_BUNDLES_SCENE, Vector3(2.85, PrologueController.slope_y(-6.8), -6.8), -42.0, Vector3(1.05, 1.05, 1.05))
	ctrl._place_prop(FLEEING_BUNDLES_SCENE, Vector3(-2.95, PrologueController.slope_y(-17.8), -17.8), 55.0, Vector3(1.0, 1.0, 1.0))
	ctrl._place_prop(FLEEING_BUNDLES_SCENE, Vector3(2.75, PrologueController.slope_y(-30.5), -30.5), -110.0, Vector3(0.98, 0.98, 0.98))
	var pom_alley: Node3D = ctrl._place_prop(POM_TREE_SCENE, Vector3(-4.7, PrologueController.slope_y(-8.0), -8.0), -45.0, Vector3(0.95, 0.95, 0.95))
	ctrl._sway_nodes.append(pom_alley)

	# 6. Weathered shepherd stone ruins & windswept gnarled berû oaks on the pass
	ctrl._place_prop(STONE_RUIN_SCENE, Vector3(-4.8, PrologueController.slope_y(-37.5), -37.5), 18.0, Vector3(1.05, 1.05, 1.05))
	ctrl._place_prop(STONE_RUIN_SCENE, Vector3(5.0, PrologueController.slope_y(-47.5), -47.5), -158.0, Vector3(1.15, 1.1, 1.15))
	var pass_oak_l: Node3D = ctrl._place_prop(GNARLED_OAK_SCENE, Vector3(-5.8, PrologueController.slope_y(-43.5), -43.5), 24.0, Vector3(1.15, 1.15, 1.15))
	var pass_oak_r: Node3D = ctrl._place_prop(GNARLED_OAK_SCENE, Vector3(6.2, PrologueController.slope_y(-53.0), -53.0), -135.0, Vector3(1.25, 1.2, 1.25))
	ctrl._sway_nodes.append(pass_oak_l)
	ctrl._sway_nodes.append(pass_oak_r)
	var pass_scrub: Array[Dictionary] = [
		{"scene": PISTACHIO_SCENE, "pos": Vector3(5.6, PrologueController.slope_y(-38.2), -38.2),  "rot": 35.0,   "sc": Vector3(0.95, 0.95, 0.95)},
		{"scene": PISTACHIO_SCENE, "pos": Vector3(-6.4, PrologueController.slope_y(-49.8), -49.8), "rot": -75.0,  "sc": Vector3(1.05, 1.0, 1.05)},
		{"scene": JUNIPER_SCENE,   "pos": Vector3(-4.9, PrologueController.slope_y(-40.5), -40.5), "rot": 18.0,   "sc": Vector3(0.95, 0.95, 0.95)},
		{"scene": JUNIPER_SCENE,   "pos": Vector3(5.1, PrologueController.slope_y(-50.2), -50.2),  "rot": -120.0, "sc": Vector3(1.0, 1.0, 1.0)},
		{"scene": DEADWOOD_SCENE,  "pos": Vector3(-5.1, PrologueController.slope_y(-44.6), -44.6), "rot": 42.0,   "sc": Vector3(0.95, 0.95, 0.95)},
		{"scene": DEADWOOD_SCENE,  "pos": Vector3(5.3, PrologueController.slope_y(-54.2), -54.2),  "rot": -60.0,  "sc": Vector3(1.0, 1.0, 1.0)},
	]
	for ps in pass_scrub:
		var ps_inst: Node3D = ctrl._place_prop(ps["scene"], ps["pos"], ps["rot"], ps["sc"])
		if ps["scene"] != DEADWOOD_SCENE:
			ctrl._sway_nodes.append(ps_inst)

	# Traditional brass çira oil lamps on dry-stone walls & oak torch (meşale)
	var cira_wall_spots: Array[Dictionary] = [
		{"pos": Vector3(-4.15, PrologueController.slope_y(-8.5) + 0.72, -8.5),   "rot": 20.0,  "energy": 1.35},
		{"pos": Vector3(4.15, PrologueController.slope_y(-16.1) + 0.72, -16.1),  "rot": -35.0, "energy": 1.30},
	]
	for cs in cira_wall_spots:
		ctrl._place_prop(CIRA_LAMP_SCENE, cs["pos"], cs["rot"], Vector3(1.1, 1.1, 1.1))
		var lt := OmniLight3D.new()
		lt.light_color = Color("#FFA43E")
		lt.light_energy = cs["energy"]
		lt.omni_range = 5.4
		lt.position = cs["pos"] + Vector3(0.0, 0.48, 0.0)
		ctrl.env_root.add_child(lt)

	var torch_pos := Vector3(3.45, PrologueController.slope_y(-25.6), -25.6)
	ctrl._place_prop(TORCH_MESALE_SCENE, torch_pos, -18.0, Vector3(1.0, 1.0, 1.0))
	var torch_fire := PrologueController.FIRE_SCENE.instantiate() as FireEmitter
	torch_fire.position = torch_pos + Vector3(0.0, 1.48, 0.0)
	torch_fire.base_energy = 2.4
	torch_fire.light_range = 7.0
	torch_fire.fire_scale = 0.20
	torch_fire.cast_shadows = false
	ctrl.fires_root.add_child(torch_fire)

	var shrub_coords: Array[Vector2] = [
		Vector2(-3.6, 8.8), Vector2(3.8, 3.8), Vector2(-4.1, -1.8),
		Vector2(4.0, -14.5), Vector2(-4.2, -34.5), Vector2(4.3, -41.0),
		Vector2(-4.5, -49.0), Vector2(4.2, -52.5), Vector2(-3.8, -55.5),
	]
	for i in range(shrub_coords.size()):
		var c: Vector2 = shrub_coords[i]
		var sc: float = 0.85 + float(i % 3) * 0.22
		var sh_scene: PackedScene = SHRUB_THYME_SCENE if (i % 2 == 0) else TUFT_SCENE
		var t_inst: Node3D = ctrl._place_prop(sh_scene, Vector3(c.x, PrologueController.slope_y(c.y), c.y), float(i * 47), Vector3(sc, sc, sc))
		ctrl._sway_nodes.append(t_inst)

	var flower_coords: Array[Vector2] = [
		Vector2(-3.4, 7.6), Vector2(3.4, 4.6), Vector2(-3.9, -51.5), Vector2(3.8, -54.5),
	]
	for i in range(flower_coords.size()):
		var c: Vector2 = flower_coords[i]
		var f_inst: Node3D = ctrl._place_prop(FLOWER_SCENE, Vector3(c.x, PrologueController.slope_y(c.y), c.y), float(i * 63), Vector3(0.95, 0.95, 0.95))
		ctrl._sway_nodes.append(f_inst)


static func _build_cobblestone_path(ctrl: PrologueController) -> void:
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color("#9A9082")
	stone_mat.roughness = 0.96
	OrganicFX.apply_ground_detail(stone_mat, 0.06)
	stone_mat.vertex_color_use_as_albedo = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 1988
	var shape_rng := RandomNumberGenerator.new()
	shape_rng.seed = 19880
	var z: float = 9.2
	while z > -87.0:
		var count: int = 2 if z > -32.0 else 1
		var spread_x: float = 2.2 if z > -50.0 else 1.85
		for _k in range(count):
			var sx: float = rng.randf_range(-spread_x, spread_x)
			var sz: float = z + rng.randf_range(-0.55, 0.55)
			var slab := MeshInstance3D.new()
			var footprint := Vector2(rng.randf_range(0.65, 1.25), rng.randf_range(0.55, 1.05)) * shape_rng.randf_range(0.85, 1.15)
			slab.mesh = OrganicFX.flagstone_mesh(shape_rng, footprint, 0.08)
			slab.material_override = stone_mat
			slab.position = Vector3(sx, PrologueController.slope_y(sz) + 0.015, sz)
			var pitch: float = 0.0
			if sz < 2.0 and sz >= -54.0:
				pitch = -9.8
			elif sz < -54.0 and sz >= -88.0:
				pitch = -6.6
			slab.rotation_degrees = Vector3(rng.randf_range(-2.0, 2.0) + pitch, rng.randf_range(-22.0, 22.0), rng.randf_range(-2.0, 2.0))
			ctrl.env_root.add_child(slab)
		# Scattered limestone talus slabs hugging the rocky passage flanks so ground merges into rock walls
		if z < -48.0:
			for side in [-1.0, 1.0]:
				if rng.randf() < 0.72:
					var ex: float = side * rng.randf_range(2.85, 3.65)
					var ez: float = z + rng.randf_range(-0.8, 0.8)
					var scree := MeshInstance3D.new()
					var s_size := Vector2(rng.randf_range(0.45, 0.95), rng.randf_range(0.40, 0.80))
					scree.mesh = OrganicFX.flagstone_mesh(shape_rng, s_size, rng.randf_range(0.14, 0.28))
					scree.material_override = stone_mat
					scree.position = Vector3(ex, PrologueController.slope_y(ez) + 0.04, ez)
					scree.rotation_degrees = Vector3(rng.randf_range(-10.0, 10.0) - 6.6, rng.randf_range(0.0, 360.0), rng.randf_range(-12.0, 12.0))
					ctrl.env_root.add_child(scree)
		z -= rng.randf_range(1.65, 2.35) if z > -54.0 else rng.randf_range(2.0, 2.8)


static func _build_wall_rubble(ctrl: PrologueController) -> void:
	var fronts: Array[Vector2] = [
		Vector2(1.0, 6.4), Vector2(-1.0, -3.8), Vector2(1.0, -2.8), Vector2(-1.0, -12.5),
		Vector2(1.0, -11.0), Vector2(-1.0, -21.5), Vector2(1.0, -19.5), Vector2(-1.0, -29.5),
	]
	var tones: Array[Color] = [Color("#6B5546"), Color("#5A5652"), Color("#4A3B32"), Color("#7A6A5C")]
	var rubble_mat := StandardMaterial3D.new()
	rubble_mat.vertex_color_use_as_albedo = true
	rubble_mat.roughness = 0.95
	OrganicFX.apply_ground_detail(rubble_mat, 0.05)
	var rubble_mats: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 880316
	for front in fronts:
		var side: float = front.x
		for _cluster in range(rng.randi_range(2, 3)):
			var cz: float = front.y + rng.randf_range(-2.3, 2.3)
			var cx: float = side * rng.randf_range(4.35, 4.85)
			for _r in range(rng.randi_range(3, 6)):
				var rz: float = cz + rng.randf_range(-0.45, 0.45)
				var rx: float = cx + side * rng.randf_range(-0.15, 0.3)
				var chip := MeshInstance3D.new()
				var s: float = rng.randf_range(0.14, 0.38)
				chip.mesh = OrganicFX.flagstone_mesh(rng, Vector2(s, s * rng.randf_range(0.7, 1.1)), s * rng.randf_range(0.45, 0.8))
				var tone: Color = tones[rng.randi() % tones.size()]
				chip.material_override = tinted_rubble(rubble_mats, rubble_mat, tone)
				chip.position = Vector3(rx, PrologueController.slope_y(rz) + s * 0.18, rz)
				chip.rotation_degrees = Vector3(rng.randf_range(-24.0, 24.0), rng.randf_range(0.0, 360.0), rng.randf_range(-24.0, 24.0))
				ctrl.env_root.add_child(chip)
			if rng.randf() < 0.55:
				var tz: float = cz + rng.randf_range(-0.6, 0.6)
				var ts: float = rng.randf_range(0.5, 0.75)
				var tuft: Node3D = ctrl._place_prop(TUFT_SCENE, Vector3(side * rng.randf_range(4.3, 4.7), PrologueController.slope_y(tz), tz), rng.randf_range(0.0, 360.0), Vector3(ts, ts, ts))
				ctrl._sway_nodes.append(tuft)


static func tinted_rubble(cache: Dictionary, base: StandardMaterial3D, tone: Color) -> StandardMaterial3D:
	if not cache.has(tone):
		var m := base.duplicate() as StandardMaterial3D
		m.albedo_color = tone.lightened(0.35)
		cache[tone] = m
	return cache[tone]


static func _build_global_embers(ctrl: PrologueController) -> void:
	var embers := GPUParticles3D.new()
	embers.name = "GlobalVillageEmbers"
	embers.position = Vector3(0.0, 6.0, -18.0)
	embers.amount = 90
	embers.lifetime = 6.0
	embers.preprocess = 4.0
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(14.0, 5.0, 32.0)
	proc.direction = Vector3(0.45, 0.65, -0.35)
	proc.spread = 35.0
	proc.initial_velocity_min = 0.65
	proc.initial_velocity_max = 1.65
	proc.gravity = Vector3(0.25, 0.15, -0.15)
	proc.scale_min = 0.04
	proc.scale_max = 0.10
	proc.color = Color("#FFAE42")
	embers.process_material = proc
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.45, 0.45, 0.45)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#FFC15E")
	mat.emission_enabled = true
	mat.emission = Color("#E85D22")
	mat.emission_energy_multiplier = 2.4
	mesh.material = mat
	embers.draw_pass_1 = mesh
	ctrl.env_root.add_child(embers)


static func _build_zagros_backdrop_mountains(ctrl: PrologueController) -> void:
	# Multi-tiered limestone cliff walls bridging the rocky upper pass seamlessly into the high Zagros ridges
	var pass_mid_y: float = PrologueController.slope_y(-78.0)
	var pass_top_y: float = PrologueController.slope_y(-90.0)
	var peaks: Array[Dictionary] = [
		# Lower village hillside cliffs
		{"scene": CLIFF_WALL, "pos": Vector3(-42.0, 3.0, -34.0),               "rot": 78.0,  "sc": Vector3(1.9, 1.5, 1.5)},
		{"scene": CLIFF_WALL, "pos": Vector3(44.0, 2.0, -40.0),                "rot": -82.0, "sc": Vector3(2.0, 1.6, 1.5)},
		# Inner gorge-framing cliffs rising right behind Tier 2 of the rocky passage
		{"scene": CLIFF_WALL, "pos": Vector3(-28.0, pass_mid_y - 2.5, -78.0),  "rot": 78.0,  "sc": Vector3(1.85, 1.75, 1.45)},
		{"scene": CLIFF_WALL, "pos": Vector3(29.0, pass_mid_y - 2.5, -80.0),   "rot": -78.0, "sc": Vector3(1.90, 1.75, 1.45)},
		# Outer pass-mouth escarpments opening wide toward the distant mountain wall
		{"scene": CLIFF_WALL, "pos": Vector3(-38.0, pass_top_y - 2.0, -104.0), "rot": 60.0,  "sc": Vector3(2.1, 2.0, 1.6)},
		{"scene": CLIFF_WALL, "pos": Vector3(40.0, pass_top_y - 2.0, -106.0),  "rot": -62.0, "sc": Vector3(2.1, 2.0, 1.6)},
		# Towering folded Zagros anticlinal ridges across the alpine horizon
		{"scene": MTN_PEAK,   "pos": Vector3(-66.0, pass_top_y - 3.5, -126.0), "rot": 22.0,  "sc": Vector3(2.5, 2.3, 2.0)},
		{"scene": MTN_PEAK,   "pos": Vector3(6.0, pass_top_y - 2.0, -162.0),   "rot": -8.0,  "sc": Vector3(3.0, 2.7, 2.2)},
		{"scene": MTN_PEAK,   "pos": Vector3(78.0, pass_top_y - 4.0, -130.0),  "rot": -24.0, "sc": Vector3(2.6, 2.3, 2.0)},
		{"scene": MTN_PEAK,   "pos": Vector3(-84.0, pass_mid_y - 2.0, -76.0),  "rot": 52.0,  "sc": Vector3(2.1, 2.0, 1.8)},
		{"scene": MTN_PEAK,   "pos": Vector3(86.0, pass_mid_y - 2.5, -74.0),   "rot": -48.0, "sc": Vector3(2.2, 2.0, 1.8)},
	]
	for p in peaks:
		ctrl._place_prop(p["scene"], p["pos"], p["rot"], p["sc"])
