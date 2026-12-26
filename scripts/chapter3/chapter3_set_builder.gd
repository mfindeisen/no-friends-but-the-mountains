extends RefCounted
class_name Chapter3SetBuilder

## Builds the Chapter III 3D environment: the windswept Derbend high limestone pass,
## exposed double-sided drop-offs, three natural rock shelters, angular limestone cairns,
## Nesrîn's red scarf caught on a thorn bush, and distant valley smoke plumes.

const ROCK_SCENE: PackedScene = preload("res://assets/models/limestone_rock.glb")
const RED_SCARF_SCENE: PackedScene = preload("res://assets/models/red_scarf.tscn")
const OAK_SCENE: PackedScene = preload("res://assets/models/beru_oak.glb")
const GNARLED_OAK_SCENE: PackedScene = preload("res://assets/models/zagros_oak_gnarled.glb")
const PISTACHIO_SCENE: PackedScene = preload("res://assets/models/zagros_pistachio_scrub.glb")
const JUNIPER_SCENE: PackedScene = preload("res://assets/models/zagros_juniper_ledge.glb")
const DEADWOOD_SCENE: PackedScene = preload("res://assets/models/zagros_deadwood_branches.glb")
const SHRUB_THYME_SCENE: PackedScene = preload("res://assets/models/zagros_shrub_thyme.glb")
const HOUSE_MAIN: PackedScene = preload("res://assets/models/kurdish_house.glb")
const HOUSE_HUT: PackedScene = preload("res://assets/models/kurdish_house_low_hut.glb")
const HOUSE_TERRACE: PackedScene = preload("res://assets/models/kurdish_house_terrace.glb")
const PUDDLE_SHADER: Shader = preload("res://assets/shaders/rain_puddle.gdshader")


static func build(ctrl: Chapter3Controller) -> void:
	for step in build_steps(ctrl):
		step.call()


static func build_steps(ctrl: Chapter3Controller) -> Array[Callable]:
	return [
		func() -> void: _build_pass_terrain(ctrl),
		func() -> void: _scatter_ground_life(ctrl),
		func() -> void:
			_build_pass_boundaries(ctrl)
			_build_pass_landmarks(ctrl),
		func() -> void:
			_build_rain_puddles(ctrl)
			_build_backdrop_mountains(ctrl),
		func() -> void:
			_build_distant_burning_village(ctrl)
			_build_atmosphere_particles(ctrl),
	]


static func _build_pass_terrain(ctrl: Chapter3Controller) -> void:
	var x_min: float = -30.0
	var x_max: float = 30.0
	var z_min: float = -76.0
	var z_max: float = 16.0
	var cols: int = 72
	var rows: int = 104

	var verts: Array[Vector3] = []
	var colors: Array[Color] = []

	for r in range(rows + 1):
		var vz: float = lerpf(z_max, z_min, float(r) / float(rows))
		var base_y: float = Chapter3Controller.pass_y(vz)
		var cx: float = Chapter3Controller.pass_center_x(vz)
		for c in range(cols + 1):
			var vx: float = lerpf(x_min, x_max, float(c) / float(cols))
			var dx: float = absf(vx - cx)
			var vy: float = base_y

			# Exposed high saddle: both flanks drop away steeply past dx > 4.6 m
			if dx > 4.6:
				vy -= (dx - 4.6) * 0.72
			var ridge_noise: float = sin(vx * 0.55 + vz * 0.42) * 0.12 * clampf((dx - 2.6) / 3.5, 0.0, 1.0)
			vy += ridge_noise
			verts.append(Vector3(vx, vy, vz))

			# Cold high-altitude chalky limestone, pale grey scree, and sparse buff marl
			var path_col := Color("#BEB6A8")
			var scree_col := Color("#A29A8E")
			var cliff_col := Color("#8B847A")
			var edge_t: float = clampf((dx - 2.2) / 3.2, 0.0, 1.0)
			var col: Color = path_col.lerp(scree_col, edge_t)
			if dx > 5.2:
				col = col.lerp(cliff_col, clampf((dx - 5.2) / 6.0, 0.0, 1.0))
			col.a = edge_t
			colors.append(col)

	var mat: ShaderMaterial = GroundKit.terrain_material({
		"grass_color": Color("#76735B"),
		"grass_amount": 0.28,
		"dark_mul": Vector3(0.84, 0.84, 0.86),
		"light_mul": Vector3(1.08, 1.07, 1.04),
		"rock_slope_color": Color("#B4ACA0"),
		"rock_slope_amount": 0.82,
		"macro_size": 14.0,
	})
	ctrl._ground = GroundKit.build_terrain(
		ctrl.env_root, x_min, x_max, z_min, z_max, cols, rows, verts, colors, mat,
		"DerbendPassTerrain", "PassCollider"
	)


