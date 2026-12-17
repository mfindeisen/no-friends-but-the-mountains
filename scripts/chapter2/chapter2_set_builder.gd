extends RefCounted
class_name Chapter2SetBuilder

## Builds the Chapter II 3D environment: goat trail terrain, boundaries, stepping stones,
## cairns, Zagros cliffs, gorge mist, and the şikeft cave sanctuary with cutaway shader.

const CAVE_SCENE: PackedScene = preload("res://assets/models/zagros_sikeft_cave.glb")
const HEARTH_SCENE: PackedScene = preload("res://assets/models/cave_hearth_blankets.glb")
const WINDBREAK_SCENE: PackedScene = preload("res://assets/models/sikeft_shepherd_windbreak.glb")
const CUTAWAY_SHADER: Shader = preload("res://assets/shaders/occlusion_cutaway.gdshader")
const ROCK_SCENE: PackedScene = preload("res://assets/models/limestone_rock.glb")
const OAK_SCENE: PackedScene = preload("res://assets/models/beru_oak.glb")
const GNARLED_OAK_SCENE: PackedScene = preload("res://assets/models/zagros_oak_gnarled.glb")
const PISTACHIO_SCENE: PackedScene = preload("res://assets/models/zagros_pistachio_scrub.glb")
const JUNIPER_SCENE: PackedScene = preload("res://assets/models/zagros_juniper_ledge.glb")
const DEADWOOD_SCENE: PackedScene = preload("res://assets/models/zagros_deadwood_branches.glb")
const SHRUB_THYME_SCENE: PackedScene = preload("res://assets/models/zagros_shrub_thyme.glb")
const STONE_RUIN_SCENE: PackedScene = preload("res://assets/models/stone_ruin_arch.glb")
const CIRA_LAMP_SCENE: PackedScene = preload("res://assets/models/kurdish_cira_lamp.glb")
const FLEEING_BUNDLES_SCENE: PackedScene = preload("res://assets/models/fleeing_bundles_suitcase.glb")
const KUZE_JUGS_SCENE: PackedScene = preload("res://assets/models/copper_kuze_jugs.glb")
const TEA_TRAY_SCENE: PackedScene = preload("res://assets/models/kurdish_tea_tray.glb")
const DAYE_BEDDING_SCENE: PackedScene = preload("res://assets/models/daye_bedding_cushions.glb")
const DAYE_SIMPLE_BLANKET_SCENE: PackedScene = preload("res://assets/models/daye_simple_blanket.glb")
const FIRE_SCENE: PackedScene = preload("res://scenes/prologue/FireEmitter.tscn")


static func build(ctrl: Chapter2Controller) -> void:
	for step in build_steps(ctrl):
		step.call()


static func build_steps(ctrl: Chapter2Controller) -> Array[Callable]:
	return [
		func() -> void: _build_trail_terrain(ctrl),
		func() -> void: _scatter_ground_life(ctrl),
		func() -> void:
			_build_trail_boundaries(ctrl)
			_build_goat_trail_environment(ctrl),
		func() -> void: _build_grazing_goats(ctrl),
		func() -> void: _build_sikeft_cave_sanctuary(ctrl),
	]


static func _build_trail_terrain(ctrl: Chapter2Controller) -> void:
	var x_min: float = -28.0
	var x_max: float = 28.0
	var z_min: float = -72.0
	var z_max: float = 16.0
	var cols: int = 72
	var rows: int = 108

	var verts: Array[Vector3] = []
	var colors: Array[Color] = []

	for r in range(rows + 1):
		var vz: float = lerpf(z_max, z_min, float(r) / float(rows))
		var base_y: float = Chapter2Controller.trail_y(vz)
		var cx: float = Chapter2Controller.trail_center_x(vz)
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

			# Dry, pale, chalky-warm sedimentary limestone & marl so twilight never turns it into blue-black slate.
			var path_stone := Color("#B8AE9E")
			var limestone_scree := Color("#9E9383")
			var marl_dust := Color("#8F7E6A")
			var cave_floor := Color("#746B60")

			var edge_t: float = clampf((absf(dx) - 2.1) / 3.2, 0.0, 1.0)
			var col: Color = path_stone.lerp(limestone_scree, edge_t)
			if dx < -2.2 and dx > -6.0:
				col = col.lerp(marl_dust, 0.42)
			# Wildness for GroundKit: the goat trail itself and the cave floor stay bare.
			col.a = edge_t
			if vz < -54.0 and absf(dx) < 5.5:
				col = cave_floor
				col.a = 0.0
			colors.append(col)

	var mat: ShaderMaterial = GroundKit.terrain_material({
		"grass_color": Color("#6F6C53"),
		"grass_amount": 0.40,
		"dark_mul": Vector3(0.84, 0.82, 0.78),
		"light_mul": Vector3(1.12, 1.09, 1.02),
		"macro_size": 12.0,
	})
	ctrl._ground = GroundKit.build_terrain(
		ctrl.env_root, x_min, x_max, z_min, z_max, cols, rows, verts, colors, mat,
		"GoatTrailTerrain", "TrailCollider"
	)


