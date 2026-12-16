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
const SHELTER_SCENE: PackedScene = preload("res://assets/models/camp_tarp_shelter.glb")
const CAMPFIRE_SCENE: PackedScene = preload("res://assets/models/campfire_caydan.glb")
const RIVER_SHADER: Shader = preload("res://assets/shaders/alpine_river.gdshader")

## World offset of Chapter I's elevated ridge plateau perched higher up the mountainside
## beyond the Prologue stone pass (climbing up & slightly NW around the mountain spur so
## the burning village & valley road fall away below to the East / South-East).
const PLATEAU_X_OFFSET: float = -4.0
const PLATEAU_Z_OFFSET: float = -116.0
const PLATEAU_HEIGHT_ABOVE_PASS: float = 8.5


static func build(ctrl: PrologueController) -> void:
	for step in build_steps(ctrl):
		step.call()


static func build_steps(ctrl: PrologueController) -> Array[Callable]:
	return [
		func() -> void: _build_terrain(ctrl),
		func() -> void: _scatter_ground_life(ctrl),
		func() -> void:
			_build_corridor_boundaries(ctrl)
			_build_village_props(ctrl),
		func() -> void:
			ctrl._drifting_ash = OrganicFX.make_drifting_ash()
			ctrl._drifting_ash.position = Vector3(0.0, PrologueController.slope_y(0.0) + 3.6, 0.0)
			ctrl.env_root.add_child(ctrl._drifting_ash)
			_build_village_details(ctrl),
		func() -> void:
			_build_cobblestone_path(ctrl)
			_build_wall_rubble(ctrl)
			_build_global_embers(ctrl),
		func() -> void: _build_chapter1_plateau_preview(ctrl),
		func() -> void: _build_zagros_backdrop_mountains(ctrl),
	]


## Chapter I's exact ridge relief shifted into Prologue coordinates and perched higher
## on the mountain shoulder (+PLATEAU_HEIGHT_ABOVE_PASS above the pass mouth).
## Waterfall course (shared by the terrain carve and the water mesh).
const WF_Z_TOP: float = -132.0
const WF_Z_LIP: float = -102.5
const WF_Z_POOL: float = -94.5
## Plunge basin carved into the gorge's west flank below the lip, opening east toward the pass
## so the waterfall can be seen from the pass mouth (before, the flank buried the whole drop).
const WF_BASIN_CENTER := Vector2(-11.8, -93.0)
const WF_BASIN_RADII := Vector2(7.9, 6.6)
## Where the moon glints on the pool (world XZ): near the cascade's foot, the stretch of water
## the ending camera sees past the basin's eastern rim.
const GLINT_POS := Vector2(-12.4, -93.6)
const MOON_GLINT_SHADER: Shader = preload("res://assets/shaders/moon_glint.gdshader")


static func waterfall_x(z: float) -> float:
	return -12.6 + PLATEAU_X_OFFSET + sin(z * 0.14) * 0.65


## Water surface along the cascade, from the lip (u = 0) down to the plunge pool (u = 1).
static func waterfall_water_y(u_fall: float) -> float:
	var lip_y: float = plateau_y(-12.6 + PLATEAU_X_OFFSET, WF_Z_LIP) + 0.55
	var pool_y: float = PrologueController.slope_y(-84.0) + 1.25
	var drop_curve: float = pow(u_fall, 1.35) + sin(u_fall * PI * 2.0) * 0.045
	return lerpf(lip_y, pool_y, clampf(drop_curve, 0.0, 1.0))


## Lowers the terrain under the waterfall chute and around the plunge pool (never raises it).
static func carve_waterfall_basin(x: float, z: float, y: float) -> float:
	var pool_y: float = PrologueController.slope_y(-84.0) + 1.25
	var out_y: float = y
	# 1. Plunge basin: bowl floor just under the pool, rising steeply to the rim.
	var d: float = Vector2((x - WF_BASIN_CENTER.x) / WF_BASIN_RADII.x, (z - WF_BASIN_CENTER.y) / WF_BASIN_RADII.y).length()
	if d < 1.0:
		var w: float = smoothstep(1.0, 0.5, d)
		var floor_y: float = pool_y - 0.7 + d * d * 1.6
		out_y = minf(out_y, lerpf(y, floor_y, w))
	# 2. Chute: a channel cut down the face below the lip, just under the falling water.
	if z > WF_Z_LIP - 1.5 and z < WF_Z_POOL + 2.0:
		var u: float = clampf((z - WF_Z_LIP) / (WF_Z_POOL - WF_Z_LIP), 0.0, 1.0)
		var half_w: float = lerpf(2.1, 2.9, u) + 1.4
		var dx: float = absf(x - waterfall_x(z))
		if dx < half_w + 2.2:
			var wx: float = smoothstep(half_w + 2.2, half_w, dx)
			var wz: float = smoothstep(WF_Z_LIP - 1.5, WF_Z_LIP, z)
			var bed_y: float = waterfall_water_y(u) - 0.45
			out_y = minf(out_y, lerpf(y, bed_y, wx * wz))
	return out_y