static func _scatter_ground_life(ctrl: Chapter3Controller) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 19883
	var near_ridge := func(x: float, z: float) -> float:
		return clampf(1.0 - (absf(x - Chapter3Controller.pass_center_x(z)) - 6.5) / 5.5, 0.0, 1.0)
	GroundKit.scatter_tufts(ctrl.env_root, ctrl._ground, rng, 1500, [
		[GroundKit.Tuft.DRY_GRASS, 6.0, Color("#B0A484")],
		[GroundKit.Tuft.THORN, 3.2, Color("#8A846B")],
		[GroundKit.Tuft.GRASS, 1.0, Color("#6D7157")],
	], func(x: float, z: float) -> float: return ctrl._ground.wild_at(x, z) * near_ridge.call(x, z))
	GroundKit.scatter_pebbles(ctrl.env_root, ctrl._ground, rng, 2100, [Color("#CFC6B8"), Color("#BDB3A2"), Color("#A99F8E"), Color("#D8CFC0")],
		func(x: float, z: float) -> float: return (0.35 + 0.65 * ctrl._ground.wild_at(x, z)) * near_ridge.call(x, z))


static func _build_pass_boundaries(ctrl: Chapter3Controller) -> void:
	var z_step: float = 4.0
	var z: float = 10.0
	while z > -62.0:
		var z0: float = z
		var z1: float = z - z_step
		var z_mid: float = (z0 + z1) * 0.5
		var x0: float = Chapter3Controller.pass_center_x(z0)
		var x1: float = Chapter3Controller.pass_center_x(z1)
		var cx: float = (x0 + x1) * 0.5
		var cy: float = Chapter3Controller.pass_y(z_mid) + 2.5
		var dx: float = x1 - x0
		var seg_len: float = sqrt(dx * dx + z_step * z_step) + 0.8
		var yaw_rad: float = atan2(-dx, z_step)
		var yaw_deg: float = rad_to_deg(yaw_rad)
		var rx: float = cos(yaw_rad)
		var rz: float = -sin(yaw_rad)
		for side in [-1.0, 1.0]:
			ctrl._add_boundary_wall("PassWall", Vector3(cx + side * 4.5 * rx, cy, z_mid + side * 4.5 * rz), Vector3(0.9, 8.0, seg_len), yaw_deg)
		z -= z_step

	ctrl._add_boundary_wall("PassSouthCap", Vector3(0.0, 2.5, 10.8), Vector3(12.0, 8.0, 1.0))
	ctrl._add_boundary_wall("PassNorthCap", Vector3(Chapter3Controller.pass_center_x(-61.5), Chapter3Controller.pass_y(-61.5) + 2.5, -61.5), Vector3(12.0, 8.0, 1.0))


