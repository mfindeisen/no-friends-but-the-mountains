@tool
extends Node3D
class_name Mizgeft

## The village mizgeft as a rural Kurdish mountain mosque of the 1980s: no dome and
## no minaret, just a plain flat-roofed prayer hall of rough cement plaster over a
## limestone rubble plinth (one corner where the plaster has come away shows the
## cinder blocks beneath), a timber porch on four posts across the front, a mihrab
## bulge on the qibla wall behind, a stone ablution trough with a tap fed from a
## black roof tank, and a short steel pipe at a roof corner carrying two weathered
## horn loudspeakers for the call to prayer.
##
## Built from VillageKit pieces into one mesh (a handful of draw calls) with box
## colliders. Origin: ground at the middle of the hall's footprint; the entrance and
## porch face -Z, like the houses. Turn it so -Z looks at the lane.

const HALL_W: float = 9.0
const HALL_D: float = 6.4
const HALL_H: float = 3.7
const PORCH_D: float = 2.3
const PLINTH: float = 0.6

@export var build_seed: int = 1988


func _ready() -> void:
	if get_child_count() == 0:
		build()


func build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = build_seed
	var g := VillageKit.Geo.new()
	var w: float = HALL_W
	var d: float = HALL_D
	var h: float = HALL_H
	var t := func(p: Vector3, yaw: float = 0.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), p)

	# Foundation, rubble plinth and the plastered hall.
	g.box("lime_dark", t.call(Vector3(0, (PLINTH - 1.6) * 0.5, 0)), Vector3(w + 0.12, PLINTH + 1.6, d + 0.12), [3])
	VillageKit._rubble_faces(g, rng, w + 0.12, d + 0.12, 0.0, PLINTH, ["left", "right", "back"])
	g.box("cement_plaster", t.call(Vector3(0, PLINTH + (h - PLINTH) * 0.5, 0)), Vector3(w, h - PLINTH, d), [3])
	# Fallen plaster on the west wall: the cement blocks show through.
	VillageKit._block_face(g, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-w * 0.5 - 0.005, 1.4, 1.2)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0)), 1.6, 1.0, rng)

	# Flat roof with a parapet.
	g.box("roof", t.call(Vector3(0, h + 0.12, 0)), Vector3(w + 0.2, 0.24, d + 0.2), [])
	var par_h: float = 0.42
	var ow: float = w + 0.2
	var od: float = d + 0.2
	for spec in [
		[Vector3(-ow * 0.5, h + 0.24, -od * 0.5), Vector3(ow, par_h, 0.2)],
		[Vector3(-ow * 0.5, h + 0.24, od * 0.5 - 0.2), Vector3(ow, par_h, 0.2)],
		[Vector3(-ow * 0.5, h + 0.24, -od * 0.5 + 0.2), Vector3(0.2, par_h, od - 0.4)],
		[Vector3(ow * 0.5 - 0.2, h + 0.24, -od * 0.5 + 0.2), Vector3(0.2, par_h, od - 0.4)],
	]:
		g.box_at("cement_plaster", Transform3D.IDENTITY, spec[0], spec[1])
	VillageKit._dar_beams(g, w + 0.2, d + 0.2, h - 0.04, false)

	# Front: double door and four windows, faded green woodwork.
	var fz: float = -d * 0.5
	g.box("shutter_green", t.call(Vector3(0, PLINTH + 1.05, fz - 0.06)), Vector3(1.45, 2.1, 0.06), [3])
	g.box("dar", t.call(Vector3(0, PLINTH + 1.05, fz - 0.1)), Vector3(0.05, 2.1, 0.03), [3])
	g.box("dar", t.call(Vector3(0, PLINTH + 2.2, fz - 0.1)), Vector3(1.8, 0.16, 0.2), [])
	for wx in [-3.3, -1.85, 1.85, 3.3]:
		VillageKit._window(g, wx, PLINTH + 0.75, d, "", 0.7, 1.0)
		g.box("shutter_green", t.call(Vector3(wx, PLINTH + 1.25, fz - 0.05)), Vector3(0.06, 1.0, 0.03), [3])
	for side in [-1.0, 1.0]:
		for wz in [-1.3, 1.3]:
			VillageKit._side_window(g, side, wz, PLINTH + 1.0, w)

	# Porch: stone platform, two steps, four timber posts and a flat timber-and-clay roof.
	var pz: float = fz - PORCH_D * 0.5
	g.box("lime_warm", t.call(Vector3(0, 0.18 - 0.5, pz)), Vector3(w - 0.3, 1.36, PORCH_D), [3])
	VillageKit._rubble_faces(g, rng, w - 0.3, PORCH_D, -0.1, 0.36, ["front"])
	g.box("lime_chalk", t.call(Vector3(0, 0.12, fz - PORCH_D - 0.25)), Vector3(1.9, 0.24, 0.5), [3])
	g.box("lime_chalk", t.call(Vector3(0, 0.06, fz - PORCH_D - 0.6)), Vector3(1.6, 0.12, 0.35), [3])
	var post_h: float = 2.55
	for px in [-w * 0.5 + 0.45, -1.4, 1.4, w * 0.5 - 0.45]:
		g.box("dar", t.call(Vector3(px, 0.36 + post_h * 0.5, fz - PORCH_D + 0.2)), Vector3(0.17, post_h, 0.17), [3])
		g.box("dar", t.call(Vector3(px, 0.36 + post_h - 0.08, fz - PORCH_D + 0.2)), Vector3(0.42, 0.12, 0.26), [])
	g.box("dar", t.call(Vector3(0, 0.36 + post_h + 0.06, fz - PORCH_D + 0.2)), Vector3(w - 0.4, 0.16, 0.2), [])
	var pr_y: float = 0.36 + post_h + 0.14
	g.box("roof", Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(0, pr_y + 0.1, fz - PORCH_D * 0.5 + 0.05)), Vector3(w - 0.1, 0.16, PORCH_D + 0.3), [])
	for i in range(13):
		var bx: float = -w * 0.5 + 0.35 + (w - 0.7) * float(i) / 12.0
		g.box("dar", t.call(Vector3(bx, pr_y - 0.02, fz - PORCH_D * 0.5)), Vector3(0.11, 0.11, PORCH_D + 0.55), [])
	# A plain bench against the wall under the porch.
	g.box("wood_weathered", t.call(Vector3(-2.6, 0.36 + 0.42, fz - 0.32)), Vector3(1.9, 0.08, 0.4), [])
	for bx in [-3.4, -1.8]:
		g.box("wood_weathered", t.call(Vector3(bx, 0.36 + 0.2, fz - 0.32)), Vector3(0.08, 0.4, 0.34), [3])

	# Mihrab bulge on the qibla wall behind.
	g.box("cement_plaster", t.call(Vector3(0.6, PLINTH * 0.5 + (h - 0.6) * 0.5 - 0.2, d * 0.5 + 0.3)), Vector3(1.7, h - 0.2, 0.6), [3])
	g.box("roof", t.call(Vector3(0.6, h - 0.32, d * 0.5 + 0.34)), Vector3(1.9, 0.14, 0.78), [])

	# Ablution trough and tap on the west side, fed from a black tank on the roof.
	var ax: float = -w * 0.5 - 0.75
	var az: float = -1.4
	g.box("lime_chalk", t.call(Vector3(ax, 0.25, az)), Vector3(0.62, 0.5, 1.7), [3])
	g.box("window", t.call(Vector3(ax, 0.505, az)), Vector3(0.42, 0.01, 1.5), [3])
	g.cylinder("steel", t.call(Vector3(-w * 0.5 - 0.08, 0.0, az)), 0.03, 0.03, h + 0.4, 5, false)
	g.box("steel", t.call(Vector3(-w * 0.5 - 0.3, 0.95, az)), Vector3(0.48, 0.04, 0.04), [])
	g.box("steel", t.call(Vector3(-w * 0.5 - 0.52, 0.89, az)), Vector3(0.05, 0.1, 0.05), [])
	g.box("dar", t.call(Vector3(-w * 0.5 - 0.48, 0.99, az)), Vector3(0.05, 0.05, 0.12), [])
	for sz in [-0.7, 0.0, 0.7]:
		g.box("lime_warm", t.call(Vector3(ax - 0.65, 0.16, az + sz)), Vector3(0.36, 0.32, 0.36), [3])
	VillageKit._water_tank(g, t.call(Vector3(-w * 0.5 + 1.0, h + 0.24, 0.8)))

	# Loudspeaker mast at the front-east roof corner.
	var mx: float = w * 0.5 - 0.35
	var mz: float = -d * 0.5 + 0.35
	var my: float = h + 0.24
	g.cylinder("steel", t.call(Vector3(mx, my, mz)), 0.05, 0.04, 2.3, 6)
	g.box("steel", t.call(Vector3(mx, my + 0.25, mz)), Vector3(0.36, 0.05, 0.05), [])
	for horn in [[-35.0, my + 2.05], [140.0, my + 1.75]]:
		var yaw: float = deg_to_rad(horn[0])
		# Horn points along its local -Y after the pitch below: aim it out and slightly down.
		var hb := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI * 0.5 - 0.18)
		var hxf := Transform3D(hb, Vector3(mx, horn[1], mz))
		g.box("speaker", hxf * Transform3D(Basis.IDENTITY, Vector3(0, -0.06, 0)), Vector3(0.16, 0.14, 0.16), [])
		g.cylinder("speaker", hxf * Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), 0.06, 0.27, 0.5, 8, false)
		g.box("steel", Transform3D(Basis(Vector3.UP, yaw), Vector3(mx, horn[1] - 0.02, mz)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.08)), Vector3(0.05, 0.05, 0.18), [])
	# Speaker cable hanging down the mast to the roof.
	g.box("wire", t.call(Vector3(mx + 0.07, my + 1.0, mz)), Vector3(0.02, 2.0, 0.02), [])

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = g.commit()
	add_child(mi)
	var sb := StaticBody3D.new()
	sb.name = "Collider"
	sb.collision_layer = CollisionLayers.OBSTACLE
	sb.collision_mask = CollisionLayers.NONE
	for b in [
		[Vector3(0, h * 0.5, 0.15), Vector3(w + 0.2, h + 0.4, d + 0.9)],
		[Vector3(0, 1.4, fz - PORCH_D * 0.5), Vector3(w - 0.2, 2.8, PORCH_D)],
		[Vector3(ax - 0.2, 0.4, az), Vector3(1.2, 0.8, 1.8)],
	]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = b[1]
		cs.shape = box
		cs.position = b[0]
		sb.add_child(cs)
	add_child(sb)