static func plateau_y(x: float, z: float) -> float:
	var rx: float = x - PLATEAU_X_OFFSET
	var rz: float = z - PLATEAU_Z_OFFSET
	var base: float = PrologueController.slope_y(-84.0) + PLATEAU_HEIGHT_ABOVE_PASS
	var north_rise: float = clampf((-rz - 5.0) / 10.5, 0.0, 1.0) * 1.55
	var dx_river: float = absf(rx - (-12.6))
	var river_cut: float = 0.0
	if dx_river < 4.4:
		var rt: float = 1.0 - (dx_river / 4.4)
		river_cut = -1.25 * (rt * rt * (3.0 - 2.0 * rt))
	var west_terrace: float = 0.0
	if rx < -16.4:
		west_terrace = clampf((-16.4 - rx) / 6.8, 0.0, 1.0) * 0.65
	return base + north_rise * (0.45 if rx < -15.5 else 1.0) + river_cut + west_terrace


static func _build_terrain(ctrl: PrologueController) -> void:
	var x_min: float = -44.0
	var x_max: float = 42.0
	var z_min: float = -146.0
	var z_max: float = 20.0
	var cols: int = 86
	var rows: int = 160

	var verts: Array[Vector3] = []
	var colors: Array[Color] = []

	for r in range(rows + 1):
		var vz: float = lerpf(z_max, z_min, float(r) / float(rows))
		var base_y: float = PrologueController.slope_y(vz)
		# Steep rocky spur climbs from the pass mouth (z = -82) up +8.5 m onto Chapter I's elevated plateau (z = -104)
		var pt_raw: float = clampf((-vz - 82.0) / 22.0, 0.0, 1.0)
		var plateau_t: float = pt_raw * pt_raw * (3.0 - 2.0 * pt_raw)
		var rz: float = vz - PLATEAU_Z_OFFSET
		for c in range(cols + 1):
			var vx: float = lerpf(x_min, x_max, float(c) / float(cols))
			var rx: float = vx - PLATEAU_X_OFFSET
			var dist_from_road: float = absf(vx)
			# Steeper amphitheater Zagros hillside rising on both flanks; deepens through the upper stone pass
			var gorge_t: float = clampf((-vz - 42.0) / 36.0, 0.0, 1.0)
			var corridor_half: float = lerpf(4.8, 3.8, gorge_t)
			var flank_slope: float = lerpf(0.34, 0.62, gorge_t)
			var edge_rise: float = maxf(0.0, dist_from_road - corridor_half) * flank_slope
			var rocky_noise: float = sin(vx * 0.55 + vz * 0.4) * 0.14 * clampf((dist_from_road - 3.5) / 6.0, 0.0, 1.0)
			var vy_gorge: float = base_y + edge_rise + rocky_noise

			# Chapter I elevated plateau relief: flat high limestone bench (+8.5 m above the pass),
			# steep eastern valley drop-off (rx > 14), western stream gully (rx = -12.6), western cliff, northern ridge.
			var vy_plat: float = plateau_y(vx, vz)
			if rx > 14.0:
				vy_plat -= (rx - 14.0) * 1.55
			if rx < -24.2:
				vy_plat += (-24.2 - rx) * 1.05
			if rz < -17.5:
				vy_plat += (-17.5 - rz) * 0.72
			var vy: float = lerpf(vy_gorge, vy_plat, plateau_t)
			# On the East/South-East past the pass mouth, open the slope smoothly down toward the valley floor
			if vz < -74.0 and vx > 8.5:
				var east_open: float = clampf((-vz - 74.0) / 14.0, 0.0, 1.0) * (1.0 - plateau_t)
				vy -= (vx - 8.5) * 0.95 * east_open
			vy = carve_waterfall_basin(vx, vz, vy)
			verts.append(Vector3(vx, vy, vz))

			var pass_t: float = clampf((-vz - 36.0) / 28.0, 0.0, 1.0)
			# Sun-baked dry limestone & dusty earth: retains chalky-warm undertone even at night.
			var road_col: Color = Color("#5A4F44").lerp(Color("#8E8375"), pass_t)
			var verge_col: Color = Color("#4B443C").lerp(Color("#7A7063"), pass_t)
			var col_mix: float = clampf((dist_from_road - 2.6) / 4.0, 0.0, 1.0)
			var col: Color = road_col.lerp(verge_col, col_mix)
			var wild: float = col_mix
			if plateau_t > 0.01:
				var camp_dist: float = Vector2(rx - 0.5, rz - 2.0).length()
				var camp_t: float = clampf(1.0 - camp_dist / 10.5, 0.0, 1.0)
				var plat_col: Color = Color("#A89F90").lerp(Color("#978772"), camp_t * 0.65)
				if rx > 14.0:
					plat_col = plat_col.darkened(0.24)
				col = col.lerp(plat_col, plateau_t)
				var plat_wild: float = clampf(1.0 - camp_t * 1.35, 0.0, 1.0)
				wild = lerpf(wild, plat_wild, plateau_t)
			col.a = wild # wildness for GroundKit: trodden alley/camp 0, open verges/plateau 1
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