static func _build_pass_landmarks(ctrl: Chapter3Controller) -> void:
	# Flat weathered limestone stepping stones along the high pass
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color("#CBC2B4")
	stone_mat.roughness = 0.96
	OrganicFX.apply_ground_detail(stone_mat, 0.06)
	stone_mat.vertex_color_use_as_albedo = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 19884
	var z: float = 7.5
	while z > -57.0:
		var cx: float = Chapter3Controller.pass_center_x(z) + rng.randf_range(-1.2, 1.2)
		var slab := MeshInstance3D.new()
		slab.mesh = OrganicFX.flagstone_mesh(rng, Vector2(rng.randf_range(0.65, 1.15), rng.randf_range(0.55, 0.95)), 0.08)
		slab.material_override = stone_mat
		slab.position = Vector3(cx, Chapter3Controller.pass_y(z) + 0.015, z)
		slab.rotation_degrees = Vector3(rng.randf_range(-3.0, 3.0), rng.randf_range(-25.0, 25.0), rng.randf_range(-3.0, 3.0))
		ctrl.env_root.add_child(slab)
		z -= rng.randf_range(1.6, 2.2)

	# Starting pass cover boulders (flanking the path, never blocking the camera from +Z)
	var s0_y: float = Chapter3Controller.pass_y(6.2)
	ctrl._place_prop(ROCK_SCENE, Vector3(3.1, s0_y - 0.15, 6.0), -22.0, Vector3(0.95, 0.72, 0.90))
	ctrl._place_prop(ROCK_SCENE, Vector3(-3.1, s0_y - 0.15, 5.8), 28.0, Vector3(0.90, 0.68, 0.85))

	# Shelter 1 (z = -16.0): limestone cover boulders on the north-right flank (camera-clear from +Z)
	var s1_z: float = Chapter3Controller.SHELTER1_Z
	var s1_cx: float = Chapter3Controller.pass_center_x(s1_z)
	var s1_y: float = Chapter3Controller.pass_y(s1_z)
	ctrl._place_prop(ROCK_SCENE, Vector3(s1_cx + 3.2, s1_y - 0.15, s1_z - 1.5), -28.0, Vector3(1.15, 0.92, 1.05))
	ctrl._place_prop(ROCK_SCENE, Vector3(s1_cx + 1.5, s1_y - 0.22, s1_z - 2.1), 16.0, Vector3(0.92, 0.62, 0.78))
	var oak1: Node3D = ctrl._place_prop(GNARLED_OAK_SCENE, Vector3(s1_cx - 4.2, s1_y - 0.1, s1_z - 1.5), 24.0, Vector3(1.0, 1.0, 1.0))
	ctrl._sway_nodes.append(oak1)

	# Low stones on the open stretch between the two shelters: all there is to get behind
	# when the rotors come over the ridge (Chapter3Controller.COVER_STONES).
	for stone: Vector3 in Chapter3Controller.COVER_STONES:
		var at := Vector3(Chapter3Controller.pass_center_x(stone.z) + stone.x, 0.0, stone.z)
		at.y = Chapter3Controller.pass_y(at.z) - 0.16
		ctrl._place_prop(ROCK_SCENE, at, stone.y, Vector3(0.62, 0.60, 0.60), Vector3(2.0, 1.4, 1.5))

	# Shelter 2 (z = -36.0): limestone cover boulders on the north-left flank (camera-clear from +Z)
	var s2_z: float = Chapter3Controller.SHELTER2_Z
	var s2_cx: float = Chapter3Controller.pass_center_x(s2_z)
	var s2_y: float = Chapter3Controller.pass_y(s2_z)
	ctrl._place_prop(ROCK_SCENE, Vector3(s2_cx - 3.2, s2_y - 0.15, s2_z - 1.5), 34.0, Vector3(1.15, 0.96, 1.05))
	ctrl._place_prop(ROCK_SCENE, Vector3(s2_cx - 1.5, s2_y - 0.22, s2_z - 2.1), -18.0, Vector3(0.92, 0.64, 0.78))
	var oak2: Node3D = ctrl._place_prop(OAK_SCENE, Vector3(s2_cx + 4.3, s2_y - 0.2, s2_z - 1.2), -55.0, Vector3(0.95, 0.95, 0.95))
	ctrl._sway_nodes.append(oak2)

	# Nesrîn's red scarf caught on a wind-beaten thorn/pistachio bush at z = -43.5
	var sc_pos: Vector3 = Chapter3Controller.scarf_world_pos()
	var bush: Node3D = ctrl._place_prop(PISTACHIO_SCENE, sc_pos + Vector3(-0.25, -0.05, -0.15), 32.0, Vector3(0.85, 0.85, 0.85))
	ctrl._sway_nodes.append(bush)
	ctrl._place_prop(ROCK_SCENE, sc_pos + Vector3(-0.75, -0.20, 0.35), 18.0, Vector3(0.65, 0.45, 0.60))
	ctrl._scarf_node = _build_red_scarf_prop(ctrl, sc_pos + Vector3(0.05, 0.72, 0.05))

	# Sparse windswept flora & angular limestone cairns marking the Derbend saddle
	var cairn_zs: Array[float] = [0.5, -18.5, -34.0, -49.0, -56.5]
	for idx in range(cairn_zs.size()):
		var cz: float = cairn_zs[idx]
		var side: float = -3.1 if idx % 2 == 0 else 3.1
		var cpos := Vector3(Chapter3Controller.pass_center_x(cz) + side, Chapter3Controller.pass_y(cz), cz)
		Chapter2SetBuilder._build_limestone_cairn(ctrl, cpos, idx, idx == 0 and GameState.chapter2_choice == "border_pass")

	for i in range(10):
		var fz: float = 3.0 - float(i) * 5.8
		var fx: float = Chapter3Controller.pass_center_x(fz) + (3.6 if i % 2 == 0 else -3.6)
		var fy: float = Chapter3Controller.pass_y(fz)
		var sc_scene: PackedScene = JUNIPER_SCENE if i % 2 == 0 else SHRUB_THYME_SCENE
		var sh: Node3D = ctrl._place_prop(sc_scene, Vector3(fx, fy - 0.1, fz), float(i * 53), Vector3(0.9, 0.9, 0.9))
		ctrl._sway_nodes.append(sh)
		if i % 3 == 0:
			ctrl._place_prop(DEADWOOD_SCENE, Vector3(fx * 0.85, fy, fz - 0.8), float(i * 37), Vector3(0.85, 0.85, 0.85))

	# Border crest boundary line of low weathered stones at z = -56.5
	var crest_z: float = Chapter3Controller.CREST_Z
	var crest_cx: float = Chapter3Controller.pass_center_x(crest_z)
	var crest_y: float = Chapter3Controller.pass_y(crest_z)
	for side in [-1.0, 1.0]:
		ctrl._place_prop(ROCK_SCENE, Vector3(crest_cx + side * 3.8, crest_y - 0.15, crest_z - 1.2), side * 42.0, Vector3(1.1, 0.95, 1.0))


