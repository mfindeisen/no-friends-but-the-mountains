extends RefCounted
class_name PrologueCollapse

## Alley collapse sequence for the Prologue: Mam Rostem's burning hut caves in behind
## Avîn, shedding charred roof beams and masonry across the lane and kindling embers.


static func close_the_way_back(ctrl: PrologueController, animate: bool) -> void:
	if ctrl._way_back_closed:
		return
	ctrl._way_back_closed = true
	if GameState.prologue_choice == "":
		GameState.set_prologue_choice("nothing")
	if ctrl._doorstep_zone != null:
		ctrl._doorstep_zone.available = false
	var z: float = PrologueController.COLLAPSE_Z
	# The lane bends here: everything below is laid out across it, cx metres east of x = 0.
	var cx: float = PrologueController.path_x(z)
	var root := Node3D.new()
	root.name = "AlleyCollapse"
	ctrl.env_root.add_child(root)

	var wood := StandardMaterial3D.new()
	wood.resource_name = "Mat_BeamCharredWood"
	wood.albedo_color = Color("#3A2A21")
	wood.emission_enabled = true
	wood.emission = Color("#8A2E0A")
	wood.emission_energy_multiplier = 0.55

	# Origin on the collapsing roofline of the burning hut right beside the alley.
	var hut: Node3D = ctrl._burning_houses.get("mid_hut") as Node3D
	var roof_origin: Vector3 = Vector3(4.8 + cx, PrologueController.slope_y(-9.6) + 3.1, -9.4)
	if hut != null:
		roof_origin = hut.global_position + Vector3(-1.8, 2.75, 1.4)

	# Three charred roof beams that fall from the hut's roofline across the lane.
	var beam_specs: Array[Dictionary] = [
		{
			"len": 5.8, "rad": 0.16,
			"start_pos": roof_origin + Vector3(0.2, 0.35, -0.3),
			"start_rot": Vector3(8.0, 26.0, 32.0),
			"end_pos": ctrl._flee_point(-1.4 + cx, z - 0.15) + Vector3(0.0, 0.20, 0.0),
			"end_rot": Vector3(0.0, 9.0, 3.0),
			"delay": 0.06, "dur": 0.56,
		},
		{
			"len": 4.2, "rad": 0.13,
			"start_pos": roof_origin + Vector3(0.5, 0.15, 0.4),
			"start_rot": Vector3(-12.0, -34.0, 22.0),
			"end_pos": ctrl._flee_point(2.4 + cx, z + 0.35) + Vector3(0.0, 0.20, 0.0),
			"end_rot": Vector3(0.0, -12.0, 4.0),
			"delay": 0.14, "dur": 0.50,
		},
		{
			"len": 2.4, "rad": 0.11,
			"start_pos": roof_origin + Vector3(-0.1, 0.45, 0.1),
			"start_rot": Vector3(16.0, 58.0, -24.0),
			"end_pos": ctrl._flee_point(-1.6 + cx, z + 0.75) + Vector3(0.0, 0.12, 0.0),
			"end_rot": Vector3(0.0, 38.0, 2.0),
			"delay": 0.22, "dur": 0.54,
		},
	]
	var falling_beams: Array[Dictionary] = []
	for spec in beam_specs:
		var b: Node3D = beam(float(spec["len"]), float(spec["rad"]), wood, Vector3.ZERO, Vector3.ZERO)
		b.position = spec["end_pos"] as Vector3
		b.rotation_degrees = spec["end_rot"] as Vector3
		root.add_child(b)
		var entry: Dictionary = spec.duplicate()
		entry["node"] = b
		falling_beams.append(entry)

	# Masonry rubble that rains down with the beams.
	var rubble_mat := StandardMaterial3D.new()
	rubble_mat.vertex_color_use_as_albedo = true
	rubble_mat.roughness = 0.95
	OrganicFX.apply_ground_detail(rubble_mat, 0.05)
	var tones: Array[Color] = [Color("#6B5546"), Color("#4A3B32"), Color("#2E2622")]
	var rubble_mats: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 880811
	var falling_chips: Array[Dictionary] = []
	for _i in range(22):
		var rx: float = cx + rng.randf_range(-4.4, 4.2)
		var rz: float = z + rng.randf_range(-0.6, 0.9)
		var chip := MeshInstance3D.new()
		var sz: float = rng.randf_range(0.16, 0.42)
		chip.mesh = OrganicFX.flagstone_mesh(rng, Vector2(sz, sz * rng.randf_range(0.7, 1.1)), sz * rng.randf_range(0.45, 0.8))
		chip.material_override = PrologueSetBuilder.tinted_rubble(rubble_mats, rubble_mat, tones[rng.randi() % tones.size()])
		var end_pos: Vector3 = ctrl._flee_point(rx, rz) + Vector3(0.0, sz * 0.18, 0.0)
		var end_rot := Vector3(rng.randf_range(-24.0, 24.0), rng.randf_range(0.0, 360.0), rng.randf_range(-24.0, 24.0))
		chip.position = end_pos
		chip.rotation_degrees = end_rot
		root.add_child(chip)
		falling_chips.append({
			"node": chip,
			"start_pos": roof_origin + Vector3(rng.randf_range(-0.8, 0.9), rng.randf_range(-0.2, 0.6), rng.randf_range(-0.9, 0.8)),
			"end_pos": end_pos,
			"end_rot": end_rot,
			"delay": rng.randf_range(0.02, 0.28),
			"dur": rng.randf_range(0.42, 0.62),
		})

	var fires: Array[FireEmitter] = []
	for fx: float in [-2.7, 0.3, 3.0]:
		var f := PrologueController.FIRE_SCENE.instantiate() as FireEmitter
		f.position = ctrl._flee_point(fx + cx, z + 0.2) + Vector3(0.0, 0.15, 0.0)
		f.base_energy = 3.2
		f.light_range = 8.0
		f.fire_scale = 0.55
		root.add_child(f)
		fires.append(f)

	# Across the whole lane, wall to wall.
	var sb := StaticBody3D.new()
	sb.collision_layer = CollisionLayers.OBSTACLE
	sb.collision_mask = CollisionLayers.NONE
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12.5, 2.4, 1.6)
	cs.shape = box
	cs.position = Vector3(cx, PrologueController.slope_y(z) + 1.2, z + 0.1)
	cs.rotation_degrees.y = PrologueController.path_heading_deg(z)
	sb.add_child(cs)
	root.add_child(sb)
	WorldStyle.stylize(root)

	# Anyone still below the beam turns off between the houses instead.
	for v in ctrl.villagers_root.get_children():
		if v is FleeingVillager and (v as Node3D).global_position.z > z - 0.8:
			var at: Vector3 = (v as Node3D).global_position
			var side: float = -1.0 if at.x < cx else 1.0
			(v as FleeingVillager).waypoints = PackedVector3Array([ctrl._flee_point(cx + side * 5.4, at.z + 1.2)])
			v.set("_wp_index", 0)

	if not animate:
		if hut != null:
			hut.position.y -= 0.30
			hut.rotation_degrees.z += 7.0
			hut.rotation_degrees.x += 2.5
		return

	# Dust burst on roof collapse & alley impact.
	var dust := GPUParticles3D.new()
	dust.name = "AlleyCollapseDust"
	dust.amount = 34
	dust.lifetime = 2.8
	dust.one_shot = true
	dust.explosiveness = 0.88
	dust.emitting = false
	dust.position = Vector3(0.8 + cx, PrologueController.slope_y(z) + 0.5, z)
	var dproc := ParticleProcessMaterial.new()
	dproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dproc.emission_box_extents = Vector3(3.6, 0.35, 0.9)
	dproc.direction = Vector3(-0.35, 1.0, 0.15).normalized()
	dproc.spread = 52.0
	dproc.initial_velocity_min = 1.4
	dproc.initial_velocity_max = 3.2
	dproc.gravity = Vector3(-0.2, -0.45, 0.1)
	dproc.scale_min = 0.8
	dproc.scale_max = 1.8
	dproc.scale_curve = OrganicFX.billow_curve()
	var dgrad := Gradient.new()
	dgrad.offsets = PackedFloat32Array([0.0, 0.25, 0.72, 1.0])
	dgrad.colors = PackedColorArray([
		Color(0.58, 0.50, 0.42, 0.0),
		Color(0.55, 0.46, 0.38, 0.65),
		Color(0.32, 0.28, 0.25, 0.35),
		Color(0.22, 0.20, 0.19, 0.0),
	])
	var dgtex := GradientTexture1D.new()
	dgtex.gradient = dgrad
	dproc.color_ramp = dgtex
	dust.process_material = dproc
	dust.draw_pass_1 = OrganicFX.soft_puff_mesh(1.5)
	root.add_child(dust)

	# Hide fires until impact and stage beams/rubble up on the collapsing hut roofline.
	for f in fires:
		f.visible = false
		f.scale = Vector3.ONE * 0.05
	for entry in falling_beams:
		var bn: Node3D = entry["node"]
		bn.position = entry["start_pos"] as Vector3
		bn.rotation_degrees = entry["start_rot"] as Vector3
	for c in falling_chips:
		var cn: Node3D = c["node"]
		cn.position = c["start_pos"] as Vector3
		cn.visible = false

	# Phase 1: Hut shudders & partially collapses toward the lane, shedding beams & stone.
	AudioManager.play_foley("wood")
	var tw := ctrl.create_tween().set_parallel(true)
	if hut != null:
		tw.tween_property(hut, "position:y", hut.position.y - 0.30, 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(hut, "rotation_degrees:z", hut.rotation_degrees.z + 7.0, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(hut, "rotation_degrees:x", hut.rotation_degrees.x + 2.5, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	for entry in falling_beams:
		var bn: Node3D = entry["node"]
		var end_p: Vector3 = entry["end_pos"] as Vector3
		var end_r: Vector3 = entry["end_rot"] as Vector3
		var dly: float = float(entry["delay"])
		var dur: float = float(entry["dur"])
		tw.tween_property(bn, "position:x", end_p.x, dur).set_delay(dly).set_trans(Tween.TRANS_LINEAR)
		tw.tween_property(bn, "position:z", end_p.z, dur).set_delay(dly).set_trans(Tween.TRANS_LINEAR)
		tw.tween_property(bn, "position:y", end_p.y, dur).set_delay(dly).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(bn, "rotation_degrees", end_r, dur).set_delay(dly).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	for c in falling_chips:
		var cn: Node3D = c["node"]
		var end_p: Vector3 = c["end_pos"] as Vector3
		var end_r: Vector3 = c["end_rot"] as Vector3
		var dly: float = float(c["delay"])
		var dur: float = float(c["dur"])
		tw.tween_callback(func() -> void: cn.visible = true).set_delay(dly)
		tw.tween_property(cn, "position:x", end_p.x, dur).set_delay(dly).set_trans(Tween.TRANS_LINEAR)
		tw.tween_property(cn, "position:z", end_p.z, dur).set_delay(dly).set_trans(Tween.TRANS_LINEAR)
		tw.tween_property(cn, "position:y", end_p.y, dur).set_delay(dly).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(cn, "rotation_degrees", end_r, dur).set_delay(dly)

	await tw.finished

	# Phase 2: Impact — dust cloud, camera jolt, and embers flaring up across the fallen timber.
	dust.emitting = true
	AudioManager.play_foley("wood")
	AudioManager.play_foley("fire")
	ctrl.camera_rig.shake(0.22, 0.60)
	var ftw := ctrl.create_tween().set_parallel(true)
	for f in fires:
		f.visible = true
		ftw.tween_property(f, "scale", Vector3.ONE, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not await ctrl._wait_sec(0.55):
		return


## A charred roof beam: `length` along its local X, centred at `pos`.
static func beam(length: float, radius: float, mat: Material, pos: Vector3, rot_deg: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = rot_deg
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.08
	cyl.height = length
	cyl.radial_segments = 7
	cyl.rings = 1
	mi.mesh = cyl
	mi.material_override = null
	mi.set_surface_override_material(0, mat)
	mi.rotation_degrees.z = 90.0
	holder.add_child(mi)
	return holder