## Dry grass and thorn cushions on the verges, pebbles and fallen wall stones
## everywhere along the alley.
static func _scatter_ground_life(ctrl: PrologueController) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1988
	var near_alley := func(x: float, z: float) -> float:
		var half: float = 18.0 if z < -85.0 else 9.0
		return clampf(1.0 - (absf(x) - half) / 8.0, 0.0, 1.0)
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
		{"pos": Vector3(8.0,  PrologueController.slope_y(-79.5), -79.5), "rot": -30.0, "sc": Vector3(2.6, 3.2, 2.4)},
		# Pass mouth opens asymmetrically: west wall curves out toward the plateau cliff while the east opens to the valley
		{"pos": Vector3(-10.4, PrologueController.slope_y(-85.5), -85.5), "rot": 18.0,  "sc": Vector3(2.6, 3.1, 2.4)},
		{"pos": Vector3(10.6,  PrologueController.slope_y(-85.0) - 0.5, -85.0), "rot": -36.0, "sc": Vector3(2.1, 2.0, 2.0)},
		# Tier 2: upper stepped limestone benches rising along both gorge flanks into the cliff walls
		{"pos": Vector3(-12.2, PrologueController.slope_y(-54.0) + 3.4, -54.0), "rot": 70.0,  "sc": Vector3(2.6, 2.9, 2.3)},
		{"pos": Vector3(12.5,  PrologueController.slope_y(-56.0) + 3.6, -56.0), "rot": -65.0, "sc": Vector3(2.6, 3.0, 2.3)},
		{"pos": Vector3(-12.8, PrologueController.slope_y(-64.0) + 4.3, -64.0), "rot": 35.0,  "sc": Vector3(2.9, 3.4, 2.6)},
		{"pos": Vector3(13.2,  PrologueController.slope_y(-66.0) + 4.5, -66.0), "rot": -42.0, "sc": Vector3(3.0, 3.5, 2.6)},
		{"pos": Vector3(-13.6, PrologueController.slope_y(-74.0) + 5.0, -74.0), "rot": 52.0,  "sc": Vector3(3.2, 3.8, 2.8)},
		{"pos": Vector3(14.0,  PrologueController.slope_y(-75.5) + 4.4, -75.5), "rot": -55.0, "sc": Vector3(3.0, 3.3, 2.6)},
		{"pos": Vector3(-16.5, PrologueController.slope_y(-84.5) + 4.8, -84.5), "rot": 24.0,  "sc": Vector3(3.2, 3.6, 2.8)},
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