## Thorn cushions, dry and dark grass beside the trail; scree everywhere, thicker
## towards the cliff foot and the gorge rim.
static func _scatter_ground_life(ctrl: Chapter2Controller) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1990
	var near_trail := func(x: float, z: float) -> float:
		return clampf(1.0 - (absf(x - Chapter2Controller.trail_center_x(z)) - 7.0) / 6.0, 0.0, 1.0)
	GroundKit.scatter_tufts(ctrl.env_root, ctrl._ground, rng, 1900, [
		[GroundKit.Tuft.DRY_GRASS, 5.5, Color("#ADA184")],
		[GroundKit.Tuft.GRASS, 1.8, Color("#76795C")],
		[GroundKit.Tuft.THORN, 2.8, Color("#8E886D")],
	], func(x: float, z: float) -> float: return ctrl._ground.wild_at(x, z) * near_trail.call(x, z))
	GroundKit.scatter_pebbles(ctrl.env_root, ctrl._ground, rng, 1800, [Color("#C8BEB0"), Color("#B6A996"), Color("#A69986"), Color("#D4C9B6")],
		func(x: float, z: float) -> float: return (0.32 + 0.68 * ctrl._ground.wild_at(x, z)) * near_trail.call(x, z))


static func _build_trail_boundaries(ctrl: Chapter2Controller) -> void:
	# Segmented invisible cliff safety walls following the S-curved goat path cleanly
	var z_step: float = 4.0
	var z: float = 10.0
	while z > -54.0:
		var z0: float = z
		var z1: float = z - z_step
		var z_mid: float = (z0 + z1) * 0.5
		var x0: float = Chapter2Controller.trail_center_x(z0)
		var x1: float = Chapter2Controller.trail_center_x(z1)
		var cx: float = (x0 + x1) * 0.5
		var cy: float = Chapter2Controller.trail_y(z_mid) + 2.5
		var dx: float = x1 - x0
		var seg_len: float = sqrt(dx * dx + z_step * z_step) + 0.8
		var yaw_rad: float = atan2(-dx, z_step)
		var yaw_deg: float = rad_to_deg(yaw_rad)
		var rx: float = cos(yaw_rad)
		var rz: float = -sin(yaw_rad)
		for side in [-1.0, 1.0]:
			ctrl._add_boundary_wall("TrailWall", Vector3(cx + side * 3.7 * rx, cy, z_mid + side * 3.7 * rz), Vector3(0.9, 8.0, seg_len), yaw_deg)
		z -= z_step

	# Start south stopper + inside-cave chamber safety bounds (x = -4.2..+4.2, z = -54..-62.5)
	var caps: Array[Dictionary] = [
		{"pos": Vector3(0.0, 2.5, 10.5),                                  "size": Vector3(12.0, 8.0, 1.0)},
		{"pos": Vector3(-4.4, Chapter2Controller.trail_y(-58.0) + 2.5, -58.5), "size": Vector3(1.0, 8.0, 10.0)},
		{"pos": Vector3(4.4, Chapter2Controller.trail_y(-58.0) + 2.5, -58.5),  "size": Vector3(1.0, 8.0, 10.0)},
		{"pos": Vector3(0.0, Chapter2Controller.trail_y(-62.5) + 2.5, -62.8),  "size": Vector3(10.0, 8.0, 1.0)},
	]
	for cap in caps:
		ctrl._add_boundary_wall("CaveCapWall", cap["pos"], cap["size"])


