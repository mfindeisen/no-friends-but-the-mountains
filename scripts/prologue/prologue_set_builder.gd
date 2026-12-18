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
const MIZGEFT_SCENE: PackedScene = preload("res://scenes/prologue/Mizgeft.tscn")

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
			_build_global_embers(ctrl)
			_build_1988_details(ctrl)
			_build_slope_oaks(ctrl),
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


## The trodden path from the top of the goristan's steps up between the graves to the
## fresh one (dx off the route, z).
const GORISTAN_PATH: Array[Vector2] = [
	Vector2(-6.0, -38.1), Vector2(-6.9, -38.3), Vector2(-7.8, -38.15), Vector2(-8.1, -37.7),
	Vector2(-8.2, -37.1),
]


## Levelled ground (dx off the route, z, radius across, radius along, height above the
## lane there, optional rectangular instead of round, optional edge: the width of the
## blend out to the surrounding ground in metres instead of 0.6 radii): the mizgeft's terrace, and the
## goristan's four flat terraces across the lane, stepping up the hillside so its graves
## lie level (_build_goristan).
const TERRAIN_PADS: Array = [
	[11.6, -33.0, 7.4, 6.6, 0.3],
	# The goristan's terraces end within a metre of their walls (edge), so the ground they
	# raise at the downhill end stays inside the enclosure, clear of the house below.
	[-10.0, -38.1, 2.1, 3.7, 0.9, true, 1.0],
	[-13.75, -38.1, 1.55, 3.7, 2.35, true, 1.0],
	[-17.6, -38.1, 1.55, 3.7, 3.7, true, 1.0],
	# The front step along the lane wall, kept narrow so the lane itself is not raised, and
	# only a little below the next, so a grassy bank and no wall runs between them.
	[-6.85, -38.1, 0.9, 3.7, 0.65, true, 1.0],
	# The dooryard of the house below the goristan, level with its floor (HOUSE_LIFT).
	[-5.6, -31.3, 0.65, 1.9, 0.1, true, 0.9],
]


## Terraced height for a smooth rise h: flat steps of step_h with a short steep riser.
## Returns (height, riser weight 0..1).
static func _terrace(h: float, step_h: float) -> Vector2:
	var q: float = h / step_h
	var k: float = floor(q)
	var f: float = q - k
	var riser_len: float = 0.32
	var t: float = clampf((f - (1.0 - riser_len)) / riser_len, 0.0, 1.0)
	var ts: float = t * t * (3.0 - 2.0 * t)
	return Vector2((k + ts) * step_h, 4.0 * t * (1.0 - t))


static func _build_terrain(ctrl: PrologueController) -> void:
	var x_min: float = -44.0
	var x_max: float = 42.0
	var z_min: float = -146.0
	var z_max: float = 20.0
	var cols: int = 86
	var rows: int = 160

	var verts: Array[Vector3] = []
	var colors: Array[Color] = []
	var foot_path: PackedVector2Array = _trail_line(GORISTAN_PATH)

	for r in range(rows + 1):
		var vz: float = lerpf(z_max, z_min, float(r) / float(rows))
		var base_y: float = PrologueController.slope_y(vz)
		# Steep rocky spur climbs from the pass mouth (z = -82) up +8.5 m onto Chapter I's elevated plateau (z = -104)
		var pt_raw: float = clampf((-vz - 82.0) / 22.0, 0.0, 1.0)
		var plateau_t: float = pt_raw * pt_raw * (3.0 - 2.0 * pt_raw)
		var rz: float = vz - PLATEAU_Z_OFFSET
		var trail_x: float = PrologueController.path_x(vz)
		for c in range(cols + 1):
			var vx: float = lerpf(x_min, x_max, float(c) / float(cols))
			var rx: float = vx - PLATEAU_X_OFFSET
			var dist_from_road: float = absf(vx - trail_x)
			# Steeper amphitheater Zagros hillside rising on both flanks; deepens through the upper stone pass
			var gorge_t: float = clampf((-vz - 42.0) / 36.0, 0.0, 1.0)
			var corridor_half: float = lerpf(4.8, 3.8, gorge_t)
			var flank_slope: float = lerpf(0.34, 0.62, gorge_t)
			var edge_rise: float = maxf(0.0, dist_from_road - corridor_half) * flank_slope
			# Stepped flanks: terraced fields above the village, tilted limestone benches up the
			# gorge. Faded in from ~1 m up, so the lane edge and the houses beside it stay put.
			var step_h: float = lerpf(1.3, 2.3, gorge_t)
			var terr: Vector2 = _terrace(edge_rise + sin(vz * 0.07 + vx * 0.03) * 0.35 * gorge_t, step_h)
			var terr_w: float = smoothstep(0.7, 1.6, edge_rise)
			edge_rise = lerpf(edge_rise, terr.x, terr_w)
			var riser: float = terr.y * terr_w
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
			if vz < -74.0 and vx - trail_x > 8.5:
				var east_open: float = clampf((-vz - 74.0) / 14.0, 0.0, 1.0) * (1.0 - plateau_t)
				vy -= (vx - trail_x - 8.5) * 0.95 * east_open
			for pad in TERRAIN_PADS:
				var pc := Vector2(PrologueController.path_x(pad[1]) + float(pad[0]), float(pad[1]))
				var pad_y: float = PrologueController.slope_y(pc.y) + float(pad[4])
				if pad.size() > 6:
					# Rectangle with a fixed-width edge.
					var edge: float = float(pad[6])
					var out_d: float = maxf(absf(vx - pc.x) - float(pad[2]), absf(vz - pc.y) - float(pad[3]))
					if out_d < edge:
						vy = lerpf(vy, pad_y, smoothstep(edge, 0.0, out_d) * (1.0 - plateau_t))
						riser *= smoothstep(-0.2, edge, out_d)
					continue
				var pq := Vector2((vx - pc.x) / float(pad[2]), (vz - pc.y) / float(pad[3]))
				var pd: float = maxf(absf(pq.x), absf(pq.y)) if pad.size() > 5 and pad[5] else pq.length()
				if pd < 1.6:
					vy = lerpf(vy, pad_y, smoothstep(1.6, 1.0, pd) * (1.0 - plateau_t))
					riser *= smoothstep(0.9, 1.4, pd)
			vy = carve_waterfall_basin(vx, vz, vy)
			verts.append(Vector3(vx, vy, vz))

			var pass_t: float = clampf((-vz - 36.0) / 28.0, 0.0, 1.0)
			# Sun-baked dry limestone & dusty earth: retains chalky-warm undertone even at night.
			var road_col: Color = Color("#5A4F44").lerp(Color("#8E8375"), pass_t)
			var verge_col: Color = Color("#4B443C").lerp(Color("#7A7063"), pass_t)
			var col_mix: float = clampf((dist_from_road - 2.6) / 4.0, 0.0, 1.0)
			var col: Color = road_col.lerp(verge_col, col_mix)
			var wild: float = col_mix
			# Terrace risers: bare pale limestone and dry-stone facing, no grass on them.
			if riser > 0.05 and plateau_t < 0.99:
				col = col.lerp(Color("#8C8374").lerp(Color("#9A8F7C"), pass_t), riser * 0.85)
				wild *= 1.0 - riser * 0.9
			if plateau_t > 0.01:
				var camp_dist: float = Vector2(rx - 0.5, rz - 2.0).length()
				var camp_t: float = clampf(1.0 - camp_dist / 10.5, 0.0, 1.0)
				var plat_col: Color = Color("#A89F90").lerp(Color("#978772"), camp_t * 0.65)
				if rx > 14.0:
					plat_col = plat_col.darkened(0.24)
				col = col.lerp(plat_col, plateau_t)
				var plat_wild: float = clampf(1.0 - camp_t * 1.35, 0.0, 1.0)
				wild = lerpf(wild, plat_wild, plateau_t)
			# The goristan path: trodden bare, no grass on it.
			var pdist: float = INF
			for i in range(foot_path.size() - 1):
				var cp: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(vx, vz), foot_path[i], foot_path[i + 1])
				pdist = minf(pdist, cp.distance_to(Vector2(vx, vz)))
			if pdist < 1.3:
				var pt: float = smoothstep(1.3, 0.4, pdist)
				col = col.lerp(road_col, pt * 0.7)
				wild *= 1.0 - pt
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
		return clampf(1.0 - (absf(x - PrologueController.path_x(z)) - half) / 8.0, 0.0, 1.0)
	GroundKit.scatter_tufts(ctrl.env_root, ctrl._ground, rng, 2200, [
		[GroundKit.Tuft.DRY_GRASS, 6.0, Color("#A4946E")],
		[GroundKit.Tuft.GRASS, 1.8, Color("#6C6B4B")],
		[GroundKit.Tuft.THORN, 2.0, Color("#817A5C")],
	], func(x: float, z: float) -> float: return ctrl._ground.wild_at(x, z) * near_alley.call(x, z))
	GroundKit.scatter_pebbles(ctrl.env_root, ctrl._ground, rng, 1000, [Color("#9E9282"), Color("#897E70"), Color("#B0A28C"), Color("#786E62")],
		func(x: float, z: float) -> float: return (0.35 + 0.65 * ctrl._ground.wild_at(x, z)) * near_alley.call(x, z))