## Builds a faithful nocturnal vista of Chapter I's elevated limestone plateau ("The Ridge")
## perched +8.5 m higher up the mountainside beyond the pass mouth, reached by a climbing
## rocky switchback trail up the limestone spur: tarp shelter, warm refuge campfire,
## northern berû oak grove, weathered stone ruin, and early-arriving villagers.
static func _build_chapter1_plateau_preview(ctrl: PrologueController) -> void:
	# 0. Stepped limestone flagstones climbing the spur from the pass mouth (z = -84) up onto the high plateau (z = -104)
	var step_mat := StandardMaterial3D.new()
	step_mat.albedo_color = Color("#A89E8E")
	step_mat.roughness = 0.96
	OrganicFX.apply_ground_detail(step_mat, 0.06)
	step_mat.vertex_color_use_as_albedo = true
	var step_rng := RandomNumberGenerator.new()
	step_rng.seed = 198842
	for s_idx in range(11):
		var u: float = float(s_idx) / 10.0
		var sz: float = lerpf(-84.5, -104.5, u)
		var sx: float = lerpf(0.0, PLATEAU_X_OFFSET - 0.4, u) + sin(u * PI) * 1.4
		var sy: float = ctrl._ground.height(sx, sz) if ctrl._ground != null else lerpf(PrologueController.slope_y(-84.0), plateau_y(sx, sz), u)
		var slab := MeshInstance3D.new()
		slab.mesh = OrganicFX.flagstone_mesh(step_rng, Vector2(1.25, 0.85), 0.14)
		slab.material_override = step_mat
		slab.position = Vector3(sx, sy + 0.03, sz)
		slab.rotation_degrees = Vector3(-21.0, step_rng.randf_range(-18.0, 18.0), 0.0)
		ctrl.env_root.add_child(slab)
	# Flanking limestone escarpment blocks bracing the high plateau's southern cliff face
	var spur_rocks: Array[Dictionary] = [
		# (kept east of the waterfall chute so it doesn't hide the fall from the pass)
		{"pos": Vector3(PLATEAU_X_OFFSET - 4.2, plateau_y(PLATEAU_X_OFFSET - 4.2, -104.0) - 3.2, -103.5), "rot": 22.0,  "sc": Vector3(3.0, 3.6, 2.5)},
		{"pos": Vector3(PLATEAU_X_OFFSET + 9.2, plateau_y(PLATEAU_X_OFFSET + 9.2, -103.0) - 3.6, -100.5), "rot": -42.0, "sc": Vector3(2.8, 3.2, 2.4)},
		{"pos": Vector3(PLATEAU_X_OFFSET + 14.2, plateau_y(PLATEAU_X_OFFSET + 14.2, -106.0) - 4.4, -106.0), "rot": -68.0, "sc": Vector3(2.9, 3.4, 2.4)},
	]
	for sr in spur_rocks:
		ctrl._place_prop(ROCK_SCENE, sr["pos"], float(sr["rot"]), sr["sc"])

	# 1. Makeshift tarp shelter & dry-stone windbreak wall (exact Chapter I coordinates + plateau offset)
	var sh_x: float = -5.6 + PLATEAU_X_OFFSET
	var sh_z: float = 3.8 + PLATEAU_Z_OFFSET
	ctrl._place_prop(SHELTER_SCENE, Vector3(sh_x, plateau_y(sh_x, sh_z), sh_z), -135.0, Vector3(1.05, 1.05, 1.05))
	var wl_x: float = -7.7 + PLATEAU_X_OFFSET
	var wl_z: float = 7.4 + PLATEAU_Z_OFFSET
	ctrl._place_prop(WALL_SCENE, Vector3(wl_x, plateau_y(wl_x, wl_z), wl_z), 82.0)

	# 2. Central stone campfire ring with a modest warm refuge fire kindled by early survivors
	var fp_x: float = 1.8 + PLATEAU_X_OFFSET
	var fp_z: float = 2.2 + PLATEAU_Z_OFFSET
	var fire_pos := Vector3(fp_x, plateau_y(fp_x, fp_z), fp_z)
	ctrl._place_prop(CAMPFIRE_SCENE, fire_pos, -25.0)
	var camp_fire := PrologueController.FIRE_SCENE.instantiate() as FireEmitter
	camp_fire.name = "PlateauRefugeFire"
	camp_fire.position = fire_pos + Vector3(0.0, 0.08, 0.0)
	camp_fire.base_energy = 5.0
	camp_fire.light_range = 18.0
	camp_fire.fire_scale = 0.46
	camp_fire.cast_shadows = false
	ctrl.fires_root.add_child(camp_fire)

	# 3. Southern stone ruin & framing plateau rim boulders (matching Chapter I)
	var ruin_x: float = 7.4 + PLATEAU_X_OFFSET
	var ruin_z: float = 8.4 + PLATEAU_Z_OFFSET
	ctrl._place_prop(STONE_RUIN_SCENE, Vector3(ruin_x, plateau_y(ruin_x, ruin_z), ruin_z), -145.0, Vector3(1.05, 1.05, 1.05))
	var rim_rocks: Array[Dictionary] = [
		{"x": -6.8, "rz": -15.8, "rot": 12.0,  "sc": Vector3(2.4, 2.3, 1.8)},
		{"x":  3.6, "rz": -15.5, "rot": -48.0, "sc": Vector3(2.2, 2.5, 1.9)},
		{"x": 10.8, "rz": -12.0, "rot": 60.0,  "sc": Vector3(1.7, 1.6, 1.5)},
		{"x":  9.5, "rz":   8.8, "rot": -15.0, "sc": Vector3(1.5, 1.4, 1.4)},
		{"x": -5.8, "rz":  10.5, "rot": 40.0,  "sc": Vector3(1.4, 1.2, 1.3)},
	]
	for rr in rim_rocks:
		var rx: float = float(rr["x"]) + PLATEAU_X_OFFSET
		var rz: float = float(rr["rz"]) + PLATEAU_Z_OFFSET
		ctrl._place_prop(ROCK_SCENE, Vector3(rx, plateau_y(rx, rz), rz), float(rr["rot"]), rr["sc"])

	# 4. Northern berû dwarf-oak grove stepping up the ridge behind the plateau
	var plat_oaks: Array[Dictionary] = [
		{"scene": GNARLED_OAK_SCENE, "x":  -3.8, "rz": -12.8, "rot":  15.0, "sc": Vector3(1.12, 1.12, 1.12)},
		{"scene": OAK_SCENE,         "x":   1.8, "rz": -13.6, "rot": -42.0, "sc": Vector3(1.25, 1.20, 1.25)},
		{"scene": GNARLED_OAK_SCENE, "x":   6.2, "rz": -11.4, "rot":  70.0, "sc": Vector3(1.05, 1.08, 1.05)},
		{"scene": OAK_SCENE,         "x": -23.2, "rz":  -7.8, "rot": -25.0, "sc": Vector3(1.25, 1.20, 1.25)},
		{"scene": GNARLED_OAK_SCENE, "x": -22.8, "rz":   6.2, "rot":  48.0, "sc": Vector3(1.18, 1.18, 1.18)},
	]
	for po in plat_oaks:
		var ox: float = float(po["x"]) + PLATEAU_X_OFFSET
		var oz: float = float(po["rz"]) + PLATEAU_Z_OFFSET
		var oi: Node3D = ctrl._place_prop(po["scene"], Vector3(ox, plateau_y(ox, oz), oz), float(po["rot"]), po["sc"])
		ctrl._sway_nodes.append(oi)

	# 5. Subtle cool moonlight wash over the elevated plateau so its pale limestone lip reads clearly above the pass
	var plat_light := OmniLight3D.new()
	plat_light.name = "PlateauMoonWash"
	plat_light.light_color = Color("#98ABC0")
	plat_light.light_energy = 3.0
	plat_light.omni_range = 34.0
	plat_light.position = Vector3(PLATEAU_X_OFFSET + 1.0, plateau_y(PLATEAU_X_OFFSET + 1.0, PLATEAU_Z_OFFSET) + 8.0, PLATEAU_Z_OFFSET + 2.0)
	ctrl.env_root.add_child(plat_light)

	# 6. Mountain river across the western plateau edge cascading down in a small visible waterfall
	_build_plateau_river_and_waterfall(ctrl)

	# 7. Early-arriving villagers already sheltering around the refuge fire & tarp on the high plateau
	var plat_refugees: Array[Dictionary] = [
		{"kind": VillagerLook.Kind.WOMAN,     "pose": StrandedVillager.Pose.KNEEL_TEND, "x":  2.95, "rz": 2.35, "face":  85.0, "seed": 7101},
		{"kind": VillagerLook.Kind.OLD_WOMAN, "pose": StrandedVillager.Pose.SIT_WALL,   "x": -5.15, "rz": 4.25, "face": -42.0, "seed": 7102},
		{"kind": VillagerLook.Kind.OLD_MAN,   "pose": StrandedVillager.Pose.SIT_HEELS,  "x":  0.55, "rz": 3.05, "face": -55.0, "seed": 7103},
	]
	for i in range(plat_refugees.size()):
		var spec: Dictionary = plat_refugees[i]
		var vx: float = float(spec["x"]) + PLATEAU_X_OFFSET
		var vz: float = float(spec["rz"]) + PLATEAU_Z_OFFSET
		var sv := StrandedVillager.new()
		sv.name = "PlateauSurvivor%d" % i
		sv.kind = spec["kind"]
		sv.pose = spec["pose"]
		sv.facing_deg = float(spec["face"])
		sv.look_seed = int(spec["seed"])
		sv.position = Vector3(vx, plateau_y(vx, vz), vz)
		ctrl.villagers_root.add_child(sv)