static func _build_goat_trail_environment(ctrl: Chapter2Controller) -> void:
	# Stepping stones guiding the player's çira light along the unpaved limestone goat trail
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color("#C8BEB0")
	stone_mat.roughness = 0.96
	OrganicFX.apply_ground_detail(stone_mat, 0.06)
	stone_mat.vertex_color_use_as_albedo = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 19882
	var shape_rng := RandomNumberGenerator.new()
	shape_rng.seed = 198820
	var z: float = 8.2
	while z > -55.0:
		var cx: float = Chapter2Controller.trail_center_x(z) + rng.randf_range(-1.1, 1.1)
		var slab := MeshInstance3D.new()
		var footprint := Vector2(rng.randf_range(0.65, 1.15), rng.randf_range(0.55, 0.95)) * shape_rng.randf_range(0.85, 1.15)
		slab.mesh = OrganicFX.flagstone_mesh(shape_rng, footprint, 0.08)
		slab.material_override = stone_mat
		slab.position = Vector3(cx, Chapter2Controller.trail_y(z) + 0.015, z)
		slab.rotation_degrees = Vector3((-9.0 if z < 6.0 and z > -54.0 else 0.0) + shape_rng.randf_range(-2.0, 2.0), rng.randf_range(-24.0, 24.0), shape_rng.randf_range(-2.0, 2.0))
		ctrl.env_root.add_child(slab)
		z -= rng.randf_range(1.45, 2.05)

	# Traditional Kurdish shepherd trail cairns (kevirê rê): angular, fractured Zagros
	# limestone slabs stacked in varied formations (matching the surrounding rock strata).
	var cairn_z_list: Array[float] = [2.5, -14.0, -28.0, -41.5, -51.5]
	for idx in range(cairn_z_list.size()):
		var cz: float = cairn_z_list[idx]
		var side: float = -2.45 if int(absf(cz)) % 2 == 0 else 2.45
		var cpos := Vector3(Chapter2Controller.trail_center_x(cz) + side, Chapter2Controller.trail_y(cz), cz)
		var with_wool: bool = is_equal_approx(cz, -41.5)
		_build_limestone_cairn(ctrl, cpos, idx, with_wool)

	# The rock step: a steep, knee-high two-tier limestone ledge across the trail at
	# STEP_Z - 1.15. The main upper slabs sit flush with the raised trail_y() shelf (+0.54 m),
	# with lower foothold stones along the front lip AND a solid GROUND collider flush with
	# step_top_y so Avîn never sinks into the slabs when standing on them.
	var step_rng := RandomNumberGenerator.new()
	step_rng.seed = 19883
	var step_thickness: float = 0.72
	var step_z: float = Chapter2Controller.STEP_Z - 1.15
	var step_cx: float = Chapter2Controller.trail_center_x(step_z)
	var step_top_y: float = Chapter2Controller.trail_y(step_z)
	for i in range(3):
		var lz: float = step_z - float(i % 2) * 0.10
		var lx: float = Chapter2Controller.trail_center_x(lz) - 1.70 + float(i) * 1.70
		var slab := MeshInstance3D.new()
		slab.name = "RockStepSlab%d" % i
		slab.mesh = OrganicFX.flagstone_mesh(step_rng, Vector2(2.35, 1.55), step_thickness)
		slab.material_override = stone_mat
		slab.position = Vector3(lx, step_top_y - step_thickness * 0.5, lz)
		slab.rotation_degrees = Vector3(0.0, step_rng.randf_range(-10.0, 10.0), 0.0)
		ctrl.env_root.add_child(slab)
	# Lower front foothold stones tucked against the front vertical face of the hurdle.
	var lip_thickness: float = 0.34
	var lip_z: float = Chapter2Controller.STEP_Z - 0.52
	var lip_y: float = Chapter2Controller.trail_y(lip_z)
	for i in range(2):
		var lx: float = Chapter2Controller.trail_center_x(lip_z) - 0.85 + float(i) * 1.70
		var lip := MeshInstance3D.new()
		lip.name = "RockStepLip%d" % i
		lip.mesh = OrganicFX.flagstone_mesh(step_rng, Vector2(1.55, 0.78), lip_thickness)
		lip.material_override = stone_mat
		lip.position = Vector3(lx, lip_y - lip_thickness * 0.5, lip_z)
		lip.rotation_degrees = Vector3(0.0, step_rng.randf_range(-14.0, 14.0), 0.0)
		ctrl.env_root.add_child(lip)
	# Dedicated walkable GROUND collider flush with step_top_y (plus gentle back slope)
	# so Avîn's CharacterBody3D stands solidly on the slabs instead of sinking to the coarse terrain mesh.
	var step_body := StaticBody3D.new()
	step_body.name = "RockStepWalkCollider"
	step_body.collision_layer = CollisionLayers.GROUND
	step_body.collision_mask = CollisionLayers.NONE
	var top_cs := CollisionShape3D.new()
	var top_box := BoxShape3D.new()
	top_box.size = Vector3(5.8, 0.36, 1.35)
	top_cs.shape = top_box
	top_cs.position = Vector3(step_cx, step_top_y - 0.18, step_z)
	step_body.add_child(top_cs)
	var back_z0: float = step_z - 0.55
	var back_z1: float = Chapter2Controller.STEP_Z - 2.35
	var back_y0: float = step_top_y
	var back_y1: float = Chapter2Controller.trail_y(back_z1)
	var back_dz: float = back_z1 - back_z0
	var back_dy: float = back_y1 - back_y0
	var back_len: float = sqrt(back_dz * back_dz + back_dy * back_dy)
	var back_cs := CollisionShape3D.new()
	var back_box := BoxShape3D.new()
	back_box.size = Vector3(5.8, 0.30, back_len + 0.15)
	back_cs.shape = back_box
	back_cs.position = Vector3(Chapter2Controller.trail_center_x((back_z0 + back_z1) * 0.5), (back_y0 + back_y1) * 0.5 - 0.15, (back_z0 + back_z1) * 0.5)
	back_cs.rotation.x = atan2(back_dy, -back_dz)
	step_body.add_child(back_cs)
	ctrl.env_root.add_child(step_body)
	# Framing rock outcrops at the outer edges of the step (outside the walkable center).
	for side in [-1.0, 1.0]:
		var ez: float = step_z
		var ex: float = Chapter2Controller.trail_center_x(ez) + side * 3.1
		ctrl._place_prop(ROCK_SCENE, Vector3(ex, Chapter2Controller.trail_y(ez) - 0.38, ez), side * 35.0, Vector3(0.85, 0.58, 0.85))

	# Weathered limestone rock outcrops, windswept berû oaks, wild pistachio, ledge juniper & deadwood flanking the trail
	for i in range(13):
		var rz: float = 4.0 - float(i) * 4.4
		var cx: float = Chapter2Controller.trail_center_x(rz)
		var ry: float = Chapter2Controller.trail_y(rz)
		ctrl._place_prop(ROCK_SCENE, Vector3(cx - 4.8, ry + 0.6, rz), float(i * 37), Vector3(1.5, 1.6, 1.4))
		if i % 2 == 0:
			var oak_sc: PackedScene = GNARLED_OAK_SCENE if (i % 4 == 0) else OAK_SCENE
			var oak_inst: Node3D = ctrl._place_prop(oak_sc, Vector3(cx - 5.4, ry + 0.8, rz - 1.2), float(i * 53), Vector3(1.05, 1.05, 1.05))
			ctrl._sway_nodes.append(oak_inst)
			if i % 4 == 0:
				ctrl._place_prop(DEADWOOD_SCENE, Vector3(cx - 4.1, ry + 0.15, rz - 0.4), float(i * 41), Vector3(0.92, 0.92, 0.92))
		elif i % 3 == 0:
			var pist_inst: Node3D = ctrl._place_prop(PISTACHIO_SCENE, Vector3(cx - 4.6, ry + 0.45, rz - 0.8), float(i * 73), Vector3(0.92, 0.92, 0.92))
			ctrl._sway_nodes.append(pist_inst)
		if i % 3 == 1:
			var sh_inst: Node3D = ctrl._place_prop(SHRUB_THYME_SCENE, Vector3(cx + 2.8, ry - 0.1, rz), float(i * 61), Vector3(0.95, 0.95, 0.95))
			ctrl._sway_nodes.append(sh_inst)
		elif i % 4 == 2:
			var jun_inst: Node3D = ctrl._place_prop(JUNIPER_SCENE, Vector3(cx + 3.1, ry - 0.18, rz - 0.6), float(i * 83), Vector3(0.92, 0.92, 0.92))
			ctrl._sway_nodes.append(jun_inst)

	# Crumbling old shepherd stone windbreak near the searchlight crouch ledge
	ctrl._place_prop(STONE_RUIN_SCENE, Vector3(Chapter2Controller.trail_center_x(-29.5) - 2.6, Chapter2Controller.trail_y(-29.5), -29.5), 22.0, Vector3(1.05, 1.05, 1.05))

	# Continuous valley walls (MountainRange): the high western flank the trail climbs
	# along, wrapping round above the cave, and the far side of the eastern gorge.
	# Each foot line runs with the valley on its left.
	var foot_y := func(x: float, z: float) -> float:
		return ctrl._ground.height(x, z) - 0.4
	var mat: ShaderMaterial = MountainRange.default_material()
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(150.0, -30.0, -116.0), Vector3(80.0, -24.0, -102.0), Vector3(24.0, 0.0, -92.0), Vector3(-14.0, 0.0, -88.0),
		Vector3(-60.0, 0.0, -86.0),
	]), {
		"seed": 3204, "foot_y": foot_y, "material": mat, "ground_color": Color("#978B7B"), "name": "NorthMassif",
		"talus": Vector2(10.0, 6.0),
		"bands": [Vector3(16.0, 8.0, 4.0), Vector3(26.0, 12.0, 6.0), Vector3(16.0, 0.0, 0.0)],
		"crest": Vector2(20.0, 10.0), "taper": Vector2(30.0, 6.0),
	}))
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(-26.0, 0.0, -120.0), Vector3(-26.0, 0.0, -62.0), Vector3(-26.0, 0.0, -24.0),
		Vector3(-25.0, 0.0, 16.0), Vector3(-24.0, 0.0, 60.0),
	]), {
		"seed": 3201, "foot_y": foot_y, "material": mat, "ground_color": Color("#978B7B"), "name": "WestValleyWall",
		"talus": Vector2(10.0, 6.0),
		"bands": [Vector3(16.0, 8.0, 4.0), Vector3(24.0, 12.0, 6.0), Vector3(16.0, 0.0, 0.0)],
		"crest": Vector2(20.0, 10.0), "taper": Vector2(6.0, 30.0),
	}))
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(96.0, -40.0, 80.0), Vector3(88.0, -40.0, -20.0), Vector3(80.0, -40.0, -120.0),
		Vector3(40.0, -40.0, -190.0),
	]), {
		"seed": 3202, "material": mat, "ground_color": Color("#978B7B"), "name": "FarEastRange", "shadows": false, "step": 4.0,
		"talus": Vector2(20.0, 8.0),
		"bands": [Vector3(20.0, 14.0, 8.0), Vector3(34.0, 18.0, 10.0), Vector3(24.0, 0.0, 0.0)],
		"crest": Vector2(30.0, 14.0), "taper": Vector2(10.0, 50.0), "valley_floor": Vector2(72.0, 18.0),
		"block": 1.8, "fold": 12.0, "scatter_scale": 1.6,
	}))
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(260.0, -20.0, -250.0), Vector3(120.0, -20.0, -225.0), Vector3(0.0, -20.0, -215.0),
		Vector3(-140.0, -20.0, -240.0),
	]), {
		"seed": 3203, "material": mat, "ground_color": Color("#978B7B"), "name": "FarNorthRange", "shadows": false, "step": 6.0,
		"talus": Vector2(30.0, 12.0),
		"bands": [Vector3(30.0, 24.0, 12.0), Vector3(46.0, 26.0, 14.0), Vector3(30.0, 0.0, 0.0)],
		"crest": Vector2(40.0, 24.0), "taper": 0.0, "valley_floor": Vector2(140.0, -10.0),
		"block": 2.6, "fold": 20.0, "scatter_scale": 2.4,
	}))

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
	ctrl.env_root.add_child(mist)


