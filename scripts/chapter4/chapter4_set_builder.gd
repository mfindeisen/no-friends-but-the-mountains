extends RefCounted
class_name Chapter4SetBuilder

## Builds the Chapter IV 3D environment: the dry late-summer border valley below the
## Derbend pass. A timber-and-barbed-wire checkpoint line with a wooden drop-bar gate,
## corrugated iron guard shack, registration table, fenced tent yard, name-list board,
## one soot-blackened stove drum (the camp's only patch of warmth), bundles and tarps,
## and distant dry ridges closing the valley south toward the pass.

const ROCK_SCENE: PackedScene = preload("res://assets/models/limestone_rock.glb")
const TARP_SCENE: PackedScene = preload("res://assets/models/camp_tarp_shelter.glb")
const LEAN_TO_SCENE: PackedScene = preload("res://assets/models/lean_to_shelter.glb")
const BUNDLES_SCENE: PackedScene = preload("res://assets/models/fleeing_bundles_suitcase.glb")
const CAYDAN_SCENE: PackedScene = preload("res://assets/models/kurdish_tea_tray.glb")
const OAK_SCENE: PackedScene = preload("res://assets/models/beru_oak.glb")
const PISTACHIO_SCENE: PackedScene = preload("res://assets/models/zagros_pistachio_scrub.glb")
const DEADWOOD_SCENE: PackedScene = preload("res://assets/models/zagros_deadwood_branches.glb")
const WALL_SCENE: PackedScene = preload("res://assets/models/dry_stone_wall.glb")
const HOUSE_HUT: PackedScene = preload("res://assets/models/kurdish_house_low_hut.glb")
const HOUSE_MAIN: PackedScene = preload("res://assets/models/kurdish_house.glb")
const BREAD_SCENE: PackedScene = preload("res://assets/models/nane_tiri.glb")
const BLANKET_SCENE: PackedScene = preload("res://assets/models/daye_simple_blanket.glb")
const FIRE_SCENE: PackedScene = preload("res://scenes/prologue/FireEmitter.tscn")


static func build(ctrl: Chapter4Controller) -> void:
	for step in build_steps(ctrl):
		step.call()


static func build_steps(ctrl: Chapter4Controller) -> Array[Callable]:
	return [
		func() -> void: _build_valley_terrain(ctrl),
		func() -> void: _scatter_ground_life(ctrl),
		func() -> void:
			_build_border_checkpoint(ctrl)
			_build_camp_perimeter_wire(ctrl),
		func() -> void:
			_build_tent_yard(ctrl)
			_build_camp_landmarks(ctrl),
		func() -> void:
			_build_backdrop_mountains(ctrl)
			_build_distant_border_village(ctrl)
			_build_dust_particles(ctrl),
	]


static func _build_valley_terrain(ctrl: Chapter4Controller) -> void:
	var x_min: float = -42.0
	var x_max: float = 42.0
	var z_min: float = -66.0
	var z_max: float = 28.0
	var cols: int = 84
	var rows: int = 92

	var verts: Array[Vector3] = []
	var colors: Array[Color] = []

	for r in range(rows + 1):
		var vz: float = lerpf(z_max, z_min, float(r) / float(rows))
		for c in range(cols + 1):
			var vx: float = lerpf(x_min, x_max, float(c) / float(cols))
			var vy: float = Chapter4Controller.valley_y(vx, vz)
			verts.append(Vector3(vx, vy, vz))

			# Late-summer dusty ochre-tan earth, trodden paler in the lane and camp yard.
			var lane_col := Color("#C2B398")
			var yard_col := Color("#B3A286")
			var wild_col := Color("#9E8E72")
			var dist_lane: float = absf(vx)
			var in_yard: bool = vz < -1.5 and vz > -40.5 and absf(vx) < 15.5
			var col: Color = wild_col
			var wildness: float = 0.85
			if vz >= -1.5 and dist_lane < 4.5:
				var t: float = clampf((dist_lane - 1.4) / 3.1, 0.0, 1.0)
				col = lane_col.lerp(wild_col, t)
				wildness = t * 0.72
			elif in_yard:
				var path_t: float = clampf((absf(vx) - 2.0) / 11.5, 0.0, 1.0)
				col = yard_col.lerp(wild_col, path_t * 0.55)
				wildness = 0.14 + path_t * 0.36
			else:
				var out_t: float = clampf((maxf(absf(vx) - 16.0, 0.0)) / 18.0, 0.0, 1.0)
				col = wild_col.lerp(Color("#8E8068"), out_t * 0.4)
				wildness = 0.9
			col.a = wildness
			colors.append(col)

	var mat: ShaderMaterial = GroundKit.terrain_material({
		"grass_color": Color("#8A8060"),
		"grass_amount": 0.24,
		"dark_mul": Vector3(0.86, 0.84, 0.80),
		"light_mul": Vector3(1.08, 1.06, 1.01),
		"rock_slope_color": Color("#B6A994"),
		"rock_slope_amount": 0.65,
		"macro_size": 16.0,
	})
	ctrl._ground = GroundKit.build_terrain(
		ctrl.env_root, x_min, x_max, z_min, z_max, cols, rows, verts, colors, mat,
		"BorderValleyTerrain", "BorderValleyCollider"
	)