## Builds Chapter I's snowmelt mountain river along the western edge of the elevated plateau
## (rx = -12.6 -> world x = -16.6) spilling over the southern limestone rim in a small,
## moonlight-catching white-foaming waterfall & rising mist clearly visible from the pass.
static func _build_plateau_river_and_waterfall(ctrl: PrologueController) -> void:
	var river_x: float = -12.6 + PLATEAU_X_OFFSET
	var pass_y: float = PrologueController.slope_y(-84.0)

	# 1. River & stepped waterfall cascade mesh (alpine_river.gdshader automatically turns the
	#    sloped cascade face into animated foaming white water via its slope-based rapids term).
	var wf_mat := ShaderMaterial.new()
	wf_mat.shader = RIVER_SHADER
	wf_mat.set_shader_parameter("flow_speed", 1.15)
	wf_mat.set_shader_parameter("foam_amount", 0.78)
	wf_mat.set_shader_parameter("deep_color", Color(0.18, 0.27, 0.35))
	wf_mat.set_shader_parameter("mid_color", Color(0.28, 0.39, 0.48))
	wf_mat.set_shader_parameter("shallow_color", Color(0.44, 0.56, 0.64))
	wf_mat.set_shader_parameter("streak_color", Color(0.68, 0.78, 0.84))
	wf_mat.set_shader_parameter("foam_color", Color(0.86, 0.92, 0.95))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_cols: int = 10
	var r_rows: int = 34
	var z_top: float = WF_Z_TOP
	var z_lip: float = WF_Z_LIP
	var z_pool: float = WF_Z_POOL
	var lip_y: float = plateau_y(river_x, z_lip) + 0.55
	var pool_y: float = pass_y + 1.25

	var rverts: Array[Vector3] = []
	var ruvs: Array[Vector2] = []
	for rr in range(r_rows + 1):
		var v: float = float(rr) / float(r_rows)
		var vz: float
		var water_y: float
		var half_w: float
		if v <= 0.55:
			# Upper plateau river flowing south toward the southern rock lip
			var u_top: float = v / 0.55
			vz = lerpf(z_top, z_lip, u_top)
			water_y = plateau_y(river_x, vz) + 0.55
			half_w = lerpf(2.8, 2.1, u_top)
		else:
			# Stepped limestone waterfall cascade spilling down into the plunge pool
			var u_fall: float = (v - 0.55) / 0.45
			vz = lerpf(z_lip, z_pool, u_fall)
			# Natural two-step limestone chute drop with gentle convex crest
			water_y = waterfall_water_y(u_fall)
			half_w = lerpf(2.1, 2.9, u_fall)
		var bend_x: float = sin(vz * 0.14) * 0.65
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
			st.set_uv(ruvs[i1]); st.add_vertex(rverts[i1])
			st.set_uv(ruvs[i2]); st.add_vertex(rverts[i2])
			st.set_uv(ruvs[i1]); st.add_vertex(rverts[i1])
			st.set_uv(ruvs[i3]); st.add_vertex(rverts[i3])
			st.set_uv(ruvs[i2]); st.add_vertex(rverts[i2])

	st.generate_normals()
	var wf_inst := MeshInstance3D.new()
	wf_inst.name = "PlateauRiverWaterfall"
	wf_inst.mesh = st.commit()
	wf_inst.material_override = wf_mat
	ctrl.env_root.add_child(wf_inst)

	# 1b. Plunge pool filling the carved basin almost to the brim: a flat oval of the same
	#     water above the cascade's foot, so the fall pours into it. Its edge sinks into the
	#     steep basin walls.
	var pool_st := SurfaceTool.new()
	pool_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pool_level: float = pool_y + 0.9
	var pool_extent: float = 0.96
	var seg_count: int = 40
	var centre := Vector3(WF_BASIN_CENTER.x, pool_level, WF_BASIN_CENTER.y)
	for i in range(seg_count):
		var a0: float = TAU * float(i) / float(seg_count)
		var a1: float = TAU * float(i + 1) / float(seg_count)
		var p0 := Vector3(WF_BASIN_CENTER.x + cos(a0) * WF_BASIN_RADII.x * pool_extent, pool_level, WF_BASIN_CENTER.y + sin(a0) * WF_BASIN_RADII.y * pool_extent)
		var p1 := Vector3(WF_BASIN_CENTER.x + cos(a1) * WF_BASIN_RADII.x * pool_extent, pool_level, WF_BASIN_CENTER.y + sin(a1) * WF_BASIN_RADII.y * pool_extent)
		for v in [centre, p1, p0]:
			pool_st.set_normal(Vector3.UP)
			# Slow drift: UVs scaled down so the flow streaks barely move on the calm pool.
			pool_st.set_uv(Vector2((v.x - WF_BASIN_CENTER.x) * 0.05 + 0.5, (v.z - WF_BASIN_CENTER.y) * 0.05 + 0.5))
			pool_st.add_vertex(v)
	var pool_inst := MeshInstance3D.new()
	pool_inst.name = "WaterfallPlungePool"
	pool_inst.mesh = pool_st.commit()
	pool_inst.material_override = wf_mat
	pool_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ctrl.env_root.add_child(pool_inst)

	# 1c. Moon glint on the pool's front, the part visible from the pass: a shimmering streak
	#     stretched towards the pass mouth, the way a reflection runs towards whoever watches.
	var glint := MeshInstance3D.new()
	glint.name = "PoolMoonGlint"
	var glint_quad := QuadMesh.new()
	glint_quad.size = Vector2(3.4, 5.6)
	glint.mesh = glint_quad
	var glint_mat := ShaderMaterial.new()
	glint_mat.shader = MOON_GLINT_SHADER
	# Both are transparent: draw the glint after the pool water, never under it.
	glint_mat.render_priority = 2
	glint.material_override = glint_mat
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var to_pass := Vector2(10.5 - WF_BASIN_CENTER.x, -68.5 - WF_BASIN_CENTER.y).normalized()
	var glint_yaw: float = atan2(to_pass.x, to_pass.y)
	glint.transform = Transform3D(
		Basis(Vector3.UP, glint_yaw) * Basis(Vector3.RIGHT, -PI * 0.5),
		Vector3(GLINT_POS.x, pool_level + 0.03, GLINT_POS.y)
	)
	ctrl.env_root.add_child(glint)

	# 2. Limestone cliff shoulders framing both sides of the waterfall notch & rocky plunge pool
	var wf_rocks: Array[Dictionary] = [
		{"pos": Vector3(river_x - 3.6, lip_y - 3.4, z_lip + 0.8),  "rot":  28.0, "sc": Vector3(2.5, 3.2, 2.2)},
		{"pos": Vector3(river_x + 3.4, lip_y - 3.6, z_lip + 1.0),  "rot": -34.0, "sc": Vector3(2.3, 3.0, 2.1)},
		{"pos": Vector3(river_x - 3.0, pool_y - 0.6, z_pool + 0.4),"rot":  62.0, "sc": Vector3(1.6, 1.3, 1.5)},
		{"pos": Vector3(river_x + 3.1, pool_y - 0.6, z_pool + 0.6),"rot": -50.0, "sc": Vector3(1.5, 1.2, 1.4)},
	]
	for wr in wf_rocks:
		ctrl._place_prop(ROCK_SCENE, wr["pos"], float(wr["rot"]), wr["sc"])

	# 3. Foaming waterfall spray & moonlight shimmer rising from the plunge pool
	var spray := GPUParticles3D.new()
	spray.name = "WaterfallMistSpray"
	spray.position = Vector3(river_x, pool_y + 0.9, z_pool - 0.6)
	spray.amount = 22
	spray.lifetime = 3.6
	spray.preprocess = 2.0
	var sproc := ParticleProcessMaterial.new()
	sproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sproc.emission_box_extents = Vector3(2.4, 0.8, 1.6)
	sproc.direction = Vector3(0.15, 1.0, 0.35)
	sproc.spread = 32.0
	sproc.initial_velocity_min = 0.7
	sproc.initial_velocity_max = 1.6
	sproc.gravity = Vector3(0.12, 0.08, 0.15)
	sproc.scale_min = 1.1
	sproc.scale_max = 2.8
	var sgrad := Gradient.new()
	sgrad.offsets = PackedFloat32Array([0.0, 0.30, 1.0])
	sgrad.colors = PackedColorArray([Color("#DCEBF4", 0.0), Color("#D2E6F2", 0.24), Color("#9EB4C8", 0.0)])
	var stex := GradientTexture1D.new()
	stex.gradient = sgrad
	sproc.color_ramp = stex
	OrganicFX.randomize_puff_rotation(sproc)
	spray.process_material = sproc
	spray.draw_pass_1 = OrganicFX.soft_puff_mesh(1.5)
	ctrl.env_root.add_child(spray)

	# Cool subtle moonlit catchlight on the cascade so the white water reads clearly from the pass.
	# Hung high out in front of the pool (towards the pass): close to the rock face it painted a
	# bright round hotspot on the stone instead of lighting the water.
	var wf_light := OmniLight3D.new()
	wf_light.name = "WaterfallMoonGlint"
	wf_light.light_color = Color("#A8C4DC")
	wf_light.light_energy = 1.1
	wf_light.omni_range = 16.0
	wf_light.omni_attenuation = 0.6
	wf_light.light_specular = 0.25
	wf_light.position = Vector3(river_x + 5.5, lip_y + 3.5, z_pool + 4.0)
	ctrl.env_root.add_child(wf_light)

	# Soft distant mountain-water rush audible as Avîn steps out of the limestone pass
	var water_sfx := AudioManager.make_spatial_loop("river", -4.5, 48.0)
	water_sfx.position = Vector3(river_x, lerpf(lip_y, pool_y, 0.5), lerpf(z_lip, z_pool, 0.5))
	ctrl.env_root.add_child(water_sfx)