static func _build_corridor_boundaries(ctrl: PrologueController) -> void:
	# End caps below the courtyard and beyond the pass mouth.
	ctrl._add_boundary_wall("CorridorBoundary", Vector3(0.0, 2.0, 11.2), Vector3(14.0, 6.0, 1.0), 0.0)
	ctrl._add_boundary_wall("CorridorBoundary", Vector3(0.0, 18.0, -90.5), Vector3(14.0, 14.0, 1.0), 0.0)
	# Short overlapping wall pieces follow the winding route from the courtyard to the
	# pass: ±5.2 m through the village, tapering into the limestone passage's ±4.1.
	var half_at := func(z: float) -> float:
		return lerpf(5.2, 4.1, clampf((-37.0 - z) / 11.0, 0.0, 1.0))
	var z0: float = 11.2
	while z0 > -91.0:
		var z1: float = maxf(z0 - 2.5, -91.0)
		var zm: float = (z0 + z1) * 0.5
		for side in [-1.0, 1.0]:
			var a := Vector2(PrologueController.path_x(z0) + side * half_at.call(z0), z0)
			var b := Vector2(PrologueController.path_x(z1) + side * half_at.call(z1), z1)
			var d: Vector2 = b - a
			ctrl._add_boundary_wall(
				"CorridorBoundary",
				Vector3((a.x + b.x) * 0.5, PrologueController.slope_y(zm) + 6.0, zm),
				Vector3(1.0, 22.0, d.length() + 0.7),
				rad_to_deg(atan2(d.x, d.y))
			)
		z0 = z1