## Scatters small, reflective rain puddles in shallow limestone dips along the Derbend
## pass: rippled by raindrops in the cloud, still under the open sky.
static func _build_rain_puddles(ctrl: Chapter3Controller) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 19887
	var puddle_root := Node3D.new()
	puddle_root.name = "RainPuddles"
	ctrl.env_root.add_child(puddle_root)

	var base_quad := PlaneMesh.new()
	base_quad.size = Vector2(1.0, 1.0)
	var z: float = 4.2
	var idx: int = 0
	while z > -54.5:
		var px: float = Chapter3Controller.pass_center_x(z) + rng.randf_range(-1.85, 1.85)
		var py: float = ctrl._ground.height(px, z) if (ctrl._ground != null and ctrl._ground.contains(px, z)) else Chapter3Controller.pass_y(z)
		var pw: float = rng.randf_range(0.85, 1.65)
		var pd: float = rng.randf_range(0.75, 1.45)

		var mat := ShaderMaterial.new()
		mat.shader = PUDDLE_SHADER
		mat.set_shader_parameter("seed_offset", float(idx) * 1.37 + rng.randf_range(0.0, 3.0))
		mat.set_shader_parameter("rain", 0.0 if GameState.chapter2_choice == "wait_neighbors" else 1.0)

		var mi := MeshInstance3D.new()
		mi.name = "RainPuddle_%d" % idx
		mi.mesh = base_quad
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(px, py + 0.022, z)
		mi.scale = Vector3(pw, 1.0, pd)
		# Align puddle flush with the uphill pass slope (+0.135 rise per -Z); shape varies via seed_offset
		mi.rotation = Vector3(atan(0.135), 0.0, 0.0)
		puddle_root.add_child(mi)

		idx += 1
		z -= rng.randf_range(2.6, 3.9)