static func _build_zagros_backdrop_mountains(ctrl: PrologueController) -> void:
	# Multi-tiered limestone cliff walls bridging the rocky passage into Chapter I's exact Zagros horizon:
	# western escarpments framing the stream cliff, open eastern valley drop-off, and towering northern ridges.
	var pass_mid_y: float = PrologueController.slope_y(-74.0)
	var plat_y: float = PrologueController.slope_y(-84.0) + PLATEAU_HEIGHT_ABOVE_PASS
	var px: float = PLATEAU_X_OFFSET
	var pz: float = PLATEAU_Z_OFFSET
	var peaks: Array[Dictionary] = [
		# Lower village hillside cliffs
		{"scene": CLIFF_WALL, "pos": Vector3(-42.0, 3.0, -34.0),               "rot": 78.0,  "sc": Vector3(1.9, 1.5, 1.5)},
		{"scene": CLIFF_WALL, "pos": Vector3(44.0, 2.0, -40.0),                "rot": -82.0, "sc": Vector3(2.0, 1.6, 1.5)},
		# Inner gorge-framing cliffs rising behind Tier 2 of the rocky passage
		{"scene": CLIFF_WALL, "pos": Vector3(-28.0, pass_mid_y - 2.5, -76.0),  "rot": 78.0,  "sc": Vector3(1.85, 1.75, 1.45)},
		{"scene": CLIFF_WALL, "pos": Vector3(31.0, pass_mid_y - 4.0, -70.0),   "rot": -78.0, "sc": Vector3(1.65, 1.45, 1.35)},
		# Chapter I's exact western & far-eastern valley cliffs (translated to the elevated plateau)
		{"scene": CLIFF_WALL, "pos": Vector3(px - 36.0, plat_y + 1.5,  pz - 14.0), "rot": 84.0,  "sc": Vector3(1.9, 1.7, 1.5)},
		{"scene": CLIFF_WALL, "pos": Vector3(px + 64.0, plat_y - 16.0, pz - 24.0), "rot": -88.0, "sc": Vector3(2.3, 1.9, 1.7)},
		{"scene": CLIFF_WALL, "pos": Vector3(px + 68.0, plat_y - 18.0, pz + 12.0), "rot": -94.0, "sc": Vector3(2.2, 1.8, 1.6)},
		# Chapter I's exact towering folded Zagros ridges rising directly behind the elevated plateau
		{"scene": MTN_PEAK,   "pos": Vector3(px - 22.0, plat_y + 1.5,  pz - 72.0), "rot": 12.0,  "sc": Vector3(2.2, 2.0, 1.8)},
		{"scene": MTN_PEAK,   "pos": Vector3(px + 26.0, plat_y - 1.0,  pz - 82.0), "rot": -14.0, "sc": Vector3(2.4, 2.1, 1.9)},
		{"scene": MTN_PEAK,   "pos": Vector3(px - 64.0, plat_y + 3.0,  pz - 56.0), "rot": 38.0,  "sc": Vector3(2.1, 1.9, 1.8)},
		{"scene": MTN_PEAK,   "pos": Vector3(px - 4.0,  plat_y + 3.0,  pz - 144.0),"rot": -6.0,  "sc": Vector3(3.2, 2.6, 2.4)},
		{"scene": MTN_PEAK,   "pos": Vector3(px + 78.0, plat_y - 6.0,  pz - 124.0),"rot": -24.0, "sc": Vector3(2.9, 2.4, 2.2)},
		{"scene": MTN_PEAK,   "pos": Vector3(-84.0, pass_mid_y - 2.0, -76.0),      "rot": 52.0,  "sc": Vector3(2.1, 2.0, 1.8)},
		{"scene": MTN_PEAK,   "pos": Vector3(86.0,  pass_mid_y - 4.0, -74.0),      "rot": -48.0, "sc": Vector3(2.2, 2.0, 1.8)},
	]
	for p in peaks:
		ctrl._place_prop(p["scene"], p["pos"], p["rot"], p["sc"])