static func _build_village_props(ctrl: PrologueController) -> void:
	# --- Beat 1: Family Courtyard (z = 10 to 2) ---
	ctrl._place_prop(HOUSE_EYWAN, Vector3(-6.8, PrologueController.slope_y(4.5), 4.5), -90.0, Vector3.ONE)
	var courtyard_hut: Node3D = ctrl._place_prop(HOUSE_HUT_BURNED, Vector3(6.6, PrologueController.slope_y(6.4), 6.4), 102.0, Vector3(1.05, 1.05, 1.05))
	ctrl._burning_houses["courtyard_hut"] = courtyard_hut
	ctrl._setup_house_cutaway(courtyard_hut)
	ctrl._place_prop(TANUR_SCENE, Vector3(3.5, PrologueController.slope_y(5.8), 5.8), -25.0, Vector3.ONE)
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

	# --- Beat 2: the winding lane up through four family compounds and two walled orchards ---
	# Positions are (dx metres off the route, z): see PrologueController.path_x. Rotations are
	# for a straight lane; _trail_rot adds the route's heading so fronts stay square to it
	# as it bends. Buildings stand on the lowest ground under their footprint and are dug
	# into the hillside behind, as village houses are.
	# Burning beat houses: their fires, the tower's roof collapse and the hut whose roof
	# closes the way back are staged on these models (PrologueController._build_fires).
	var beat_houses: Array[Dictionary] = [
		{"key": "alley_tower", "scene": HOUSE_TOWER_BURNED, "dx": -7.0, "z": -3.8, "rot": -71.0, "sc": Vector3.ONE, "r": 2.3},
		{"key": "mid_hut", "scene": HOUSE_HUT_BURNED, "dx": 6.8, "z": -11.0, "rot": 82.0, "sc": Vector3(1.08, 1.05, 1.0), "r": 2.4},
		{"key": "upper_hut", "scene": HOUSE_HUT_BURNED, "dx": -7.6, "z": -21.6, "rot": -107.0, "sc": Vector3(1.06, 1.04, 1.02), "r": 2.4},
		{"key": "hill_hut", "scene": HOUSE_HUT_BURNED, "dx": -15.2, "z": -8.4, "rot": -82.0, "sc": Vector3(1.1, 1.08, 1.1), "r": 2.6},
	]
	for hp in beat_houses:
		var inst: Node3D = _place_house(ctrl, hp["scene"], hp["dx"], hp["z"], hp["rot"], hp["sc"], hp["r"])
		ctrl._burning_houses[String(hp["key"])] = inst
		if float(hp["dx"]) > 0.0 and float(hp["dx"]) < 11.0:
			ctrl._setup_house_cutaway(inst)

	# Single-storey stone-and-mud homes (VillageKit), each with its axur stable or a
	# cement-block annex. Door points (door_x) line up with the villagers' exits in
	# PrologueController._build_fleeing_villagers.
	var kit_houses: Array[Dictionary] = [
		# East of the lane below the burning hut: the house the young man runs out of.
		{"dx": 11.0, "z": -3.0, "rot": 112.0, "w": 6.2, "d": 4.6, "h": 2.95, "seed": 101, "kelim": true,
			"opts": {"annex": "axur", "annex_side": -1.0, "annex_w": 2.6, "door_x": -0.6, "shutters": "shutter", "plaster": "plaster_ochre"}},
		# West, between the tower and Dapîr Gulê's wall, with a cinder-block room added on.
		{"dx": -10.4, "z": -12.8, "rot": -108.0, "w": 6.0, "d": 4.6, "h": 2.85, "seed": 102, "kelim": true,
			"opts": {"annex": "cinder", "annex_side": 1.0, "annex_w": 2.7, "door_x": -0.7, "plaster": "plaster_tan"}},
		# West, the last house before the cart: tin awning over the door, water tank on the roof.
		# Raised off the lowest corner of its plot (lift) so the door is not buried in the bank.
		{"dx": -8.2, "z": -29.6, "rot": -62.0, "w": 5.8, "d": 4.4, "h": 2.8, "seed": 103, "cans": true, "lift": 0.47,
			"opts": {"awning": true, "tank": true, "door_x": -1.2, "plaster": "plaster_buff", "shutters": ""}},
		# Up the western slope: the family's own stable above the courtyard.
		{"dx": -13.8, "z": 0.6, "rot": -95.0, "w": 4.8, "d": 3.8, "h": 2.5, "seed": 104,
			"opts": {"annex": "axur", "annex_side": -1.0, "annex_w": 2.8, "windows": 1, "roller": true}},
		{"dx": -13.4, "z": -19.6, "rot": -92.0, "w": 6.4, "d": 4.6, "h": 3.0, "seed": 105,
			"opts": {"patches": 3, "roller": true, "plaster": "plaster_ochre"}},
		{"dx": -21.8, "z": -13.6, "rot": -70.0, "w": 7.0, "d": 5.0, "h": 3.1, "seed": 106,
			"opts": {"annex": "axur", "annex_side": 1.0, "annex_w": 3.2}},
		{"dx": -21.2, "z": -26.6, "rot": -86.0, "w": 5.4, "d": 4.2, "h": 2.7, "seed": 107, "opts": {}},
		# Up the eastern slope.
		{"dx": 17.6, "z": -4.6, "rot": 84.0, "w": 6.6, "d": 4.8, "h": 3.0, "seed": 108,
			"opts": {"annex": "cinder", "annex_side": -1.0, "annex_w": 2.6, "plaster": "plaster_tan"}},
		# The orchard's house, looking down over its trees.
		{"dx": 16.2, "z": -19.4, "rot": 98.0, "w": 6.0, "d": 4.6, "h": 2.9, "seed": 109,
			"opts": {"annex": "axur", "annex_side": 1.0, "annex_w": 2.6, "shutters": "shutter"}},
		{"dx": 20.4, "z": -10.8, "rot": 110.0, "w": 5.6, "d": 4.4, "h": 2.8, "seed": 110, "opts": {"roller": true}},
		{"dx": 20.8, "z": -27.8, "rot": 94.0, "w": 5.4, "d": 4.2, "h": 2.7, "seed": 111, "opts": {"plaster": "plaster_ochre"}},
	]
	for kh in kit_houses:
		var house: Node3D = VillageKit.house(kh["w"], kh["d"], kh["h"], kh["seed"], kh["opts"])
		_place_kit(ctrl, house, kh["dx"], kh["z"], kh["rot"], maxf(kh["w"], kh["d"]) * 0.45, 0.06 - float(kh.get("lift", 0.0)))
		if float(kh["dx"]) > 0.0 and float(kh["dx"]) < 11.0:
			ctrl._setup_house_cutaway(house)
		if kh.get("kelim", false):
			# A woven kelîm left hanging over the front wall beside the door.
			var kx: float = float(kh["opts"].get("door_x", 0.0)) + 1.3
			var kp: Vector3 = house.transform * Vector3(kx, 1.5, -float(kh["d"]) * 0.5 - 0.06)
			ctrl._place_prop(HANGING_KELIM_SCENE, kp, house.rotation_degrees.y - 180.0)
		if kh.get("cans", false):
			var door: Vector3 = house.transform * (house.get_meta("door_local") as Vector3)
			var cans := VillageKit.jerrycans([[Vector3(0, 0, 0), 12.0, "yellow"], [Vector3(0.42, 0, 0.1), -20.0, "blue"], [Vector3(0.15, 0, 0.55), 70.0, "blue", true]])
			cans.position = door + (house.transform.basis * Vector3(1.0, 0.0, 0.0)) + Vector3(0, -0.02, 0)
			cans.rotation_degrees.y = house.rotation_degrees.y
			ctrl.env_root.add_child(cans)

	# The mizgeft on its levelled terrace above the lane (TERRAIN_PADS): untouched by the fire.
	var mosque: Node3D = MIZGEFT_SCENE.instantiate() as Node3D
	var mz: float = -33.0
	var mpos: Vector3 = _on_trail(11.6, mz)
	mpos.y = PrologueController.slope_y(mz) + float(TERRAIN_PADS[0][4]) - 0.03
	mosque.position = mpos
	mosque.rotation_degrees.y = _trail_rot(90.0, mz)
	ctrl.env_root.add_child(mosque)
	ctrl._setup_house_cutaway(mosque)
	ctrl.set_meta("mizgeft", mosque)

	# Courtyard walls fronting the lane, staggered in and out and a few degrees askew.
	# (The ones carrying the çira lamps at z -8.5 / -16.1 and Dapîr Gulê's at z -17.5 only turn
	# about their middle, so the lamps and her seat stay put.) The two at z -16.1 / -23.6 are
	# the lane side of the eastern orchard.
	var yard_walls: Array[Vector3] = [
		Vector3(-4.4, -0.9, 84.0), Vector3(-4.55, -8.5, 95.0), Vector3(-4.45, -17.5, 87.0),
		Vector3(-4.75, -25.6, 96.0), Vector3(-4.3, -32.4, 83.0),
		Vector3(4.5, 0.9, 93.0), Vector3(4.3, -6.6, 85.0), Vector3(4.5, -16.1, 96.0),
		Vector3(4.6, -23.6, 86.0),
	]
	for yw in yard_walls:
		ctrl._place_prop(WALL_SCENE, _on_trail(yw.x, yw.y), _trail_rot(yw.z, yw.y))

	_build_orchards_and_yards(ctrl)

	# --- Beat 3: Overturned Cart Bottleneck (z = -27) ---
	ctrl._place_prop(CART_SCENE, _on_trail(-1.35, -27.0), _trail_rot(28.0, -27.0), Vector3.ONE)
	ctrl._place_prop(TANUR_SCENE, _on_trail(3.4, -29.5), _trail_rot(40.0, -29.5), Vector3.ONE)

	# --- Beat 4 & 5: Searchlight Ridge & Long Rocky Limestone Mountain Passage (z = -37 to -92) ---
	# Positions here are (dx from the S-curved trail, z): see PrologueController.path_x.
	# Tier 1: angular limestone blocks flanking the walkable corridor, kept clear of it
	# (|dx| >= 3.6 + sc.x * 1.65, plus a little for the curve). Not paired across the trail:
	# tight clusters stand on the outside of each bend (east around z -50, west around
	# z -68), the inside of a bend stays open, with scattered blocks and the oak groves.
	var rock_placements: Array[Dictionary] = [
		# West flank
		{"dx": -7.6,  "z": -44.5, "rot": 60.0,  "sc": Vector3(1.6, 1.5, 1.5)},
		{"dx": -6.4,  "z": -56.5, "rot": 32.0,  "sc": Vector3(1.2, 1.4, 1.2)},
		{"dx": -7.6,  "z": -61.5, "rot": 12.0,  "sc": Vector3(2.0, 2.4, 2.0)},
		{"dx": -8.7,  "z": -64.5, "rot": 48.0,  "sc": Vector3(2.4, 2.9, 2.2)},
		{"dx": -7.9,  "z": -67.8, "rot": -15.0, "sc": Vector3(2.1, 2.6, 2.0)},
		{"dx": -8.4,  "z": -71.2, "rot": 22.0,  "sc": Vector3(2.3, 3.0, 2.2)},
		{"dx": -10.2, "z": -73.8, "rot": 75.0,  "sc": Vector3(1.7, 2.0, 1.6)},
		{"dx": -8.5,  "z": -79.0, "rot": 58.0,  "sc": Vector3(2.5, 3.3, 2.4)},
		# East flank
		{"dx": 9.0,   "z": -47.6, "rot": -70.0, "sc": Vector3(2.2, 2.6, 2.0)},
		{"dx": 7.7,   "z": -51.0, "rot": -52.0, "sc": Vector3(2.0, 2.3, 1.9)},
		{"dx": 9.6,   "z": -53.6, "rot": 10.0,  "sc": Vector3(1.6, 1.8, 1.6)},
		{"dx": 8.2,   "z": -56.0, "rot": -38.0, "sc": Vector3(2.1, 2.5, 2.0)},
		{"dx": 6.4,   "z": -65.0, "rot": -24.0, "sc": Vector3(1.4, 1.6, 1.4)},
		{"dx": 8.5,   "z": -75.0, "rot": -44.0, "sc": Vector3(2.4, 3.1, 2.2)},
		{"dx": 8.6,   "z": -80.5, "rot": -30.0, "sc": Vector3(2.6, 3.2, 2.4)},
		# Pass mouth opens asymmetrically: west wall curves out toward the plateau cliff while the east opens to the valley
		{"dx": -10.4, "z": -85.5, "rot": 18.0,  "sc": Vector3(2.6, 3.1, 2.4)},
		{"dx": 10.6,  "z": -85.0, "rot": -36.0, "sc": Vector3(2.1, 2.0, 2.0), "y": -0.5},
		# Tier 2: upper stepped limestone benches rising along both gorge flanks into the cliff walls
		{"dx": -12.2, "z": -52.0, "rot": 70.0,  "sc": Vector3(2.6, 2.9, 2.3), "y": 3.4},
		{"dx": 13.4,  "z": -57.0, "rot": -65.0, "sc": Vector3(2.6, 3.0, 2.3), "y": 3.9},
		{"dx": -13.0, "z": -65.5, "rot": 35.0,  "sc": Vector3(2.9, 3.4, 2.6), "y": 4.4},
		{"dx": 12.6,  "z": -64.0, "rot": -42.0, "sc": Vector3(3.0, 3.5, 2.6), "y": 4.2},
		{"dx": -14.6, "z": -72.0, "rot": 52.0,  "sc": Vector3(3.2, 3.8, 2.8), "y": 5.4},
		{"dx": 14.0,  "z": -77.0, "rot": -55.0, "sc": Vector3(3.0, 3.3, 2.6), "y": 4.4},
		{"dx": -16.5, "z": -84.5, "rot": 24.0,  "sc": Vector3(3.2, 3.6, 2.8), "y": 4.8},
	]
	var rock_warm: Dictionary = {}
	for rp in rock_placements:
		var rock: Node3D = ctrl._place_prop(ROCK_SCENE, _on_trail(rp["dx"], rp["z"], rp.get("y", 0.0)), rp["rot"], rp["sc"])
		_warm_limestone(rock, rock_warm, 0.32)

	# Shepherd's angular limestone cairns marking the farewell spot and the mouth of the high pass
	Chapter2SetBuilder._build_limestone_cairn(ctrl, _on_trail(2.95, -63.5), 0, false)
	Chapter2SetBuilder._build_limestone_cairn(ctrl, _on_trail(-2.90, -75.0), 1, false)

	# Berû oaks grouped in the shelter on the inside of each bend, never in facing pairs.
	var oak_placements: Array[Dictionary] = [
		{"dx": -5.4, "z": -51.8, "rot": 85.0,  "sc": Vector3(1.15, 1.1, 1.15)},
		{"dx": -6.5, "z": -54.0, "rot": -40.0, "sc": Vector3(0.9, 0.9, 0.9)},
		{"dx": 5.4,  "z": -60.5, "rot": -15.0, "sc": Vector3(0.92, 0.92, 0.92)},
		{"dx": 5.9,  "z": -68.0, "rot": 35.0,  "sc": Vector3(1.0, 1.0, 1.0)},
		{"dx": 5.1,  "z": -70.6, "rot": -70.0, "sc": Vector3(0.84, 0.84, 0.84)},
	]
	for op in oak_placements:
		var oak_inst: Node3D = ctrl._place_prop(OAK_SCENE, _on_trail(op["dx"], op["z"]), op["rot"], op["sc"])
		ctrl._sway_nodes.append(oak_inst)

	# Ledge juniper scrub clinging to the high limestone pass walls
	for jz in [-56.0, -62.0, -69.5, -76.5, -83.5]:
		var side: float = -3.75 if int(absf(jz)) % 2 == 0 else 3.75
		var jun: Node3D = ctrl._place_prop(JUNIPER_SCENE, _on_trail(side, jz, 0.12), jz * 11.0, Vector3(0.92, 0.92, 0.92))
		ctrl._sway_nodes.append(jun)

	# Cool alpine moonlight & drifting pass mist guiding the eye out into the high mountains
	var pass_light := OmniLight3D.new()
	pass_light.name = "MountainPassGlow"
	pass_light.light_color = Color("#9EAAB5")
	pass_light.light_energy = 3.5
	pass_light.omni_range = 24.0
	pass_light.position = _on_trail(0.0, -78.0, 4.2)
	ctrl.env_root.add_child(pass_light)

	var pass_mist := GPUParticles3D.new()
	pass_mist.name = "UpperPassMist"
	pass_mist.position = _on_trail(0.0, -74.0, 2.4)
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
	# (Two more hang on the kit houses up the lane: see _build_village_props.)

	# 3. Arched carved limestone village spring (kanî) with copper jugs & spîndar poplars
	ctrl._place_prop(STONE_KANI_SCENE, Vector3(4.35, PrologueController.slope_y(0.25), 0.25), -84.0, Vector3(1.0, 1.0, 1.0))
	ctrl._place_prop(KUZE_JUGS_SCENE, Vector3(3.65, PrologueController.slope_y(1.15), 1.15), 40.0, Vector3(0.95, 0.95, 0.95))
	ctrl._place_prop(CIRA_LAMP_SCENE, Vector3(3.95, PrologueController.slope_y(0.25) + 0.50, 0.25), -40.0, Vector3(1.05, 1.05, 1.05))
	# One spîndar poplar by the spring (they grow where there is water); walnuts by the houses.
	var village_trees: Array[Dictionary] = [
		{"scene": POPLAR_SCENE, "pos": Vector3(6.4, PrologueController.slope_y(1.8), 1.8),     "rot": 15.0,  "sc": Vector3(0.95, 1.02, 0.95)},
		{"scene": WALNUT_SCENE, "pos": Vector3(-7.6, PrologueController.slope_y(6.6), 6.6),    "rot": 65.0,  "sc": Vector3(0.8, 0.8, 0.8)},
		{"scene": WALNUT_SCENE, "pos": Vector3(8.4, PrologueController.slope_y(6.5), 6.5),     "rot": -28.0, "sc": Vector3(0.92, 0.90, 0.92)},
		{"scene": WALNUT_SCENE, "pos": _on_trail(-8.2, -5.5),  "rot": 48.0,  "sc": Vector3(0.88, 0.86, 0.88)},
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
	ctrl._place_prop(WOODEN_LADDER_SCENE, _on_trail(-4.65, -3.2), _trail_rot(97.0, -3.2), Vector3(1.0, 1.05, 1.0))
	ctrl._place_prop(WOODEN_LADDER_SCENE, _on_trail(4.55, -10.4), _trail_rot(-92.0, -10.4), Vector3(0.98, 1.0, 0.98))
	ctrl._place_prop(WOODEN_LADDER_SCENE, _on_trail(-4.95, -20.2), _trail_rot(80.0, -20.2), Vector3(1.0, 0.92, 1.0))

	# 5. Dropped suitcases & tied bohçe bundles along the alley
	ctrl._place_prop(FLEEING_BUNDLES_SCENE, _on_trail(2.85, -6.8), -42.0, Vector3(1.05, 1.05, 1.05))
	ctrl._place_prop(FLEEING_BUNDLES_SCENE, _on_trail(-2.95, -17.8), 55.0, Vector3(1.0, 1.0, 1.0))
	ctrl._place_prop(FLEEING_BUNDLES_SCENE, _on_trail(2.75, -30.5), -110.0, Vector3(0.98, 0.98, 0.98))
	var pom_alley: Node3D = ctrl._place_prop(POM_TREE_SCENE, _on_trail(-4.7, -8.0), -45.0, Vector3(0.95, 0.95, 0.95))
	ctrl._sway_nodes.append(pom_alley)

	# 6. Weathered shepherd stone ruins & windswept gnarled berû oaks on the pass
	var ruin_pos: Vector3 = _on_trail(-11.0, -46.5)
	ruin_pos.y = ctrl._ground.height(ruin_pos.x, ruin_pos.z) - 0.1
	ctrl._place_prop(STONE_RUIN_SCENE, ruin_pos, 18.0, Vector3(1.05, 1.05, 1.05))
	ctrl._place_prop(STONE_RUIN_SCENE, _on_trail(5.0, -59.0), -158.0, Vector3(1.15, 1.1, 1.15))
	var pass_oak_l: Node3D = ctrl._place_prop(GNARLED_OAK_SCENE, _on_trail(-5.9, -44.0), 24.0, Vector3(1.15, 1.15, 1.15))
	var pass_oak_r: Node3D = ctrl._place_prop(GNARLED_OAK_SCENE, _on_trail(6.3, -63.0), -135.0, Vector3(1.25, 1.2, 1.25))
	ctrl._sway_nodes.append(pass_oak_l)
	ctrl._sway_nodes.append(pass_oak_r)
	var pass_scrub: Array[Dictionary] = [
		{"scene": PISTACHIO_SCENE, "dx": 5.6,  "z": -38.2, "rot": 35.0,   "sc": Vector3(0.95, 0.95, 0.95)},
		{"scene": PISTACHIO_SCENE, "dx": -6.6, "z": -49.4, "rot": -75.0,  "sc": Vector3(1.05, 1.0, 1.05)},
		{"scene": JUNIPER_SCENE,   "dx": -4.6, "z": -43.4, "rot": 18.0,   "sc": Vector3(0.95, 0.95, 0.95)},
		{"scene": JUNIPER_SCENE,   "dx": 5.1,  "z": -50.2, "rot": -120.0, "sc": Vector3(1.0, 1.0, 1.0)},
		{"scene": DEADWOOD_SCENE,  "dx": -5.1, "z": -46.6, "rot": 42.0,   "sc": Vector3(0.95, 0.95, 0.95)},
		{"scene": DEADWOOD_SCENE,  "dx": 5.3,  "z": -66.2, "rot": -60.0,  "sc": Vector3(1.0, 1.0, 1.0)},
	]
	for ps in pass_scrub:
		var ps_inst: Node3D = ctrl._place_prop(ps["scene"], _on_trail(ps["dx"], ps["z"]), ps["rot"], ps["sc"])
		if ps["scene"] != DEADWOOD_SCENE:
			ctrl._sway_nodes.append(ps_inst)

	# Traditional brass çira oil lamps on dry-stone walls & oak torch (meşale)
	var cira_wall_spots: Array[Dictionary] = [
		{"pos": _on_trail(-4.15, -8.5, 0.72),   "rot": 20.0,  "energy": 1.35},
		{"pos": _on_trail(4.15, -16.1, 0.72),  "rot": -35.0, "energy": 1.30},
	]
	for cs in cira_wall_spots:
		ctrl._place_prop(CIRA_LAMP_SCENE, cs["pos"], cs["rot"], Vector3(1.1, 1.1, 1.1))
		var lt := OmniLight3D.new()
		lt.light_color = Color("#FFA43E")
		lt.light_energy = cs["energy"]
		lt.omni_range = 5.4
		lt.position = cs["pos"] + Vector3(0.0, 0.48, 0.0)
		ctrl.env_root.add_child(lt)

	var torch_pos: Vector3 = _on_trail(3.45, -25.6)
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
		var t_inst: Node3D = ctrl._place_prop(sh_scene, _on_trail(c.x, c.y), float(i * 47), Vector3(sc, sc, sc))
		ctrl._sway_nodes.append(t_inst)

	var flower_coords: Array[Vector2] = [
		Vector2(-3.4, 7.6), Vector2(3.4, 4.6), Vector2(-3.9, -51.5), Vector2(3.8, -54.5),
	]
	for i in range(flower_coords.size()):
		var c: Vector2 = flower_coords[i]
		var f_inst: Node3D = ctrl._place_prop(FLOWER_SCENE, _on_trail(c.x, c.y), float(i * 63), Vector3(0.95, 0.95, 0.95))
		ctrl._sway_nodes.append(f_inst)


## World position [param dx] metres off the S-curved pass trail at [param z], [param up] above
## the trail's height there (in the village, where the trail runs along x = 0, dx is just x).
static func _on_trail(dx: float, z: float, up: float = 0.0) -> Vector3:
	return Vector3(PrologueController.path_x(z) + dx, PrologueController.slope_y(z) + up, z)


## A yaw laid out for the straight lane, turned to follow the route at z.
static func _trail_rot(rot: float, z: float) -> float:
	return rot + PrologueController.path_heading_deg(z)


## Lowest terrain under a round footprint of radius r around world (x, z).
static func _floor_y(ctrl: PrologueController, x: float, z: float, r: float) -> float:
	var y: float = ctrl._ground.height(x, z)
	for i in range(8):
		var a: float = TAU * float(i) / 8.0
		for rr in [r * 0.55, r]:
			y = minf(y, ctrl._ground.height(x + cos(a) * rr, z + sin(a) * rr))
	return y


## A house model on the lowest ground under its footprint (dx off the route, z).
static func _place_house(ctrl: PrologueController, scene: PackedScene, dx: float, z: float, rot: float, sc: Vector3, r: float) -> Node3D:
	var p: Vector3 = _on_trail(dx, z)
	p.y = _floor_y(ctrl, p.x, p.z, r) - 0.08
	return ctrl._place_prop(scene, p, _trail_rot(rot, z), sc)


## A VillageKit piece placed like _place_house.
static func _place_kit(ctrl: PrologueController, node: Node3D, dx: float, z: float, rot: float, r: float, sink: float = 0.06) -> Node3D:
	var p: Vector3 = _on_trail(dx, z)
	p.y = _floor_y(ctrl, p.x, p.z, r) - sink
	node.position = p
	node.rotation_degrees.y = _trail_rot(rot, z)
	ctrl.env_root.add_child(node)
	return node


## World XZ polyline from (dx off the route, z) points.
static func _trail_line(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in pts:
		var v: Vector2 = q
		out.append(Vector2(PrologueController.path_x(v.y) + v.x, v.y))
	return out


## Pulls a tree's foliage toward a tint (orchards: a little greener, being watered;
## slope oaks: dustier, late-summer olive and russet). Bark and fruit are left alone.
static func _tint_foliage(node: Node, cache: Dictionary, tint: Color, amount: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s_idx in mi.mesh.get_surface_count():
				var src := mi.get_active_material(s_idx) as StandardMaterial3D
				if src == null or not src.resource_name.to_lower().contains("foliage"):
					continue
				var key: int = src.get_instance_id()
				if not cache.has(key):
					var m := src.duplicate() as StandardMaterial3D
					m.albedo_color = src.albedo_color.lerp(tint, amount)
					cache[key] = m
				mi.set_surface_override_material(s_idx, cache[key])
	for c in node.get_children():
		_tint_foliage(c, cache, tint, amount)


## The two walled orchards (baxçe) the lane winds between, and the low dry-stone yard
## walls tying the hillside houses into compounds. Orchard trees are watered from the
## spring: a shade greener than the parched slopes around them.
static func _build_orchards_and_yards(ctrl: PrologueController) -> void:
	var gy := func(x: float, z: float) -> float: return ctrl._ground.height(x, z)
	var runs: Array = [
		# Eastern orchard behind the lane walls at z -16.1 / -23.6 (gate at z -18 .. -20).
		[[Vector2(4.75, -20.1), Vector2(4.7, -22.0)], 0.95],
		[[Vector2(4.85, -25.3), Vector2(8.5, -25.7), Vector2(12.2, -25.2), Vector2(12.6, -19.5), Vector2(12.0, -13.7), Vector2(8.2, -14.0), Vector2(5.0, -14.5)], 1.0],
		# Western walled ground opposite the mizgeft: the village goristan under its trees.
		# It runs back up the terraces toward the mountain, around the old berû oak there.
		# Its one way in is the concrete steps up from the lane in the middle of the lane-side
		# wall (z -37.45 .. -38.75, _build_goristan).
		[[Vector2(-5.5, -38.75), Vector2(-5.7, -41.6), Vector2(-9.2, -42.2), Vector2(-13.4, -41.7),
			Vector2(-17.3, -42.5), Vector2(-21.0, -42.0), Vector2(-21.6, -37.8), Vector2(-21.2, -33.7), Vector2(-17.4, -33.2),
			Vector2(-13.1, -34.0), Vector2(-9.2, -34.0), Vector2(-6.8, -34.4), Vector2(-5.4, -34.8), Vector2(-5.5, -37.45)], 1.0],
		# Yards in front of the set-back houses on either side of the lower lane.
		[[Vector2(4.9, -0.3), Vector2(8.4, 0.4), Vector2(9.4, -0.2)], 0.9],
		[[Vector2(-4.8, -10.2), Vector2(-7.6, -9.6)], 0.9],
		[[Vector2(-4.8, -15.9), Vector2(-7.8, -16.2)], 0.9],
		# Hillside compounds.
		[[Vector2(-10.4, -15.8), Vector2(-15.9, -16.4), Vector2(-18.4, -17.6)], 0.85],
		[[Vector2(-10.6, 3.4), Vector2(-16.8, 3.0), Vector2(-17.6, -2.2)], 0.85],
		[[Vector2(11.6, -9.4), Vector2(17.2, -9.0)], 0.85],
		[[Vector2(-17.6, -23.4), Vector2(-17.2, -29.6), Vector2(-21.0, -30.6)], 0.8],
	]
	var seed_v: int = 4401
	for run in runs:
		var wall: Node3D = VillageKit.stone_wall_run(_trail_line(run[0]), gy, float(run[1]), seed_v)
		ctrl.env_root.add_child(wall)
		seed_v += 13
	var green_cache: Dictionary = {}
	var orchard_trees: Array[Dictionary] = [
		{"scene": WALNUT_SCENE, "dx": 9.2, "z": -17.2, "rot": 40.0, "sc": 0.95},
		{"scene": POM_TREE_SCENE, "dx": 7.3, "z": -22.4, "rot": -20.0, "sc": 1.0},
		{"scene": POM_TREE_SCENE, "dx": 10.4, "z": -22.8, "rot": 75.0, "sc": 0.92},
		{"scene": POM_TREE_SCENE, "dx": 7.1, "z": -15.9, "rot": 130.0, "sc": 0.88},
		{"scene": POM_TREE_SCENE, "dx": 10.9, "z": -15.3, "rot": -60.0, "sc": 0.95},
		# The goristan's two old trees, left standing among the graves.
		{"scene": WALNUT_SCENE, "dx": -10.0, "z": -36.4, "rot": -15.0, "sc": 0.9},
		{"scene": POM_TREE_SCENE, "dx": -10.9, "z": -35.3, "rot": -110.0, "sc": 0.9},
	]
	for ot in orchard_trees:
		var p: Vector3 = _on_trail(ot["dx"], ot["z"])
		p.y = ctrl._ground.height(p.x, p.z)
		var sc: float = ot["sc"]
		var tree: Node3D = ctrl._place_prop(ot["scene"], p, ot["rot"], Vector3(sc, sc, sc))
		_tint_foliage(tree, green_cache, Color("#5E7246"), 0.22)
		ctrl._sway_nodes.append(tree)
	_build_goristan(ctrl)


## The graves in the walled ground across the lane from the mizgeft, running back up the
## terraces toward the mountain. Each lies
## across the qibla (the mizgeft's mihrab wall faces it, local +Z), the body on its right
## side facing Mecca, so the head slab stands at the end 90 degrees to the left of the
## qibla. Two children's graves, old sunken ones up the slope, and one fresh mound from
## this spring, by which an old woman sits (PrologueController.STRANDED).
static func _build_goristan(ctrl: PrologueController) -> void:
	var mosque: Node3D = ctrl.get_meta("mizgeft", null) as Node3D
	var base_yaw: float = (mosque.rotation_degrees.y if mosque != null else _trail_rot(90.0, -33.0)) - 90.0
	var spec: Array = []
	# dx, z, length, yaw jitter, kind. In columns on the four levelled terraces
	# (TERRAIN_PADS), never across a riser.
	for gd in [
		# Front step, just inside the lane wall.
		[-6.85, -36.5, 2.05, -2.0, ""],
		[-6.85, -39.8, 1.25, 4.0, ""],
		# Next step, under the walnut: the family's newest, and the fresh grave.
		[-9.2, -35.65, 1.8, 2.0, ""],
		[-9.2, -38.95, 2.0, 1.0, "fresh"],
		[-10.6, -39.2, 1.1, 4.0, ""],
		[-10.6, -40.9, 1.8, -3.0, ""],
		# Second step.
		[-13.1, -35.5, 1.9, 5.0, "old"],
		[-13.1, -38.1, 1.85, -2.0, ""],
		[-13.1, -40.7, 1.8, -5.0, "old"],
		[-14.4, -35.7, 1.9, 3.0, ""],
		[-14.4, -38.5, 1.0, -1.0, ""],
		[-14.4, -40.7, 1.95, 2.0, "old"],
		# Top step, by the old oak: the oldest rows, stones leaning, kerbs gone in places.
		[-16.9, -37.6, 1.9, -4.0, "old"],
		[-16.9, -40.5, 1.85, 6.0, "old"],
		[-18.2, -37.8, 1.8, 3.0, "old"],
		[-18.2, -40.6, 1.9, -2.0, "old"],
	]:
		var p: Vector3 = _on_trail(gd[0], gd[1])
		spec.append({
			"pos": p, "yaw": deg_to_rad(base_yaw + float(gd[3])), "len": gd[2],
			"seed": 7100 + spec.size() * 17, "old": gd[4] == "old", "fresh": gd[4] == "fresh",
		})
	var gy := func(x: float, z: float) -> float: return ctrl._ground.height(x, z)
	ctrl.env_root.add_child(VillageKit.graves(spec, gy))
	ctrl.env_root.add_child(VillageKit.footpath(_trail_line(GORISTAN_PATH), gy, 0.78, 7350))
	# Small cast-concrete steps up from the lane through the gap in the lane-side wall.
	var st_z: float = -38.1
	var st_bottom: Vector3 = _on_trail(-4.55, st_z)
	var st_top: Vector3 = _on_trail(-6.0, st_z)
	var st_low: float = ctrl._ground.height(st_bottom.x, st_bottom.z)
	var steps: Node3D = VillageKit.concrete_steps(ctrl._ground.height(st_top.x, st_top.z) - st_low, 1.1, st_bottom.distance_to(st_top), 7360)
	steps.position = Vector3(st_bottom.x, st_low, st_bottom.z)
	steps.rotation_degrees.y = _trail_rot(90.0, st_z)
	ctrl.env_root.add_child(steps)
	# Dry-stone retaining walls holding up the two upper terraces.
	var seed_v: int = 7300
	# [dx, lower terrace pad, upper terrace pad]: each wall stands on the lower terrace (its
	# ground sampled a metre toward the lane) and finishes flush with the upper one.
	for rw in [[-12.0, 1, 2], [-15.8, 2, 3]]:
		var line: PackedVector2Array = _trail_line([Vector2(rw[0], -34.3), Vector2(rw[0] - 0.05, -38.1), Vector2(rw[0], -41.9)])
		var h: float = float(TERRAIN_PADS[rw[2]][4]) - float(TERRAIN_PADS[rw[1]][4]) - 0.08
		var low_y := func(x: float, z: float) -> float: return ctrl._ground.height(x + 1.0, z)
		ctrl.env_root.add_child(VillageKit.stone_wall_run(line, low_y, h, seed_v, false, 0.6))
		seed_v += 11


## The understated 1980s layer: a leaning line of wooden utility poles with sagging wires
## (one dropping to the mizgeft's loudspeaker), an abandoned pickup at the top of the
## village, plastic jerrycans beside the copper jugs at the spring and by the ablution tap.
static func _build_1988_details(ctrl: PrologueController) -> void:
	var poles: Array[Node3D] = []
	# Along the eastern edge of the lane, just outside the walkable corridor: the line is meant
	# to be seen, even if a pole briefly crosses the follow camera's view.
	for spec in [[5.7, -6.0, 6.2, Vector3(4.0, 8.0, -3.5)], [5.6, -26.8, 6.6, Vector3(-3.0, -6.0, 4.5)], [5.9, -48.6, 6.8, Vector3(5.0, 14.0, 3.0)]]:
		var pole: Node3D = VillageKit.utility_pole(spec[2])
		var p: Vector3 = _on_trail(spec[0], spec[1])
		p.y = ctrl._ground.height(p.x, p.z) - 0.05
		pole.position = p
		pole.rotation_degrees = spec[3]
		ctrl.env_root.add_child(pole)
		poles.append(pole)
	var tips_of := func(pole: Node3D) -> Array:
		var out: Array = []
		for t in (pole.get_meta("tips") as Array):
			out.append(pole.transform * (t as Vector3))
		return out
	for i in range(poles.size() - 1):
		var a: Array = tips_of.call(poles[i])
		var b: Array = tips_of.call(poles[i + 1])
		for k in range(a.size()):
			ctrl.env_root.add_child(VillageKit.wire(a[k], b[k], 0.7 + 0.15 * float(k)))
	# Service drop from the middle pole across the lane to the mizgeft's loudspeaker amplifier.
	var mosque: Node3D = ctrl.get_meta("mizgeft", null) as Node3D
	if mosque != null:
		var roof_corner: Vector3 = mosque.transform * Vector3(Mizgeft.HALL_W * 0.5 - 0.3, Mizgeft.HALL_H + 0.66, -Mizgeft.HALL_D * 0.5 + 0.3)
		ctrl.env_root.add_child(VillageKit.wire((tips_of.call(poles[1]) as Array)[0], roof_corner, 0.5, 8))
		var cans := VillageKit.jerrycans([[Vector3(0, 0, 0), 5.0, "blue"], [Vector3(0.0, 0, 0.45), -25.0, "yellow"]])
		cans.position = mosque.transform * Vector3(-Mizgeft.HALL_W * 0.5 - 1.55, 0.0, -0.3)
		cans.rotation_degrees.y = mosque.rotation_degrees.y
		ctrl.env_root.add_child(cans)
	# Jerrycans waiting by the spring with the copper jugs.
	var spring_cans := VillageKit.jerrycans([[Vector3(0, 0, 0), 30.0, "blue"], [Vector3(0.38, 0, -0.2), 70.0, "yellow"]])
	spring_cans.position = _on_trail(3.35, -0.75)
	ctrl.env_root.add_child(spring_cans)
	# A pickup abandoned right at the edge of the track where it gives out above the
	# mizgeft, nose up the slope, a tyre flat.
	var truck: Node3D = VillageKit.pickup_truck()
	var tp: Vector3 = _on_trail(7.0, -42.6)
	tp.y = _floor_y(ctrl, tp.x, tp.z, 1.6) - 0.1
	truck.position = tp
	var yaw: float = deg_to_rad(-12.0)
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var h_f: float = ctrl._ground.height(tp.x + fwd.x * 2.0, tp.z + fwd.z * 2.0)
	var h_b: float = ctrl._ground.height(tp.x - fwd.x * 2.0, tp.z - fwd.z * 2.0)
	var h_r: float = ctrl._ground.height(tp.x + right.x, tp.z + right.z)
	var h_l: float = ctrl._ground.height(tp.x - right.x, tp.z - right.z)
	truck.rotation = Vector3(atan2(h_f - h_b, 4.0), yaw, -atan2(h_r - h_l, 2.0) - 0.05)
	tp.y = (h_f + h_b) * 0.5 - 0.05
	truck.position = tp
	ctrl.env_root.add_child(truck)


## Widely spaced, stunted berû oaks across the slopes above the village and the trail
## (never in rows, never a forest), dusty olive and early-autumn russet. Far ones cast
## no shadow and do not sway, to keep the web build light.
static func _build_slope_oaks(ctrl: PrologueController) -> void:
	var spots: Array[Vector3] = [
		# dx, z, scale
		Vector3(-26.0, -6.0, 1.15), Vector3(-29.5, -19.0, 1.0), Vector3(-17.5, -34.5, 0.95),
		Vector3(24.5, -2.5, 1.1), Vector3(26.5, -18.0, 0.9), Vector3(16.5, -33.5, 1.05),
		Vector3(-13.5, -49.0, 1.1), Vector3(-17.5, -60.0, 0.9), Vector3(12.0, -51.5, 0.95),
		Vector3(15.5, -62.0, 1.15), Vector3(-12.5, -76.5, 1.0), Vector3(13.5, -79.0, 0.85),
		Vector3(-33.0, -33.0, 1.2), Vector3(31.0, -36.0, 1.0),
	]
	var dusty: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 19880825
	for i in range(spots.size()):
		var sp: Vector3 = spots[i]
		var p: Vector3 = _on_trail(sp.x, sp.y)
		if p.x < -43.0 or p.x > 41.0:
			continue
		p.y = ctrl._ground.height(p.x, p.z) - 0.1
		var scene: PackedScene = OAK_SCENE if i % 3 != 2 else GNARLED_OAK_SCENE
		var sc: float = sp.z
		var oak: Node3D = ctrl._place_prop(scene, p, rng.randf_range(0.0, 360.0), Vector3(sc, sc * rng.randf_range(0.85, 1.0), sc))
		_tint_foliage(oak, dusty, Color("#7A7454"), 0.25)
		if absf(sp.x) > 20.0:
			for mi in oak.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
			slab.position = _on_trail(sx, sz, 0.015)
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
					scree.position = _on_trail(ex, ez, 0.04)
					scree.rotation_degrees = Vector3(rng.randf_range(-10.0, 10.0) - 6.6, rng.randf_range(0.0, 360.0), rng.randf_range(-12.0, 12.0))
					ctrl.env_root.add_child(scree)
		z -= rng.randf_range(1.65, 2.35) if z > -54.0 else rng.randf_range(2.0, 2.8)


static func _build_wall_rubble(ctrl: PrologueController) -> void:
	# Lane-side fronts (side, z) of the houses: fallen wall stones at their feet.
	var fronts: Array[Vector2] = [
		Vector2(1.0, 6.4), Vector2(-1.0, -3.8), Vector2(1.0, -2.8), Vector2(-1.0, -12.5),
		Vector2(1.0, -11.0), Vector2(-1.0, -21.5), Vector2(-1.0, -29.5),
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
				chip.position = Vector3(rx + PrologueController.path_x(rz), PrologueController.slope_y(rz) + s * 0.18, rz)
				chip.rotation_degrees = Vector3(rng.randf_range(-24.0, 24.0), rng.randf_range(0.0, 360.0), rng.randf_range(-24.0, 24.0))
				ctrl.env_root.add_child(chip)
			if rng.randf() < 0.55:
				var tz: float = cz + rng.randf_range(-0.6, 0.6)
				var ts: float = rng.randf_range(0.5, 0.75)
				var tuft: Node3D = ctrl._place_prop(TUFT_SCENE, _on_trail(side * rng.randf_range(4.3, 4.7), tz), rng.randf_range(0.0, 360.0), Vector3(ts, ts, ts))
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
	# Continuous valley walls (MountainRange) instead of single peak models: the village and the
	# gorge sit in a deep valley between talus slopes and stacked limestone cliff bands, the
	# eastern wall falls back past the pass mouth to open the valley, and farther ranges
	# recede beyond it. Each foot line runs with the valley on its left.
	var foot_y := func(x: float, z: float) -> float:
		return ctrl._ground.height(x, z) - 0.4
	var mat: ShaderMaterial = MountainRange.default_material()
	# Northern massif behind Chapter I's plateau; its western end runs on into the west
	# wall's mass, so the two meet like real ranges instead of bending round a corner.
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(80.0, 0.0, -170.0), Vector3(30.0, 0.0, -160.0), Vector3(-8.0, 0.0, -156.0),
		Vector3(-64.0, 0.0, -152.0),
	]), {
		"seed": 3105, "foot_y": foot_y, "material": mat, "name": "NorthMassif",
		"talus": Vector2(12.0, 6.0),
		"bands": [Vector3(16.0, 8.0, 4.0), Vector3(28.0, 14.0, 6.0), Vector3(18.0, 10.0, 6.0), Vector3(14.0, 0.0, 0.0)],
		"crest": Vector2(22.0, 10.0), "taper": Vector2(30.0, 6.0),
	}))
	# West wall above the village and the gorge, from behind the northern massif southward.
	var west := MountainRange.build(PackedVector3Array([
		Vector3(-41.0, 0.0, -184.0), Vector3(-41.0, 0.0, -128.0), Vector3(-36.0, 0.0, -96.0),
		Vector3(-31.0, 0.0, -66.0), Vector3(-36.0, 0.0, -36.0), Vector3(-39.0, 0.0, -4.0),
		Vector3(-38.0, 0.0, 30.0), Vector3(-34.0, 0.0, 80.0),
	]), {
		"seed": 3101, "foot_y": foot_y, "material": mat, "name": "WestValleyWall",
		"talus": Vector2(12.0, 6.0),
		"bands": [Vector3(14.0, 8.0, 4.0), Vector3(26.0, 14.0, 6.0), Vector3(18.0, 10.0, 6.0), Vector3(14.0, 0.0, 0.0)],
		"crest": Vector2(22.0, 10.0), "taper": Vector2(6.0, 30.0),
	})
	ctrl.env_root.add_child(west)
	# East wall above the village and the gorge, falling back east past the pass mouth.
	var east := MountainRange.build(PackedVector3Array([
		Vector3(34.0, 0.0, 80.0), Vector3(37.0, 0.0, 30.0), Vector3(36.0, 0.0, -6.0),
		Vector3(34.0, 0.0, -40.0), Vector3(28.0, 0.0, -66.0), Vector3(36.0, 0.0, -84.0),
		Vector3(60.0, 0.0, -96.0), Vector3(84.0, 0.0, -100.0),
	]), {
		"seed": 3102, "foot_y": foot_y, "material": mat, "name": "EastValleyWall",
		"talus": Vector2(12.0, 5.0),
		"bands": [Vector3(12.0, 9.0, 4.0), Vector3(22.0, 12.0, 6.0), Vector3(16.0, 0.0, 0.0)],
		"crest": Vector2(20.0, 8.0), "taper": Vector2(30.0, 45.0),
	})
	ctrl.env_root.add_child(east)
	# Far side of the open eastern valley, below the plateau's drop-off.
	var far_east := MountainRange.build(PackedVector3Array([
		Vector3(150.0, -26.0, 40.0), Vector3(140.0, -26.0, -40.0), Vector3(128.0, -26.0, -120.0),
		Vector3(110.0, -26.0, -200.0), Vector3(60.0, -26.0, -250.0),
	]), {
		"seed": 3103, "material": mat, "name": "FarEastRange", "shadows": false, "step": 4.0,
		"talus": Vector2(20.0, 8.0),
		"bands": [Vector3(20.0, 14.0, 8.0), Vector3(34.0, 18.0, 10.0), Vector3(24.0, 0.0, 0.0)],
		"crest": Vector2(30.0, 14.0), "taper": Vector2(10.0, 50.0), "valley_floor": Vector2(110.0, 0.0),
		"block": 1.8, "fold": 12.0, "scatter_scale": 1.6,
	})
	ctrl.env_root.add_child(far_east)
	# Distant ridges closing the valley far to the north, seen past the plateau and the gap east.
	var far_north := MountainRange.build(PackedVector3Array([
		Vector3(300.0, -10.0, -330.0), Vector3(160.0, -10.0, -300.0), Vector3(40.0, -10.0, -290.0),
		Vector3(-80.0, -10.0, -300.0), Vector3(-200.0, -10.0, -330.0),
	]), {
		"seed": 3104, "material": mat, "name": "FarNorthRange", "shadows": false, "step": 6.0,
		"talus": Vector2(30.0, 12.0),
		"bands": [Vector3(30.0, 24.0, 12.0), Vector3(46.0, 26.0, 14.0), Vector3(30.0, 0.0, 0.0)],
		"crest": Vector2(40.0, 24.0), "taper": 0.0, "valley_floor": Vector2(140.0, -10.0),
		"block": 2.6, "fold": 20.0, "scatter_scale": 2.4,
	})
	ctrl.env_root.add_child(far_north)


## Moonlight turned the pale limestone of the big backdrop cliffs a cold blue-grey that
## stood apart from the warm village. Each surface gets a copy of its material pulled
## toward sun-baked sand/ochre (still named as stone, so WorldStyle gives it rock detail).
const WARM_LIMESTONE := Color("#B8966A")
const WARM_LIMESTONE_MIX: float = 0.65


static func _warm_limestone(node: Node, cache: Dictionary, mix: float = WARM_LIMESTONE_MIX) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s_idx in mi.mesh.get_surface_count():
				var src := mi.get_active_material(s_idx) as StandardMaterial3D
				if src == null or src.albedo_texture != null:
					continue
				var key: int = src.get_instance_id()
				if not cache.has(key):
					var warm := src.duplicate() as StandardMaterial3D
					warm.albedo_color = src.albedo_color.lerp(WARM_LIMESTONE, mix).darkened(0.04)
					cache[key] = warm
				mi.set_surface_override_material(s_idx, cache[key])
	for c in node.get_children():
		_warm_limestone(c, cache, mix)