static func _scatter_ground_life(ctrl: Chapter4Controller) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 19884
	GroundKit.scatter_tufts(ctrl.env_root, ctrl._ground, rng, 1100, [
		[GroundKit.Tuft.DRY_GRASS, 6.5, Color("#B6A684")],
		[GroundKit.Tuft.THORN, 2.8, Color("#8D856B")],
		[GroundKit.Tuft.GRASS, 0.6, Color("#737458")],
	], func(x: float, z: float) -> float: return ctrl._ground.wild_at(x, z))
	GroundKit.scatter_pebbles(ctrl.env_root, ctrl._ground, rng, 1500, [Color("#C9BCA6"), Color("#B8AA92"), Color("#A5967E"), Color("#D2C7B4")],
		func(x: float, z: float) -> float: return 0.3 + 0.7 * ctrl._ground.wild_at(x, z))


static func _make_mat(mat_name: String, color_hex: String, roughness: float = 0.88, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = mat_name
	m.albedo_color = Color(color_hex)
	m.roughness = roughness
	m.metallic = metallic
	return m


static func _build_wire_span(
	parent: Node3D,
	start_p: Vector3,
	end_p: Vector3,
	post_mat: Material,
	wire_mat: Material,
	post_spacing: float = 2.6,
	post_h: float = 1.68
) -> void:
	var span_vec: Vector3 = end_p - start_p
	var span_len: float = Vector2(span_vec.x, span_vec.z).length()
	if span_len < 0.2:
		return
	var yaw: float = atan2(span_vec.x, span_vec.z)
	var post_count: int = maxi(2, int(ceil(span_len / post_spacing)) + 1)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.055
	post_mesh.bottom_radius = 0.072
	post_mesh.height = post_h
	post_mesh.radial_segments = 6

	for i in range(post_count):
		var t: float = float(i) / float(post_count - 1)
		var p: Vector3 = start_p.lerp(end_p, t)
		var post := MeshInstance3D.new()
		post.mesh = post_mesh
		post.material_override = post_mat
		post.position = Vector3(p.x, p.y + post_h * 0.5 - 0.08, p.z)
		post.rotation.z = sin(float(i) * 2.1 + p.x) * 0.03
		parent.add_child(post)

	var mid: Vector3 = (start_p + end_p) * 0.5
	var wire_mesh := CylinderMesh.new()
	wire_mesh.top_radius = 0.012
	wire_mesh.bottom_radius = 0.012
	wire_mesh.height = span_len
	wire_mesh.radial_segments = 4

	for h in [0.42, 0.88, 1.38]:
		var strand := MeshInstance3D.new()
		strand.mesh = wire_mesh
		strand.material_override = wire_mat
		strand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strand.position = Vector3(mid.x, mid.y + float(h), mid.z)
		strand.rotation = Vector3(PI * 0.5, yaw, 0.0)
		parent.add_child(strand)


static func _build_border_checkpoint(ctrl: Chapter4Controller) -> void:
	var root := Node3D.new()
	root.name = "BorderCheckpoint"
	ctrl.env_root.add_child(root)

	var post_mat := _make_mat("Mat_TimberPost", "#5D4B38", 0.94)
	var wire_mat := _make_mat("Mat_IronWire", "#3F3E3B", 0.72, 0.55)
	var shed_mat := _make_mat("Mat_IronCorrugated", "#5C6258", 0.82, 0.42)
	var roof_mat := _make_mat("Mat_IronRoof", "#494B47", 0.86, 0.46)
	var wood_mat := _make_mat("Mat_WoodDesk", "#6B5741", 0.92)
	var stripe_red := _make_mat("Mat_PaintRed", "#8A312C", 0.85)
	var stripe_pale := _make_mat("Mat_PaintPale", "#CFC9BC", 0.88)

	# Outer border wire west and east of the checkpoint gap (x = -2.4 .. +2.4)
	_build_wire_span(root, Vector3(-36.0, 0.0, 0.0), Vector3(-2.4, 0.0, 0.0), post_mat, wire_mat, 2.8)
	_build_wire_span(root, Vector3(2.4, 0.0, 0.0), Vector3(36.0, 0.0, 0.0), post_mat, wire_mat, 2.8)

	# Heavy timber gate posts flanking the crossing gap
	var gate_post := BoxMesh.new()
	gate_post.size = Vector3(0.24, 1.85, 0.24)
	for gx in [-2.4, 2.4]:
		var gp := MeshInstance3D.new()
		gp.mesh = gate_post
		gp.material_override = post_mat
		gp.position = Vector3(gx, 0.88, 0.0)
		root.add_child(gp)

	# Wooden drop-bar barrier hinged at x = -2.4, swings up when border_cleared
	var hinge := Node3D.new()
	hinge.name = "BarrierHinge"
	hinge.position = Vector3(-2.35, 1.06, 0.0)
	root.add_child(hinge)
	ctrl._barrier_hinge = hinge

	var arm_len: float = 4.75
	var seg_count: int = 8
	var seg_len: float = arm_len / float(seg_count)
	var seg_mesh := BoxMesh.new()
	seg_mesh.size = Vector3(seg_len + 0.01, 0.14, 0.10)
	for i in range(seg_count):
		var seg := MeshInstance3D.new()
		seg.mesh = seg_mesh
		seg.material_override = stripe_red if i % 2 == 0 else stripe_pale
		seg.position = Vector3((float(i) + 0.5) * seg_len, 0.0, 0.0)
		hinge.add_child(seg)

	# Small counterweight stub behind the hinge
	var stub := MeshInstance3D.new()
	var smesh := BoxMesh.new()
	smesh.size = Vector3(0.85, 0.18, 0.14)
	stub.mesh = smesh
	stub.material_override = post_mat
	stub.position = Vector3(-0.42, 0.0, 0.0)
	hinge.add_child(stub)

	# Rope queue marker with low wooden stanchions just south of the barrier
	var rope_group := Node3D.new()
	rope_group.name = "QueueRopeGroup"
	rope_group.visible = not GameState.border_cleared
	root.add_child(rope_group)
	ctrl._queue_rope = rope_group
	var stanchion_mesh := CylinderMesh.new()
	stanchion_mesh.top_radius = 0.042
	stanchion_mesh.bottom_radius = 0.052
	stanchion_mesh.height = 0.78
	stanchion_mesh.radial_segments = 6
	for sx in [-2.32, 2.32]:
		var st := MeshInstance3D.new()
		st.mesh = stanchion_mesh
		st.material_override = post_mat
		st.position = Vector3(sx, 0.39, 1.65)
		rope_group.add_child(st)
	var rope_mesh := CylinderMesh.new()
	rope_mesh.top_radius = 0.030
	rope_mesh.bottom_radius = 0.030
	rope_mesh.height = 4.65
	rope_mesh.radial_segments = 5
	var rope := MeshInstance3D.new()
	rope.mesh = rope_mesh
	rope.material_override = _make_mat("Mat_BurlapRope", "#9C8D74", 0.96)
	rope.position = Vector3(0.0, 0.64, 1.65)
	rope.rotation = Vector3(0.0, 0.0, PI * 0.5)
	rope_group.add_child(rope)

	# Invisible gate blocker while waiting to be cleared (marked dynamic for NavGrid)
	var gate_wall := ctrl._add_boundary_wall("GateBlocker", Vector3(0.0, 1.5, 0.0), Vector3(5.0, 3.0, 0.5), 0.0, root)
	gate_wall.add_to_group(NavGrid.DYNAMIC_GROUP)
	ctrl._gate_blocker = gate_wall

	# Continuous physical barrier along z = 0 outside the gate gap
	ctrl._add_boundary_wall("BorderWireWestWall", Vector3(-19.2, 1.8, 0.0), Vector3(33.6, 3.6, 0.6), 0.0, root)
	ctrl._add_boundary_wall("BorderWireEastWall", Vector3(19.2, 1.8, 0.0), Vector3(33.6, 3.6, 0.6), 0.0, root)

	# Corrugated-iron border guard shack (west of crossing, clear of camera view from +Z)
	var shack := Node3D.new()
	shack.name = "GuardShack"
	shack.position = Vector3(-5.8, 0.0, -2.5)
	shack.rotation_degrees.y = 14.0
	root.add_child(shack)
	var body := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(2.4, 2.35, 2.1)
	body.mesh = bmesh
	body.material_override = shed_mat
	body.position = Vector3(0.0, 1.175, 0.0)
	shack.add_child(body)
	var roof := MeshInstance3D.new()
	var rmesh := BoxMesh.new()
	rmesh.size = Vector3(2.85, 0.12, 2.55)
	roof.mesh = rmesh
	roof.material_override = roof_mat
	roof.position = Vector3(0.0, 2.42, 0.0)
	roof.rotation_degrees.x = 6.0
	shack.add_child(roof)
	var win := MeshInstance3D.new()
	var wmesh := BoxMesh.new()
	wmesh.size = Vector3(1.15, 0.62, 0.08)
	win.mesh = wmesh
	win.material_override = _make_mat("Mat_GlassDark", "#1F2426", 0.35, 0.25)
	win.position = Vector3(0.0, 1.52, 1.06)
	shack.add_child(win)
	ctrl._add_boundary_wall("ShackWall", Vector3(-5.8, 1.2, -2.5), Vector3(2.5, 2.4, 2.2), 14.0, root)

	# Registration desk & ledger (slightly west so the Guard stands clear of the corner)
	var desk := Node3D.new()
	desk.name = "RegistrationDesk"
	desk.position = Vector3(-3.45, 0.0, -1.80)
	root.add_child(desk)
	var top := MeshInstance3D.new()
	var tmesh := BoxMesh.new()
	tmesh.size = Vector3(1.45, 0.08, 0.72)
	top.mesh = tmesh
	top.material_override = wood_mat
	top.position = Vector3(0.0, 0.78, 0.0)
	desk.add_child(top)
	var leg_mesh := BoxMesh.new()
	leg_mesh.size = Vector3(0.08, 0.78, 0.08)
	for lx in [-0.62, 0.62]:
		for lz in [-0.28, 0.28]:
			var leg := MeshInstance3D.new()
			leg.mesh = leg_mesh
			leg.material_override = post_mat
			leg.position = Vector3(lx, 0.39, lz)
			desk.add_child(leg)
	var ledger := MeshInstance3D.new()
	var lmesh := BoxMesh.new()
	lmesh.size = Vector3(0.42, 0.04, 0.30)
	ledger.mesh = lmesh
	ledger.material_override = _make_mat("Mat_ClothLedger", "#D5CCB8", 0.94)
	ledger.position = Vector3(0.18, 0.84, 0.05)
	ledger.rotation_degrees.y = -11.0
	desk.add_child(ledger)
	ctrl._add_boundary_wall("DeskWall", Vector3(-3.45, 0.5, -1.80), Vector3(1.5, 1.0, 0.8), 0.0, root)

	# Two rusted oil drums beside the guard post
	var drum_mat := _make_mat("Mat_IronDrum", "#4E4942", 0.78, 0.45)
	var drum_mesh := CylinderMesh.new()
	drum_mesh.top_radius = 0.29
	drum_mesh.bottom_radius = 0.29
	drum_mesh.height = 0.88
	drum_mesh.radial_segments = 10
	for dpos in [Vector3(3.4, 0.44, -1.4), Vector3(4.1, 0.44, -1.7)]:
		var dm := MeshInstance3D.new()
		dm.mesh = drum_mesh
		dm.material_override = drum_mat
		dm.position = dpos
		root.add_child(dm)
		ctrl._add_boundary_wall("DrumWall", dpos, Vector3(0.65, 1.0, 0.65), 0.0, root)


static func _build_camp_perimeter_wire(ctrl: Chapter4Controller) -> void:
	var root := Node3D.new()
	root.name = "CampPerimeterWire"
	ctrl.env_root.add_child(root)

	var post_mat := _make_mat("Mat_TimberPost", "#5D4B38", 0.94)
	var wire_mat := _make_mat("Mat_IronWire", "#3F3E3B", 0.72, 0.55)

	# Penned temporary waiting yard: x in [-15.5, 15.5], z in [-40.0, 0.0]
	_build_wire_span(root, Vector3(-15.5, 0.0, 0.0), Vector3(-15.5, 0.0, -40.0), post_mat, wire_mat, 2.9)
	_build_wire_span(root, Vector3(15.5, 0.0, 0.0), Vector3(15.5, 0.0, -40.0), post_mat, wire_mat, 2.9)
	_build_wire_span(root, Vector3(-15.5, 0.0, -40.0), Vector3(15.5, 0.0, -40.0), post_mat, wire_mat, 2.9)

	# Physical boundaries around the yard and southern approach lane
	ctrl._add_boundary_wall("YardWestWall", Vector3(-15.5, 2.0, -20.0), Vector3(0.8, 4.0, 40.5), 0.0, root)
	ctrl._add_boundary_wall("YardEastWall", Vector3(15.5, 2.0, -20.0), Vector3(0.8, 4.0, 40.5), 0.0, root)
	ctrl._add_boundary_wall("YardNorthWall", Vector3(0.0, 2.0, -40.0), Vector3(31.8, 4.0, 0.8), 0.0, root)
	# Approach lane caps south of the border wire
	ctrl._add_boundary_wall("ApproachWestWall", Vector3(-9.5, 2.0, 10.5), Vector3(0.8, 4.0, 22.0), 0.0, root)
	ctrl._add_boundary_wall("ApproachEastWall", Vector3(9.5, 2.0, 10.5), Vector3(0.8, 4.0, 22.0), 0.0, root)
	ctrl._add_boundary_wall("ApproachSouthCap", Vector3(0.0, 2.0, 18.0), Vector3(20.0, 4.0, 0.8), 0.0, root)


static func _build_canvas_tent(parent: Node3D, pos: Vector3, yaw_deg: float, cloth_hex: String, scale_f: float = 1.0) -> void:
	var tent := Node3D.new()
	tent.position = pos
	tent.rotation_degrees.y = yaw_deg
	tent.scale = Vector3.ONE * scale_f
	parent.add_child(tent)

	var canvas_mat := _make_mat("Mat_ClothTent", cloth_hex, 0.96)
	var dark_mat := _make_mat("Mat_ClothTentShade", "#2B2C29", 0.98)
	var pole_mat := _make_mat("Mat_TimberPole", "#5B4A38", 0.94)

	# A-frame refugee tent using a prism mesh
	var body := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.left_to_right = 0.5
	pm.size = Vector3(3.1, 2.05, 4.1)
	body.mesh = pm
	body.material_override = canvas_mat
	body.position = Vector3(0.0, 1.025, 0.0)
	tent.add_child(body)

	# Dark recessed tent opening on the +Z face
	var flap := MeshInstance3D.new()
	var fm := PrismMesh.new()
	fm.left_to_right = 0.5
	fm.size = Vector3(1.15, 1.48, 0.14)
	flap.mesh = fm
	flap.material_override = dark_mat
	flap.position = Vector3(0.0, 0.74, 2.04)
	tent.add_child(flap)

	# Timber ridge pole poking slightly out at both ends
	var ridge := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.04
	rm.bottom_radius = 0.04
	rm.height = 4.45
	rm.radial_segments = 5
	ridge.mesh = rm
	ridge.material_override = pole_mat
	ridge.position = Vector3(0.0, 2.04, 0.0)
	ridge.rotation.x = PI * 0.5
	tent.add_child(ridge)


static func _build_tent_yard(ctrl: Chapter4Controller) -> void:
	var root := Node3D.new()
	root.name = "TentYard"
	ctrl.env_root.add_child(root)

	# Sparse weathered olive/khaki/grey canvas tents arranged along the outer edges,
	# leaving a dusty central passage clear for the follow camera and ambient villagers.
	var tents: Array[Dictionary] = [
		{"pos": Vector3(-11.4, 0.0, -13.5), "rot": 88.0,  "col": "#727564", "s": 1.02},
		{"pos": Vector3(-11.4, 0.0, -24.5), "rot": 92.0,  "col": "#7E7866", "s": 1.00},
		{"pos": Vector3(-11.4, 0.0, -33.4), "rot": 86.0,  "col": "#686B61", "s": 0.96},
		{"pos": Vector3(11.4,  0.0, -10.5), "rot": -88.0, "col": "#7A7463", "s": 1.00},
		{"pos": Vector3(11.4,  0.0, -25.8), "rot": -92.0, "col": "#6E7262", "s": 1.02},
		{"pos": Vector3(11.4,  0.0, -34.2), "rot": -84.0, "col": "#7F7A6B", "s": 0.95},
		# Distant tents beyond the northern wire hinting at the larger crisis
		{"pos": Vector3(-12.0, 0.0, -47.0), "rot": 92.0,  "col": "#707264", "s": 1.00},
		{"pos": Vector3(-2.5,  0.0, -50.5), "rot": 88.0,  "col": "#787364", "s": 0.96},
		{"pos": Vector3(7.5,   0.0, -48.0), "rot": -82.0, "col": "#6B6F61", "s": 1.04},
	]
	for t in tents:
		var pos: Vector3 = t["pos"]
		_build_canvas_tent(root, pos, float(t["rot"]), String(t["col"]), float(t["s"]))
		if pos.z > -41.0:
			var s: float = float(t["s"])
			ctrl._add_boundary_wall("TentWall", pos + Vector3(0.0, 1.0, 0.0), Vector3(3.1 * s, 2.0, 4.1 * s), float(t["rot"]), root)

	# Smaller cloth tarps & fleeing bundles near the edges (clear of Gulê, Hêvî, Azad & Hesen)
	ctrl._place_prop(TARP_SCENE, Vector3(-6.8, 0.0, -22.6), 12.0, Vector3(0.95, 0.95, 0.95), Vector3(2.8, 1.5, 2.2))
	ctrl._place_prop(LEAN_TO_SCENE, Vector3(7.2, 0.0, -29.2), 162.0, Vector3(0.95, 0.95, 0.95), Vector3(2.6, 1.5, 1.8))
	ctrl._place_prop(BUNDLES_SCENE, Vector3(-8.6, 0.0, -15.6), 24.0, Vector3.ONE, Vector3(1.1, 0.8, 1.1))
	ctrl._place_prop(BUNDLES_SCENE, Vector3(8.5, 0.0, -12.8), -38.0, Vector3.ONE, Vector3(1.1, 0.8, 1.1))
	ctrl._place_prop(BUNDLES_SCENE, Vector3(-7.9, 0.0, -24.8), 16.0, Vector3(0.92, 0.92, 0.92), Vector3(1.0, 0.7, 1.0))
	ctrl._place_prop(BUNDLES_SCENE, Vector3(-8.5, 0.0, -31.8), -15.0, Vector3(0.95, 0.95, 0.95))

	# Folded kelîm on Gulê's tarp if Avîn laid it over Azad in the cave
	if GameState.gave_kelim:
		ctrl._place_prop(BLANKET_SCENE, Vector3(-5.6, 0.03, -23.5), 18.0, Vector3(0.88, 0.88, 0.88))
	# What the family by the far fence is tying up
	ctrl._place_prop(BUNDLES_SCENE, Vector3(4.2, 0.0, -38.2), 8.0, Vector3(0.9, 0.9, 0.9), Vector3(0.9, 0.7, 0.9))


static func _build_camp_landmarks(ctrl: Chapter4Controller) -> void:
	var root := Node3D.new()
	root.name = "CampLandmarks"
	ctrl.env_root.add_child(root)

	var post_mat := _make_mat("Mat_TimberPost", "#5D4B38", 0.94)
	var board_mat := _make_mat("Mat_WoodBoard", "#6E5A43", 0.92)
	var paper_mat := _make_mat("Mat_ClothPaper", "#DBD2BF", 0.96)
	var ink_mat := _make_mat("Mat_SootInk", "#2A2622", 0.95)

	# Name-list notice board inside the yard, near the checkpoint lane
	var board := Node3D.new()
	board.name = "NameListBoard"
	board.position = Vector3(-6.8, 0.0, -8.5)
	board.rotation_degrees.y = 32.0
	root.add_child(board)
	for lx in [-0.72, 0.72]:
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.11, 1.95, 0.11)
		leg.mesh = lm
		leg.material_override = post_mat
		leg.position = Vector3(lx, 0.975, 0.0)
		board.add_child(leg)
	var panel := MeshInstance3D.new()
	var pmesh := BoxMesh.new()
	pmesh.size = Vector3(1.75, 1.05, 0.07)
	panel.mesh = pmesh
	panel.material_override = board_mat
	panel.position = Vector3(0.0, 1.38, 0.0)
	board.add_child(panel)
	for i in range(4):
		var sheet := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.32, 0.44, 0.015)
		sheet.mesh = sm
		sheet.material_override = paper_mat
		var sx: float = -0.54 + float(i) * 0.36
		sheet.position = Vector3(sx, 1.38 + (0.04 if i % 2 == 0 else -0.05), 0.045)
		sheet.rotation_degrees.z = float(i % 3 - 1) * 3.5
		board.add_child(sheet)
		# Pencil/crossed lines hinting at lists of names
		for li in range(3):
			var mark := MeshInstance3D.new()
			var mm := BoxMesh.new()
			mm.size = Vector3(0.22, 0.018, 0.008)
			mark.mesh = mm
			mark.material_override = ink_mat
			mark.position = Vector3(sx, 1.48 - float(li) * 0.10 + (0.04 if i % 2 == 0 else -0.05), 0.055)
			board.add_child(mark)
	ctrl._add_boundary_wall("NameListWall", Vector3(-6.8, 0.9, -8.5), Vector3(1.85, 1.8, 0.35), 32.0, root)

	# Soot-blackened stove drum: the camp's one small achieved hearth warmth
	var drum_pos := Vector3(-2.8, 0.0, -19.5)
	var stove := MeshInstance3D.new()
	var dmesh := CylinderMesh.new()
	dmesh.top_radius = 0.42
	dmesh.bottom_radius = 0.44
	dmesh.height = 0.62
	dmesh.radial_segments = 10
	stove.mesh = dmesh
	stove.material_override = _make_mat("Mat_IronStove", "#383532", 0.85, 0.42)
	stove.position = drum_pos + Vector3(0.0, 0.31, 0.0)
	root.add_child(stove)
	ctrl._add_boundary_wall("StoveDrumWall", drum_pos + Vector3(0.0, 0.4, 0.0), Vector3(0.95, 0.9, 0.95), 0.0, root)
	# Small wooden crate with a tin tea tray beside the drum (Şîrîn left her çaydan in the cave)
	var crate := MeshInstance3D.new()
	var crm := BoxMesh.new()
	crm.size = Vector3(0.58, 0.34, 0.44)
	crate.mesh = crm
	crate.material_override = _make_mat("Mat_WoodCrate", "#6B5741", 0.94)
	crate.position = drum_pos + Vector3(0.86, 0.17, 0.24)
	crate.rotation_degrees.y = -14.0
	root.add_child(crate)
	ctrl._place_prop(CAYDAN_SCENE, drum_pos + Vector3(0.86, 0.34, 0.24), -14.0, Vector3(0.82, 0.82, 0.82))
	ctrl._place_prop(DEADWOOD_SCENE, drum_pos + Vector3(-0.92, 0.0, 0.35), 14.0, Vector3(0.62, 0.62, 0.62))

	var stove_fire := FIRE_SCENE.instantiate() as FireEmitter
	stove_fire.name = "CampDrumFire"
	stove_fire.base_energy = 1.95
	stove_fire.light_range = 6.4
	stove_fire.fire_scale = 0.27
	stove_fire.cast_shadows = false
	stove_fire.position = drum_pos + Vector3(0.0, 0.58, 0.0)
	root.add_child(stove_fire)
	stove_fire.add_sound(-7.5, 16.0)
	# Replace heavy night-raid soot smoke with faint pale daylight woodsmoke.
	var smoke_p := stove_fire.get_node_or_null("SmokeParticles") as GPUParticles3D
	if smoke_p != null:
		smoke_p.amount = 10
		smoke_p.lifetime = 3.8
		var sp := ParticleProcessMaterial.new()
		sp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		sp.emission_box_extents = Vector3(0.16, 0.08, 0.16)
		sp.direction = Vector3(0.32, 1.0, 0.08)
		sp.spread = 18.0
		sp.initial_velocity_min = 0.55
		sp.initial_velocity_max = 0.95
		sp.gravity = Vector3(0.25, 0.18, 0.05)
		sp.scale_min = 0.22
		sp.scale_max = 0.42
		var sg := Gradient.new()
		sg.offsets = PackedFloat32Array([0.0, 0.25, 0.72, 1.0])
		sg.colors = PackedColorArray([Color("#9A958E", 0.0), Color("#A6A29C", 0.34), Color("#B4B0AA", 0.22), Color("#B8B5AF", 0.0)])
		var sgt := GradientTexture1D.new()
		sgt.gradient = sg
		sp.color_ramp = sgt
		smoke_p.process_material = sp
		smoke_p.draw_pass_1 = OrganicFX.soft_puff_mesh(1.1)

	# A second, smaller fire between the eastern tents, lit when evening comes
	# (Chapter4Controller._shift_to_evening).
	var ground_fire_pos := Vector3(7.0, 0.0, -19.6)
	var ring_rng := RandomNumberGenerator.new()
	ring_rng.seed = 19891
	var fire_ring: Node3D = OrganicFX.fire_ring(ring_rng, 0.34, 7, Color("#6F675B"))
	fire_ring.position = ground_fire_pos
	root.add_child(fire_ring)
	ctrl._add_boundary_wall("GroundFireWall", ground_fire_pos + Vector3(0.0, 0.3, 0.0), Vector3(0.8, 0.6, 0.8), 0.0, root)
	var ground_fire := FIRE_SCENE.instantiate() as FireEmitter
	ground_fire.name = "YardGroundFire"
	ground_fire.base_energy = 2.1
	ground_fire.light_range = 6.8
	ground_fire.fire_scale = 0.24
	ground_fire.cast_shadows = false
	ground_fire.position = ground_fire_pos + Vector3(0.0, 0.06, 0.0)
	ground_fire.visible = false
	ground_fire.set_process(false)
	root.add_child(ground_fire)
	ctrl._evening_fire = ground_fire
	ctrl._shader_warmup_nodes.append(ground_fire)

	# Cloth-wrapped flatbread passed under the east barbed wire by Nazdar
	var bread_holder := Node3D.new()
	bread_holder.name = "BorderBreadBundle"
	bread_holder.position = Vector3(14.75, 0.08, -17.5)
	bread_holder.rotation_degrees.y = -18.0
	root.add_child(bread_holder)
	var cloth := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.42, 0.09, 0.34)
	cloth.mesh = cm
	cloth.material_override = _make_mat("Mat_ClothBundle", "#DCD4C4", 0.95)
	bread_holder.add_child(cloth)
	var bread_inst := BREAD_SCENE.instantiate() as Node3D
	bread_inst.position = Vector3(0.0, 0.05, 0.0)
	bread_inst.scale = Vector3(0.75, 0.75, 0.75)
	bread_holder.add_child(bread_inst)
	bread_holder.visible = not GameState.got_border_bread
	ctrl._bread_bundle_node = bread_holder

	# Sparse dry-stone wall remnant & scrub trees framing the approach and outer village edge
	ctrl._place_prop(WALL_SCENE, Vector3(18.6, 0.0, -18.8), 78.0, Vector3(1.0, 0.95, 1.0))
	ctrl._place_prop(ROCK_SCENE, Vector3(-5.8, -0.15, 12.2), 18.0, Vector3(0.95, 0.65, 0.90))
	ctrl._place_prop(ROCK_SCENE, Vector3(6.2, -0.12, 11.4), -34.0, Vector3(1.05, 0.72, 0.92))
	ctrl._place_prop(ROCK_SCENE, Vector3(-6.4, -0.18, 5.2), 45.0, Vector3(0.78, 0.52, 0.72))
	ctrl._place_prop(ROCK_SCENE, Vector3(6.9, -0.18, 6.2), -22.0, Vector3(0.84, 0.58, 0.76))

	var oak_e: Node3D = ctrl._place_prop(OAK_SCENE, Vector3(25.5, -0.1, -13.0), -18.0, Vector3(1.05, 1.05, 1.05))
	ctrl._sway_nodes.append(oak_e)
	var oak_w: Node3D = ctrl._place_prop(OAK_SCENE, Vector3(-23.0, -0.1, -21.0), 42.0, Vector3(0.95, 0.95, 0.95))
	ctrl._sway_nodes.append(oak_w)
	var scrub1: Node3D = ctrl._place_prop(PISTACHIO_SCENE, Vector3(19.6, -0.05, -24.5), 14.0, Vector3(0.9, 0.9, 0.9))
	ctrl._sway_nodes.append(scrub1)


