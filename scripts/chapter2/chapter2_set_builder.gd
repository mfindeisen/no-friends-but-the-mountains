extends RefCounted
class_name Chapter2SetBuilder

## Builds the Chapter II 3D environment: goat trail terrain, boundaries, stepping stones,
## cairns, Zagros cliffs, gorge mist, and the şikeft cave sanctuary with cutaway shader.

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
	_build_trail_terrain(ctrl)
	_build_trail_boundaries(ctrl)
	_build_goat_trail_environment(ctrl)
	_build_sikeft_cave_sanctuary(ctrl)


static func _build_trail_terrain(ctrl: Chapter2Controller) -> void:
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
	_scatter_ground_life(ctrl)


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
		var z_mid: float = z - z_step * 0.5
		var cx: float = Chapter2Controller.trail_center_x(z_mid)
		var cy: float = Chapter2Controller.trail_y(z_mid) + 2.5
		for side in [-1.0, 1.0]:
			ctrl._add_boundary_wall("TrailWall", Vector3(cx + side * 3.7, cy, z_mid), Vector3(0.9, 8.0, z_step + 0.8))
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

	# Traditional Kurdish shepherd trail cairns (kevirê rê) marking the switchbacks in the mist!
	for cz in [2.5, -14.0, -28.0, -41.5, -51.5]:
		var side: float = -2.45 if int(absf(cz)) % 2 == 0 else 2.45
		var cpos := Vector3(Chapter2Controller.trail_center_x(cz) + side, Chapter2Controller.trail_y(cz), cz)
		ctrl._place_prop(CAIRN_SCENE, cpos, randf_range(-40.0, 40.0), Vector3(1.05, 1.05, 1.05))

	# The rock step: a low ledge of flat limestone across the trail, just above where the
	# pair stops (STEP_Z). Sunk into the slope so Avîn walks over it, not into it.
	for i in range(3):
		var lz: float = Chapter2Controller.STEP_Z - 1.1 - float(i % 2) * 0.25
		var lx: float = Chapter2Controller.trail_center_x(lz) - 1.7 + float(i) * 1.7
		ctrl._place_prop(ROCK_SCENE, Vector3(lx, Chapter2Controller.trail_y(lz) - 0.22, lz), 15.0 + float(i) * 55.0, Vector3(1.25, 0.32, 0.85))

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

	# Layered Zagros limestone cliff escarpments & broad folded ridges in the twilight mist
	var peaks: Array[Dictionary] = [
		{"scene": CLIFF_WALL, "pos": Vector3(-24.0, 3.0, -18.0),  "rot": 82.0,  "sc": Vector3(1.9, 1.8, 1.5)},
		{"scene": CLIFF_WALL, "pos": Vector3(-22.0, 7.0, -48.0),  "rot": 78.0,  "sc": Vector3(2.0, 2.0, 1.6)},
		{"scene": MTN_PEAK,   "pos": Vector3(-20.0, 6.0, -100.0), "rot": 14.0,  "sc": Vector3(2.6, 2.2, 2.0)},
		{"scene": MTN_PEAK,   "pos": Vector3(28.0, 3.0, -108.0),  "rot": -18.0, "sc": Vector3(2.8, 2.4, 2.1)},
		{"scene": CLIFF_WALL, "pos": Vector3(48.0, -14.0, -24.0), "rot": -88.0, "sc": Vector3(2.4, 2.0, 1.7)},
	]
	for p in peaks:
		ctrl._place_prop(p["scene"], p["pos"], p["rot"], p["sc"])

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