static func _build_red_scarf_prop(ctrl: Chapter3Controller, pos: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.name = "RedScarfProp"
	holder.position = pos
	holder.rotation_degrees = Vector3(0.0, -24.0, 0.0)
	ctrl.env_root.add_child(holder)
	# The same scarf the inventory shows, hanging over the thorn branch.
	var scarf := RED_SCARF_SCENE.instantiate() as Node3D
	scarf.set("draped", true)
	holder.add_child(scarf)
	return holder


static func _build_backdrop_mountains(ctrl: Chapter3Controller) -> void:
	# The pass is a high saddle: continuous ranges (MountainRange) stand across the deep
	# valleys on either side and close the view north toward the border. Each foot line
	# runs with the valley on its left, far outside the corridor (x in [-12, +12]).
	var mat: ShaderMaterial = MountainRange.default_material()
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(-70.0, -34.0, -190.0), Vector3(-82.0, -34.0, -80.0), Vector3(-78.0, -34.0, 20.0),
		Vector3(-60.0, -34.0, 120.0),
	]), {
		"seed": 3301, "material": mat, "ground_color": Color("#9C9488"), "name": "WestRange", "shadows": false, "step": 3.0,
		"talus": Vector2(16.0, 8.0),
		"bands": [Vector3(18.0, 12.0, 6.0), Vector3(30.0, 16.0, 8.0), Vector3(20.0, 0.0, 0.0)],
		"crest": Vector2(26.0, 14.0), "taper": Vector2(30.0, 40.0), "valley_floor": Vector2(58.0, 12.0),
		"block": 1.4, "fold": 10.0, "scatter_scale": 1.3,
	}))
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(60.0, -34.0, 120.0), Vector3(80.0, -34.0, 20.0), Vector3(84.0, -34.0, -80.0),
		Vector3(72.0, -34.0, -190.0),
	]), {
		"seed": 3302, "material": mat, "ground_color": Color("#9C9488"), "name": "EastRange", "shadows": false, "step": 3.0,
		"talus": Vector2(16.0, 8.0),
		"bands": [Vector3(16.0, 12.0, 6.0), Vector3(28.0, 16.0, 8.0), Vector3(22.0, 0.0, 0.0)],
		"crest": Vector2(26.0, 14.0), "taper": Vector2(40.0, 30.0), "valley_floor": Vector2(58.0, 12.0),
		"block": 1.4, "fold": 10.0, "scatter_scale": 1.3,
	}))
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(240.0, -40.0, -280.0), Vector3(100.0, -40.0, -250.0), Vector3(-20.0, -40.0, -245.0),
		Vector3(-200.0, -40.0, -275.0),
	]), {
		"seed": 3303, "material": mat, "ground_color": Color("#9C9488"), "name": "FarNorthRange", "shadows": false, "step": 6.0,
		"talus": Vector2(30.0, 12.0),
		"bands": [Vector3(30.0, 24.0, 12.0), Vector3(46.0, 26.0, 14.0), Vector3(30.0, 0.0, 0.0)],
		"crest": Vector2(40.0, 24.0), "taper": 0.0, "valley_floor": Vector2(140.0, 0.0),
		"block": 2.6, "fold": 20.0, "scatter_scale": 2.4,
	}))


static func _build_atmosphere_particles(ctrl: Chapter3Controller) -> void:
	# Wind-driven high-pass cloud wisps (denser when leaving at first light in the cloud)
	var in_cloud: bool = GameState.chapter2_choice != "wait_neighbors"
	var mist := GPUParticles3D.new()
	mist.name = "PassCloudWisps"
	mist.position = Vector3(0.0, 5.5, -28.0)
	# Many small rags of cloud instead of a few huge ones: up close a big puff showed its
	# single texels as hard-edged rectangles. The grey itself is the scene fog's work.
	mist.amount = 170 if in_cloud else 34
	mist.lifetime = 10.0
	mist.preprocess = 6.0
	var mp := ParticleProcessMaterial.new()
	mp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mp.emission_box_extents = Vector3(14.0, 3.0, 36.0)
	mp.direction = Vector3(0.85, 0.06, 0.25)
	mp.spread = 16.0
	mp.initial_velocity_min = 1.6
	mp.initial_velocity_max = 3.2
	mp.gravity = Vector3(0.0, 0.02, 0.0)
	mp.scale_min = 0.8
	mp.scale_max = 2.1
	var mg := Gradient.new()
	mg.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
	var peak_a: float = 0.26 if in_cloud else 0.11
	mg.colors = PackedColorArray([Color("#9EAAB6", 0.0), Color("#B4C0CC", peak_a), Color("#A4B1BE", peak_a * 0.75), Color("#9EAAB6", 0.0)])
	var mgt := GradientTexture1D.new()
	mgt.gradient = mg
	mp.color_ramp = mgt
	OrganicFX.randomize_puff_rotation(mp)
	mist.process_material = mp
	var puff: QuadMesh = OrganicFX.soft_puff_mesh(2.0)
	(puff.material as ShaderMaterial).set_shader_parameter("near_fade", Vector2(5.0, 13.0))
	mist.draw_pass_1 = puff
	ctrl.env_root.add_child(mist)

	# It only rains inside the cloud. Under the open sky they waited for, the puddles are
	# what is left of the night.
	if in_cloud:
		_build_rain(ctrl)

	# Thin distant valley smoke threads far below behind the pass (visible when looking back)
	for spos in [Vector3(-16.0, -16.5, 58.0), Vector3(14.0, -17.0, 68.0)]:
		var smoke := GPUParticles3D.new()
		smoke.name = "DistantValleySmoke"
		smoke.position = spos
		smoke.amount = 16
		smoke.lifetime = 11.0
		smoke.preprocess = 6.0
		var sp := ParticleProcessMaterial.new()
		sp.direction = Vector3(0.22, 1.0, -0.08)
		sp.spread = 14.0
		sp.initial_velocity_min = 1.6
		sp.initial_velocity_max = 2.6
		sp.gravity = Vector3(0.0, 0.08, 0.0)
		sp.scale_min = 3.8
		sp.scale_max = 8.2
		sp.color = Color("#484B52", 0.36)
		OrganicFX.randomize_puff_rotation(sp)
		smoke.process_material = sp
		smoke.draw_pass_1 = OrganicFX.soft_puff_mesh(2.0)
		ctrl.env_root.add_child(smoke)


