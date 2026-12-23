extends RefCounted
class_name ProloguePlateauVista

## Nocturnal vista beyond the Prologue pass mouth: Chapter I's elevated limestone plateau
## ("The Ridge"), its snowmelt river and waterfall cascading into the plunge pool, and the
## continuous Zagros valley walls and far ridges framing the scene.

const ROCK_SCENE: PackedScene = preload("res://assets/models/limestone_rock.glb")
const WALL_SCENE: PackedScene = preload("res://assets/models/dry_stone_wall.glb")
const OAK_SCENE: PackedScene = preload("res://assets/models/beru_oak.glb")
const GNARLED_OAK_SCENE: PackedScene = preload("res://assets/models/zagros_oak_gnarled.glb")
const STONE_RUIN_SCENE: PackedScene = preload("res://assets/models/stone_ruin_arch.glb")
const SHELTER_SCENE: PackedScene = preload("res://assets/models/camp_tarp_shelter.glb")
const CAMPFIRE_SCENE: PackedScene = preload("res://assets/models/campfire_caydan.glb")
const RIVER_SHADER: Shader = preload("res://assets/shaders/alpine_river.gdshader")
const MOON_GLINT_SHADER: Shader = preload("res://assets/shaders/moon_glint.gdshader")

## World offset of Chapter I's elevated ridge plateau perched higher up the mountainside
## beyond the Prologue stone pass (climbing up & slightly NW around the mountain spur so
## the burning village & valley road fall away below to the East / South-East).
const PLATEAU_X_OFFSET: float = -4.0
const PLATEAU_Z_OFFSET: float = -116.0
const PLATEAU_HEIGHT_ABOVE_PASS: float = 8.5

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

const WARM_LIMESTONE := Color("#B8966A")
const WARM_LIMESTONE_MIX: float = 0.65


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


## Chapter I's exact ridge relief shifted into Prologue coordinates and perched higher
## on the mountain shoulder (+PLATEAU_HEIGHT_ABOVE_PASS above the pass mouth).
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


## Builds a faithful nocturnal vista of Chapter I's elevated limestone plateau ("The Ridge")
## perched +8.5 m higher up the mountainside beyond the pass mouth, reached by a climbing
## rocky switchback trail up the limestone spur: tarp shelter, warm refuge campfire,
## northern berû oak grove, weathered stone ruin, and early-arriving villagers.
static func build_chapter1_plateau_preview(ctrl: PrologueController) -> void:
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


static func build_zagros_backdrop_mountains(ctrl: PrologueController) -> void:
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
static func warm_limestone(node: Node, cache: Dictionary, mix: float = WARM_LIMESTONE_MIX) -> void:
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
		warm_limestone(c, cache, mix)