static func _build_backdrop_mountains(ctrl: Chapter4Controller) -> void:
	var mat: ShaderMaterial = MountainRange.default_material()
	# South: the high dry limestone wall they descended from (Derbend pass behind them).
	# Foot sits below y = 0 with a 36 m skirt so it never reaches over the z <= 28 playfield.
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(-190.0, -0.35, 72.0), Vector3(-65.0, -0.35, 66.0), Vector3(50.0, -0.35, 70.0),
		Vector3(190.0, -0.35, 78.0),
	]), {
		"seed": 4401, "material": mat, "ground_color": Color("#A2947E"), "name": "DerbendSouthWall", "shadows": false, "step": 5.0,
		"talus": Vector2(22.0, 10.0),
		"bands": [Vector3(24.0, 16.0, 8.0), Vector3(34.0, 18.0, 10.0), Vector3(22.0, 0.0, 0.0)],
		"crest": Vector2(32.0, 18.0), "taper": 0.0, "valley_floor": Vector2(34.0, 0.0),
		"block": 2.2, "fold": 16.0, "scatter_scale": 2.0,
	}))
	# North: lower, flatter distant hills opening into the plateau
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(220.0, -4.0, -210.0), Vector3(70.0, -4.0, -195.0), Vector3(-70.0, -4.0, -192.0),
		Vector3(-220.0, -4.0, -215.0),
	]), {
		"seed": 4402, "material": mat, "ground_color": Color("#A89A84"), "name": "BorderNorthHills", "shadows": false, "step": 6.0,
		"talus": Vector2(32.0, 10.0),
		"bands": [Vector3(16.0, 22.0, 6.0), Vector3(18.0, 18.0, 4.0)],
		"crest": Vector2(34.0, 12.0), "taper": 0.0, "valley_floor": Vector2(120.0, 0.0),
		"block": 2.5, "fold": 18.0, "scatter_scale": 2.2,
	}))
	# Low flanking dusty ridges east & west (skirts end outside x = +-42)
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(-115.0, -2.0, -140.0), Vector3(-110.0, -2.0, -35.0), Vector3(-102.0, -2.0, 60.0),
	]), {
		"seed": 4403, "material": mat, "ground_color": Color("#A2947E"), "name": "WestValleyRidge", "shadows": false, "step": 5.0,
		"talus": Vector2(22.0, 8.0),
		"bands": [Vector3(16.0, 14.0, 6.0), Vector3(18.0, 0.0, 0.0)],
		"crest": Vector2(26.0, 12.0), "taper": Vector2(24.0, 24.0), "valley_floor": Vector2(58.0, 0.0),
		"block": 1.8, "fold": 12.0, "scatter_scale": 1.6,
	}))
	ctrl.env_root.add_child(MountainRange.build(PackedVector3Array([
		Vector3(102.0, -2.0, 60.0), Vector3(114.0, -2.0, -35.0), Vector3(118.0, -2.0, -140.0),
	]), {
		"seed": 4404, "material": mat, "ground_color": Color("#A2947E"), "name": "EastValleyRidge", "shadows": false, "step": 5.0,
		"talus": Vector2(22.0, 8.0),
		"bands": [Vector3(16.0, 14.0, 6.0), Vector3(18.0, 0.0, 0.0)],
		"crest": Vector2(26.0, 12.0), "taper": Vector2(24.0, 24.0), "valley_floor": Vector2(58.0, 0.0),
		"block": 1.8, "fold": 12.0, "scatter_scale": 1.6,
	}))