static func _build_rain(ctrl: Chapter3Controller) -> void:
	# Cold wind-driven mountain rain slanting across the Derbend pass
	var rain := GPUParticles3D.new()
	rain.name = "PassMountainRain"
	rain.position = Vector3(0.0, 17.5, -26.0)
	rain.amount = 420
	rain.lifetime = 1.35
	rain.preprocess = 1.5
	rain.visibility_aabb = AABB(Vector3(-24.0, -24.0, -50.0), Vector3(48.0, 32.0, 100.0))
	var rp := ParticleProcessMaterial.new()
	rp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rp.emission_box_extents = Vector3(14.0, 3.5, 42.0)
	rp.direction = Vector3(0.24, -1.0, 0.12)
	rp.spread = 3.5
	rp.initial_velocity_min = 14.5
	rp.initial_velocity_max = 18.5
	rp.gravity = Vector3(0.0, -6.0, 0.0)
	rp.particle_flag_align_y = true
	var rain_mesh := QuadMesh.new()
	rain_mesh.size = Vector2(0.022, 0.52)
	var rain_mat := StandardMaterial3D.new()
	rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mat.albedo_color = Color("#C2CFD9", 0.36)
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rain_mat.no_depth_test = false
	rain_mesh.material = rain_mat
	rain.process_material = rp
	rain.draw_pass_1 = rain_mesh
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ctrl.env_root.add_child(rain)

	# Subtle ground-level rain splash mist along the wet limestone path
	var splashes := GPUParticles3D.new()
	splashes.name = "PassRainSplashes"
	splashes.position = Vector3(0.0, 4.4, -26.0)
	splashes.amount = 90
	splashes.lifetime = 0.35
	splashes.preprocess = 0.5
	splashes.visibility_aabb = AABB(Vector3(-12.0, -8.0, -45.0), Vector3(24.0, 18.0, 90.0))
	var spl_p := ParticleProcessMaterial.new()
	spl_p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spl_p.emission_box_extents = Vector3(4.2, 4.0, 34.0)
	spl_p.direction = Vector3(0.15, 1.0, 0.05)
	spl_p.spread = 45.0
	spl_p.initial_velocity_min = 0.45
	spl_p.initial_velocity_max = 0.95
	spl_p.gravity = Vector3(0.0, -4.5, 0.0)
	spl_p.scale_min = 0.06
	spl_p.scale_max = 0.12
	var spl_mesh := QuadMesh.new()
	spl_mesh.size = Vector2(0.16, 0.16)
	var spl_mat := StandardMaterial3D.new()
	spl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spl_mat.albedo_color = Color("#CAD5DE", 0.30)
	spl_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spl_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spl_mesh.material = spl_mat
	splashes.process_material = spl_p
	splashes.draw_pass_1 = spl_mesh
	splashes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ctrl.env_root.add_child(splashes)