## Builds an angular, fractured Zagros limestone shepherd's cairn (kevirê rê) matching
## the trail's sedimentary rock slabs, with 3 distinct stacked variations + optional red wool.
static func _build_limestone_cairn(ctrl: ChapterBase, pos: Vector3, variant_idx: int, with_red_wool: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "ShepherdCairn%d" % variant_idx
	root.position = pos
	ctrl.env_root.add_child(root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4100 + variant_idx * 97
	var variant: int = variant_idx % 3

	var tones: Array[Color] = [Color("#D4CBB9"), Color("#C3B8A5"), Color("#CBB99B"), Color("#B5A894")]
	var mats: Array[StandardMaterial3D] = []
	for t in tones:
		var m := StandardMaterial3D.new()
		m.resource_name = "Mat_LimestoneCairn"
		m.albedo_color = t
		m.roughness = 0.96
		mats.append(m)

	# Stack profiles: [width, depth, thickness] from base upward — angular flat sedimentary slabs.
	var layers: Array[Vector3]
	if variant == 0:
		# Tall balanced shepherd stack (5 slabs)
		layers = [
			Vector3(0.88, 0.72, 0.20),
			Vector3(0.68, 0.56, 0.16),
			Vector3(0.52, 0.44, 0.14),
			Vector3(0.38, 0.32, 0.12),
			Vector3(0.24, 0.20, 0.10),
		]
	elif variant == 1:
		# Broad, squat weathered cairn with tilted flat capstone (4 slabs)
		layers = [
			Vector3(1.02, 0.82, 0.22),
			Vector3(0.78, 0.66, 0.17),
			Vector3(0.54, 0.48, 0.15),
			Vector3(0.36, 0.28, 0.11),
		]
	else:
		# Narrow, slightly off-kilter 6-plate limestone column
		layers = [
			Vector3(0.76, 0.64, 0.18),
			Vector3(0.62, 0.52, 0.14),
			Vector3(0.50, 0.44, 0.13),
			Vector3(0.42, 0.34, 0.12),
			Vector3(0.32, 0.26, 0.10),
			Vector3(0.20, 0.17, 0.09),
		]

	var y_cursor: float = -0.02
	for i in range(layers.size()):
		var dims: Vector3 = layers[i]
		var slab := MeshInstance3D.new()
		slab.mesh = OrganicFX.flagstone_mesh(rng, Vector2(dims.x, dims.y), dims.z)
		slab.material_override = mats[(variant_idx + i) % mats.size()]
		var off_x: float = rng.randf_range(-0.045, 0.045) if i > 0 else 0.0
		var off_z: float = rng.randf_range(-0.045, 0.045) if i > 0 else 0.0
		slab.position = Vector3(off_x, y_cursor + dims.z * 0.5, off_z)
		slab.rotation_degrees = Vector3(
			rng.randf_range(-4.5, 4.5),
			rng.randf_range(0.0, 360.0),
			rng.randf_range(-4.5, 4.5)
		)
		root.add_child(slab)
		y_cursor += dims.z * 0.86

	# Loose angular base scree stones around the cairn foot
	var scree_count: int = 2 + (variant_idx % 2)
	for s_i in range(scree_count):
		var ang: float = (TAU / float(scree_count)) * float(s_i) + rng.randf_range(-0.4, 0.4)
		var rad: float = rng.randf_range(0.42, 0.62)
		var chip := MeshInstance3D.new()
		var th: float = rng.randf_range(0.08, 0.13)
		chip.mesh = OrganicFX.flagstone_mesh(rng, Vector2(rng.randf_range(0.22, 0.36), rng.randf_range(0.18, 0.30)), th)
		chip.material_override = mats[rng.randi() % mats.size()]
		chip.position = Vector3(cos(ang) * rad, th * 0.4, sin(ang) * rad)
		chip.rotation_degrees = Vector3(rng.randf_range(-14.0, 14.0), rng.randf_range(0.0, 360.0), rng.randf_range(-14.0, 14.0))
		root.add_child(chip)

	# Father's memory cairn: a dry oak stick wedged under the upper stone with a knotted red wool strip.
	if with_red_wool:
		var stick := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.012
		cyl.bottom_radius = 0.016
		cyl.height = 0.44
		stick.mesh = cyl
		var wood_mat := StandardMaterial3D.new()
		wood_mat.resource_name = "Mat_WoodCairnTwig"
		wood_mat.albedo_color = Color("#594738")
		wood_mat.roughness = 0.95
		stick.material_override = wood_mat
		stick.position = Vector3(0.10, y_cursor - 0.10, 0.04)
		stick.rotation_degrees = Vector3(12.0, 0.0, -24.0)
		root.add_child(stick)

		var wool := MeshInstance3D.new()
		var wbox := BoxMesh.new()
		wbox.size = Vector3(0.14, 0.055, 0.025)
		wool.mesh = wbox
		var wool_mat := StandardMaterial3D.new()
		wool_mat.resource_name = "Mat_WoolRedRag"
		wool_mat.albedo_color = Color("#942828")
		wool_mat.roughness = 0.94
		wool.material_override = wool_mat
		wool.position = Vector3(0.20, y_cursor + 0.04, 0.06)
		wool.rotation_degrees = Vector3(6.0, 22.0, -18.0)
		root.add_child(wool)

	return root


## Box blockers following the windbreak's arc (radius 2.6 m, 200°–340° in Blender = valley side in Godot).
static func _build_windbreak_collision(ctrl: Chapter2Controller, center: Vector3, yaw_deg: float = 0.0) -> void:
	var radius: float = 2.6
	var segments: int = 7
	var a0: float = deg_to_rad(200.0)
	var a1: float = deg_to_rad(340.0)
	var seg_len: float = radius * (a1 - a0) / float(segments)
	for i in segments:
		var a: float = lerpf(a0, a1, (float(i) + 0.5) / float(segments))
		# Blender (x, y) -> Godot (x, -z)
		var local := Vector3(cos(a) * radius, 0.6, -sin(a) * radius).rotated(Vector3.UP, deg_to_rad(yaw_deg))
		ctrl._add_boundary_wall("WindbreakBlocker", center + local, Vector3(seg_len + 0.05, 1.2, 0.5), rad_to_deg(a + PI * 0.5) + yaw_deg)


## The cave shell is one mesh, so its near (camera-side) wall cannot simply be hidden.
## Each mesh is split into a shadow-only copy with the original materials (keeps the
## cave's shadows intact) and a visible copy using the dithered cutaway shader, which
## opens a soft window between the camera and Avîn while she is inside the şikeft.
static func _setup_cave_cutaway(ctrl: Chapter2Controller, root: Node) -> void:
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
			# The same pixel rock as every other stone in the set.
			mat.set_shader_parameter("detail_tex", WorldStyle.ROCK_TEX)
			mat.set_shader_parameter("texel_m", 0.09)
			visible_copy.set_surface_override_material(i, mat)
			ctrl._cave_cutaway_mats.append(mat)
		src.add_child(visible_copy)
		src.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


static func _build_sikeft_cave_sanctuary(ctrl: Chapter2Controller) -> void:
	# Monumental ancient Kurdish shepherd's limestone cave (şikeft) crowning the top of the goat trail!
	var cave_z: float = -55.8
	var cave_y: float = Chapter2Controller.trail_y(cave_z)
	var cave := ctrl._place_prop(CAVE_SCENE, Vector3(0.0, cave_y, cave_z), 0.0, Vector3(1.12, 1.08, 1.12))
	_setup_cave_cutaway(ctrl, cave)

	# Sheltered stone hearth & refugee blankets hidden inside the cave bend
	var hearth_pos := Vector3(0.0, cave_y, -58.8)
	ctrl._place_prop(HEARTH_SCENE, hearth_pos, 0.0, Vector3(1.0, 1.0, 1.0))

	# Shepherd's dry-stone windbreak with berû brushwood and black goat-hair cloth, built against
	# the left side of the cave mouth. Kept off the camera's right-front sight line so the hearth
	# and the council stay visible.
	var windbreak_pos := Vector3(-2.9, cave_y, -54.3)
	var windbreak_yaw: float = -28.0
	ctrl._place_prop(WINDBREAK_SCENE, windbreak_pos, windbreak_yaw)
	_build_windbreak_collision(ctrl, windbreak_pos, windbreak_yaw)
	ctrl._place_prop(FLEEING_BUNDLES_SCENE, Vector3(-2.8, cave_y, -60.2), 38.0)
	ctrl._place_prop(KUZE_JUGS_SCENE, Vector3(2.5, cave_y, -59.8), -45.0)
	# Dayê's own kelîm under her, if Avîn carried it up (until it goes over Azad).
	var daye_mat_scene: PackedScene = DAYE_BEDDING_SCENE if GameState.prologue_choice == "kelim" and not GameState.gave_kelim else DAYE_SIMPLE_BLANKET_SCENE
	ctrl._daye_mat = ctrl._place_prop(daye_mat_scene, Vector3(-2.1, cave_y, -58.4), -35.0, Vector3(0.95, 0.95, 0.95))

	# Brass çira lamp & tea tray appear warmly once Avîn sets her lamp down and wakes the cave hearth
	ctrl._cave_cira_prop = ctrl._place_prop(CIRA_LAMP_SCENE, Vector3(-0.78, cave_y, -58.1), 15.0, Vector3(1.05, 1.05, 1.05))
	ctrl._cave_cira_prop.visible = false
	ctrl._cave_tea_prop = ctrl._place_prop(TEA_TRAY_SCENE, Vector3(0.75, cave_y, -58.2), -20.0, Vector3(1.05, 1.05, 1.05))
	ctrl._cave_tea_prop.visible = false

	# Faint welcoming amber candle glow tucked deep inside the cave mouth before fire is lit
	ctrl._cave_warm_light = OmniLight3D.new()
	ctrl._cave_warm_light.name = "CaveSanctuaryLight"
	ctrl._cave_warm_light.light_color = Color("#FF9D3E")
	ctrl._cave_warm_light.light_energy = 1.4
	ctrl._cave_warm_light.omni_range = 8.5
	ctrl._cave_warm_light.position = hearth_pos + Vector3(0.0, 0.95, 0.0)
	ctrl.env_root.add_child(ctrl._cave_warm_light)

	ctrl._cave_fire = FIRE_SCENE.instantiate() as FireEmitter
	ctrl._cave_fire.position = hearth_pos + Vector3(0.0, 0.10, 0.0)
	ctrl._cave_fire.base_energy = 5.2
	ctrl._cave_fire.light_range = 12.5
	ctrl._cave_fire.fire_scale = 0.48
	ctrl._cave_fire.cast_shadows = true
	ctrl._cave_fire.visible = false
	ctrl._cave_fire.set_process(false)
	ctrl.env_root.add_child(ctrl._cave_fire)
	ctrl._shader_warmup_nodes.append_array([ctrl._cave_warm_light, ctrl._cave_fire])


## Places a small stray herd of Kurdish mountain goats (bizin) grazing quietly along the
## rocky grassy verges of the goat trail, just outside the walkable corridor bounds so
## they stay clearly lit in twilight and çira lamplight without ever blocking Avîn & Dayê.
static func _build_grazing_goats(ctrl: Chapter2Controller) -> void:
	var goats_root := Node3D.new()
	goats_root.name = "GrazingGoats"
	ctrl.env_root.add_child(goats_root)

	var ground_fn := func(wx: float, wz: float) -> float:
		if ctrl._ground != null:
			return ctrl._ground.height(wx, wz)
		return Chapter2Controller.trail_y(wz)

	var specs: Array[Dictionary] = [
		# Lower trail east verge: pale dun adult + smaller grey-buff young goat grazing near thyme
		{"z": -2.2,  "dx":  3.35, "yaw":  52.0,  "variant": 2, "scale": 1.02, "tether": 0.42, "seed": 8821, "tuft": true},
		{"z": -3.5,  "dx":  3.42, "yaw": 128.0,  "variant": 3, "scale": 0.80, "tether": 0.36, "seed": 8822, "tuft": false},
		# Mid-trail past the rock step: classic black bizina reş on west bank & umber goat across
		{"z": -20.2, "dx": -3.45, "yaw": -72.0,  "variant": 0, "scale": 1.04, "tether": 0.42, "seed": 8823, "tuft": true},
		{"z": -19.0, "dx":  3.35, "yaw":  64.0,  "variant": 1, "scale": 0.96, "tether": 0.40, "seed": 8824, "tuft": true},
		# Upper cliffside bench past the searchlight bend: lone sentinel goat near the şikeft approach
		{"z": -46.4, "dx": -3.85, "yaw": -105.0, "variant": 2, "scale": 1.00, "tether": 0.36, "seed": 8825, "tuft": false},
	]

	for i in range(specs.size()):
		var sp: Dictionary = specs[i]
		var gz: float = float(sp["z"])
		var gx: float = Chapter2Controller.trail_center_x(gz) + float(sp["dx"])
		var gy: float = float(ground_fn.call(gx, gz))

		var goat := MountainGoat.new()
		goat.name = "MountainGoat%d" % i
		goat.variant_index = int(sp["variant"])
		goat.body_scale = float(sp["scale"])
		goat.coat_seed = int(sp["seed"])
		goat.tether_radius = float(sp["tether"])
		goat.watch_target = ctrl.avin
		goat.ground_at = ground_fn
		goat.position = Vector3(gx, gy, gz)
		goat.rotation_degrees.y = float(sp["yaw"])
		goats_root.add_child(goat)

		if bool(sp["tuft"]):
			var fwd := Vector3(-sin(deg_to_rad(float(sp["yaw"]))), 0.0, -cos(deg_to_rad(float(sp["yaw"]))))
			var tx: float = gx + fwd.x * 0.72
			var tz: float = gz + fwd.z * 0.72
			var ty: float = float(ground_fn.call(tx, tz))
			var shrub: Node3D = ctrl._place_prop(SHRUB_THYME_SCENE, Vector3(tx, ty - 0.04, tz), float(i * 67), Vector3(0.72, 0.72, 0.72))
			ctrl._sway_nodes.append(shrub)