static func _build_distant_border_village(ctrl: Chapter4Controller) -> void:
	# Quiet distant stone-and-mud farm houses outside the east wire (where Nazdar walks from).
	var root := Node3D.new()
	root.name = "DistantBorderVillage"
	ctrl.env_root.add_child(root)
	var specs: Array[Dictionary] = [
		{"sc": HOUSE_HUT,  "pos": Vector3(31.0, 0.0, -15.0), "rot": -78.0, "s": 0.85},
		{"sc": HOUSE_MAIN, "pos": Vector3(36.5, 0.0, -22.5), "rot": -62.0, "s": 0.88},
		{"sc": HOUSE_HUT,  "pos": Vector3(33.5, 0.0, -28.0), "rot": -92.0, "s": 0.82},
	]
	for sp in specs:
		var inst := (sp["sc"] as PackedScene).instantiate() as Node3D
		inst.position = sp["pos"]
		inst.rotation_degrees.y = float(sp["rot"])
		var s: float = float(sp["s"])
		inst.scale = Vector3(s, s, s)
		root.add_child(inst)


static func _build_dust_particles(ctrl: Chapter4Controller) -> void:
	# Fine drifting dry-dust specks across the valley floor (no large dithered quads).
	var dust := GPUParticles3D.new()
	dust.name = "BorderDustMotes"
	dust.position = Vector3(0.0, 1.35, -18.0)
	dust.amount = 90
	dust.lifetime = 5.5
	dust.preprocess = 3.0
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dp := ParticleProcessMaterial.new()
	dp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dp.emission_box_extents = Vector3(18.0, 1.1, 28.0)
	dp.direction = Vector3(0.95, -0.05, 0.16)
	dp.spread = 12.0
	dp.initial_velocity_min = 1.6
	dp.initial_velocity_max = 3.2
	dp.gravity = Vector3(0.0, -0.06, 0.0)
	dp.scale_min = 0.04
	dp.scale_max = 0.08
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.85, 0.45, 0.45)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#C9BC9F", 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	dust.process_material = dp
	dust.draw_pass_1 = mesh
	ctrl.env_root.add_child(dust)