## Builds the distant ruined village on a terraced valley bench far below the south side
## of the Derbend pass. Days after the attack, only dark smoke columns and a couple of
## barely visible dying ember glows remain ("Smoke. Still smoke, where our roofs were.").
static func _build_distant_burning_village(ctrl: Chapter3Controller) -> void:
	var root := Node3D.new()
	root.name = "DistantBurningVillage"
	ctrl.env_root.add_child(root)

	# Darkened valley bench & hillside farther south so the village reads as distant.
	var bench_mat := StandardMaterial3D.new()
	bench_mat.resource_name = "Mat_EarthValleyFloor"
	bench_mat.albedo_color = Color("#3F3C38")
	bench_mat.roughness = 0.99
	var bench := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(68.0, 10.0, 42.0)
	bench.mesh = bmesh
	bench.material_override = bench_mat
	bench.position = Vector3(2.0, -23.5, 66.0)
	bench.rotation_degrees = Vector3(-9.0, 4.0, 0.0)
	root.add_child(bench)

	# Distant low village cluster — days after the raid: smouldering roofs, no open fireballs.
	var houses: Array[Dictionary] = [
		{"sc": HOUSE_MAIN,    "pos": Vector3(-11.5, -17.6, 61.0), "rot": 18.0,  "s": 0.56, "smoke": true,  "ember": true},
		{"sc": HOUSE_TERRACE, "pos": Vector3(-2.5,  -17.0, 65.5), "rot": -12.0, "s": 0.58, "smoke": true,  "ember": false},
		{"sc": HOUSE_HUT,     "pos": Vector3(5.8,   -18.0, 60.5), "rot": 24.0,  "s": 0.54, "smoke": false, "ember": false},
		{"sc": HOUSE_MAIN,    "pos": Vector3(12.0,  -17.4, 66.5), "rot": -28.0, "s": 0.56, "smoke": true,  "ember": true},
		{"sc": HOUSE_HUT,     "pos": Vector3(-6.2,  -15.8, 70.0), "rot": 8.0,   "s": 0.52, "smoke": false, "ember": false},
		{"sc": HOUSE_TERRACE, "pos": Vector3(3.5,   -15.6, 71.5), "rot": -6.0,  "s": 0.58, "smoke": true,  "ember": false},
		{"sc": HOUSE_HUT,     "pos": Vector3(-15.5, -18.4, 65.0), "rot": 35.0,  "s": 0.50, "smoke": false, "ember": false},
		{"sc": HOUSE_MAIN,    "pos": Vector3(17.0,  -18.2, 62.5), "rot": -42.0, "s": 0.52, "smoke": false, "ember": false},
		{"sc": HOUSE_HUT,     "pos": Vector3(8.8,   -16.0, 72.0), "rot": 14.0,  "s": 0.50, "smoke": false, "ember": false},
	]

	for h in houses:
		var inst := (h["sc"] as PackedScene).instantiate() as Node3D
		inst.position = h["pos"]
		inst.rotation_degrees.y = float(h["rot"])
		var s: float = float(h["s"])
		inst.scale = Vector3(s, s, s)
		root.add_child(inst)

		var roof_pos: Vector3 = (h["pos"] as Vector3) + Vector3(0.0, 2.2 * s, 0.0)
		if bool(h["ember"]):
			# Very faint, dying coal glow against the charred roof — no blazing orange spheres.
			var ember_light := OmniLight3D.new()
			ember_light.position = roof_pos + Vector3(0.0, 0.9, 0.0)
			ember_light.light_color = Color("#9E3D20")
			ember_light.light_energy = 1.15
			ember_light.omni_range = 8.5
			ember_light.shadow_enabled = false
			root.add_child(ember_light)
			ctrl._village_fire_lights.append(ember_light)

		if bool(h["smoke"]):
			# Slow dark-grey smoke column drifting off the dead roofs into the wet mountain air
			var plume := GPUParticles3D.new()
			plume.position = roof_pos + Vector3(0.0, 0.7, 0.0)
			plume.amount = 28
			plume.lifetime = 12.5
			plume.preprocess = 7.5
			var pp := ParticleProcessMaterial.new()
			pp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pp.emission_box_extents = Vector3(1.1, 0.35, 1.1)
			pp.direction = Vector3(0.26, 1.0, -0.08)
			pp.spread = 16.0
			pp.initial_velocity_min = 1.5
			pp.initial_velocity_max = 2.6
			pp.gravity = Vector3(0.0, 0.10, 0.0)
			pp.scale_min = 3.0
			pp.scale_max = 7.8
			var pg := Gradient.new()
			pg.offsets = PackedFloat32Array([0.0, 0.25, 0.72, 1.0])
			pg.colors = PackedColorArray([Color("#2B2928", 0.0), Color("#383635", 0.52), Color("#4A4C52", 0.34), Color("#585D66", 0.0)])
			var pgt := GradientTexture1D.new()
			pgt.gradient = pg
			pp.color_ramp = pgt
			OrganicFX.randomize_puff_rotation(pp)
			plume.process_material = pp
			plume.draw_pass_1 = OrganicFX.soft_puff_mesh(2.0)
			root.add_child(plume)
