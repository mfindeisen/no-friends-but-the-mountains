extends RefCounted
class_name VillageKit

## Low-poly 1988 village kit, built in code so the set can be iterated without a Blender
## export: single-storey stone-and-mud houses, axur stables, cinder-block annexes, çînko
## (corrugated tin) awnings, rooftop water tanks, plastic jerrycans, dry-stone wall runs,
## a leaning utility pole with sagging wires and an abandoned pickup.
##
## Every piece is merged into one ArrayMesh with one surface per material, so a whole
## house costs a handful of draw calls. The materials are shared and named after
## WorldStyle's kinds (limestone / plaster / timber ...), so the pixel-art surfaces, the
## house cut-away and the voxel look pick them up like the Blender models'. Metal and
## plastic stay plain StandardMaterial3D (their names hold "iron" / no kind key).
##
## Conventions: +Y up, origin on the ground at the middle of the footprint, front (door)
## toward -Z, like the house models. The foundation runs 1.6 m below the origin so a
## house can stand on a slope (place it at the lowest ground under its footprint).

## name, colour, roughness, metallic
const MAT_SPECS: Dictionary = {
	"lime_chalk": ["Mat_LimestoneChalk", "#D8CFC0", 0.96, 0.0],
	"lime_warm": ["Mat_LimestoneWarm", "#C9BBA5", 0.96, 0.0],
	"lime_buff": ["Mat_LimestoneBuff", "#C2B094", 0.96, 0.0],
	"lime_dark": ["Mat_LimestoneDark", "#9A8E7D", 0.97, 0.0],
	"plaster_buff": ["Mat_MudPlasterBuff", "#C8B496", 0.97, 0.0],
	"plaster_tan": ["Mat_MudPlasterTan", "#BDA482", 0.97, 0.0],
	"plaster_ochre": ["Mat_MudPlasterOchre", "#B2946E", 0.97, 0.0],
	"cement_plaster": ["Mat_CementPlasterRough", "#B3ADA2", 0.96, 0.0],
	"roof": ["Mat_EarthenRoof", "#A8957A", 0.98, 0.0],
	"roof_edge": ["Mat_EarthenRoofEdge", "#9C886C", 0.98, 0.0],
	"dar": ["Mat_DarOakTimber", "#48382A", 0.94, 0.0],
	"wood_weathered": ["Mat_WeatheredWood", "#6A5847", 0.94, 0.0],
	"shutter": ["Mat_ShutterTurquoise", "#557478", 0.93, 0.0],
	"shutter_green": ["Mat_ShutterGreenFaded", "#56705A", 0.93, 0.0],
	"window": ["Mat_WindowDark", "#181513", 0.98, 0.0],
	"block_a": ["Mat_CinderBlockStoneA", "#8F8D87", 0.97, 0.0],
	"block_b": ["Mat_CinderBlockStoneB", "#9B9890", 0.97, 0.0],
	"mortar": ["Mat_CinderMortarStone", "#6E6B66", 0.98, 0.0],
	"tin": ["Mat_CorrugatedIron", "#7A7770", 0.80, 0.35],
	"tin_rust": ["Mat_CorrugatedIronRust", "#7A5A44", 0.88, 0.25],
	"tank": ["Mat_WaterTankIron", "#242322", 0.70, 0.30],
	"steel": ["Mat_AngleIronGrey", "#4A4845", 0.75, 0.45],
	"wire": ["Mat_WireIron", "#1C1B1A", 0.85, 0.3],
	"porcelain": ["Mat_InsulatorPorcelain", "#CFCBC2", 0.6, 0.0],
	"can_blue": ["Mat_JerrycanPlasticBlue", "#2F5A86", 0.72, 0.0],
	"can_yellow": ["Mat_JerrycanPlasticYellow", "#C6A12E", 0.72, 0.0],
	"paint": ["Mat_TruckPaintFaded", "#6E8189", 0.85, 0.1],
	"rust": ["Mat_RustIron", "#6B4A35", 0.92, 0.2],
	"tire": ["Mat_TireRubber", "#1E1C1B", 0.95, 0.0],
	"chrome": ["Mat_BumperIronDull", "#8A8780", 0.6, 0.5],
	"speaker": ["Mat_HornSpeakerIron", "#7C8274", 0.8, 0.35],
	"brush": ["Mat_BrushwoodTimber", "#5A4A38", 0.97, 0.0],
	"strata_cream": ["Mat_StrataLimestoneCream", "#D3C4A6", 0.97, 0.0],
	"strata_sand": ["Mat_StrataLimestoneSand", "#C1A98A", 0.97, 0.0],
	"strata_grey": ["Mat_StrataLimestoneWarmGrey", "#A9A091", 0.97, 0.0],
	"strata_ochre": ["Mat_StrataLimestoneOchre", "#B0946C", 0.97, 0.0],
	"strata_bench": ["Mat_StrataLimestoneBench", "#B9AC93", 0.98, 0.0],
	"grave_earth": ["Mat_GraveEarthDry", "#8A7861", 0.98, 0.0],
	"path_earth": ["Mat_TroddenEarthPath", "#9A8C75", 0.98, 0.0],
	"concrete": ["Mat_ConcreteCastStone", "#A8A398", 0.95, 0.0],
	"concrete_dark": ["Mat_ConcreteCastStoneStained", "#8C887E", 0.96, 0.0],
	"grave_earth_fresh": ["Mat_GraveEarthFresh", "#6B5A46", 0.98, 0.0],
}
const PLASTERS: Array[String] = ["plaster_tan", "plaster_ochre", "plaster_buff"]
const STONE_TONES: Array[String] = ["lime_chalk", "lime_warm", "lime_buff", "lime_dark"]

static var _mats: Dictionary = {}


static func mat(key: String) -> StandardMaterial3D:
	if not _mats.has(key):
		var spec: Array = MAT_SPECS[key]
		var m := StandardMaterial3D.new()
		m.resource_name = spec[0]
		m.albedo_color = Color(spec[1])
		m.roughness = spec[2]
		m.metallic = spec[3]
		_mats[key] = m
	return _mats[key]


# ------------------------------------------------------------------------ geometry

## Collects flat-shaded triangles per material and turns them into one ArrayMesh.
class Geo:
	var _verts: Dictionary = {} # mat key -> Array[Vector3]
	var _norms: Dictionary = {}

	func tri(key: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
		if not _verts.has(key):
			_verts[key] = []
			_norms[key] = []
		# Godot's front faces wind clockwise seen from outside: cross(b - a, c - a) points in.
		if (b - a).cross(c - a).dot(n) > 0.0:
			var t: Vector3 = b
			b = c
			c = t
		var v: Array = _verts[key]
		var nn: Array = _norms[key]
		v.append(a)
		v.append(b)
		v.append(c)
		nn.append(n)
		nn.append(n)
		nn.append(n)

	## Corners in order around the quad.
	func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		tri(key, a, b, c, n)
		tri(key, a, c, d, n)

	## Box of `size` centred on xf.origin (xf: rotation + translation only).
	## skip: face indices to leave out (0 +X, 1 -X, 2 +Y, 3 -Y, 4 +Z, 5 -Z).
	func box(key: String, xf: Transform3D, size: Vector3, skip: Array = [3]) -> void:
		var h: Vector3 = size * 0.5
		var c: Array[Vector3] = [
			Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
			Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z),
		]
		var faces: Array = [
			[1, 5, 6, 2, Vector3.RIGHT], [4, 0, 3, 7, Vector3.LEFT], [3, 2, 6, 7, Vector3.UP],
			[0, 4, 5, 1, Vector3.DOWN], [5, 4, 7, 6, Vector3.BACK], [0, 1, 2, 3, Vector3.FORWARD],
		]
		for i in range(6):
			if skip.has(i):
				continue
			var f: Array = faces[i]
			quad(key, xf * c[f[0]], xf * c[f[1]], xf * c[f[2]], xf * c[f[3]], (xf.basis * (f[4] as Vector3)).normalized())

	## Axis-aligned box from its minimum corner (local to xf).
	func box_at(key: String, xf: Transform3D, lo: Vector3, size: Vector3, skip: Array = [3]) -> void:
		box(key, xf * Transform3D(Basis.IDENTITY, lo + size * 0.5), size, skip)

	## Cylinder / cone along local +Y from xf.origin.
	func cylinder(key: String, xf: Transform3D, r0: float, r1: float, h: float, segs: int = 8, caps: bool = true) -> void:
		for i in range(segs):
			var a0: float = TAU * float(i) / float(segs)
			var a1: float = TAU * float(i + 1) / float(segs)
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var am: float = (a0 + a1) * 0.5
			var n: Vector3 = (xf.basis * Vector3(cos(am), (r0 - r1) / maxf(h, 0.001), sin(am))).normalized()
			quad(key, xf * (d0 * r0), xf * (d1 * r0), xf * (d1 * r1 + Vector3(0, h, 0)), xf * (d0 * r1 + Vector3(0, h, 0)), n)
			if caps:
				if r1 > 0.001:
					tri(key, xf * Vector3(0, h, 0), xf * (d0 * r1 + Vector3(0, h, 0)), xf * (d1 * r1 + Vector3(0, h, 0)), (xf.basis * Vector3.UP).normalized())
				tri(key, xf.origin, xf * (d1 * r0), xf * (d0 * r0), (xf.basis * Vector3.DOWN).normalized())

	## Corrugated sheet in local XZ (ridges run along Z), both sides, centred on xf.origin.
	func corrugated(key: String, xf: Transform3D, width: float, length: float, pitch: float = 0.16, depth: float = 0.035) -> void:
		var n_seg: int = maxi(2, int(round(width / (pitch * 0.5))))
		var hz: float = length * 0.5
		for i in range(n_seg):
			var x0: float = -width * 0.5 + width * float(i) / float(n_seg)
			var x1: float = -width * 0.5 + width * float(i + 1) / float(n_seg)
			var y0: float = depth if i % 2 == 0 else 0.0
			var y1: float = 0.0 if i % 2 == 0 else depth
			var a := Vector3(x0, y0, -hz)
			var b := Vector3(x1, y1, -hz)
			var c := Vector3(x1, y1, hz)
			var d := Vector3(x0, y0, hz)
			var up: Vector3 = Vector3(-(y1 - y0), x1 - x0, 0.0).normalized()
			var n: Vector3 = (xf.basis * up).normalized()
			quad(key, xf * a, xf * b, xf * c, xf * d, n)
			quad(key, xf * a, xf * b, xf * c, xf * d, -n)

	## Polygon (XZ, either winding) extruded from y0 to y1 under xf: top face and walls.
	func prism(key: String, xf: Transform3D, poly: PackedVector2Array, y0: float, y1: float, top_key: String = "") -> void:
		var tk: String = key if top_key == "" else top_key
		var idx: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
		var up: Vector3 = (xf.basis * Vector3.UP).normalized()
		for i in range(0, idx.size(), 3):
			var a: Vector2 = poly[idx[i]]
			var b: Vector2 = poly[idx[i + 1]]
			var c: Vector2 = poly[idx[i + 2]]
			tri(tk, xf * Vector3(a.x, y1, a.y), xf * Vector3(b.x, y1, b.y), xf * Vector3(c.x, y1, c.y), up)
		var area: float = 0.0
		for i in range(poly.size()):
			var p: Vector2 = poly[i]
			var q: Vector2 = poly[(i + 1) % poly.size()]
			area += p.x * q.y - q.x * p.y
		var sgn: float = 1.0 if area > 0.0 else -1.0
		for i in range(poly.size()):
			var p: Vector2 = poly[i]
			var q: Vector2 = poly[(i + 1) % poly.size()]
			var e: Vector2 = q - p
			# Outward normal of a CCW (x right, z down) polygon edge.
			var out2 := Vector2(e.y, -e.x).normalized() * sgn
			var n: Vector3 = (xf.basis * Vector3(out2.x, 0.0, out2.y)).normalized()
			quad(key, xf * Vector3(p.x, y0, p.y), xf * Vector3(q.x, y0, q.y), xf * Vector3(q.x, y1, q.y), xf * Vector3(p.x, y1, p.y), n)

	func is_empty() -> bool:
		return _verts.is_empty()

	func commit() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		for key in _verts:
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = PackedVector3Array(_verts[key])
			arr[Mesh.ARRAY_NORMAL] = PackedVector3Array(_norms[key])
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(mesh.get_surface_count() - 1, VillageKit.mat(key))
		return mesh


static func _t(origin: Vector3, yaw_deg: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), origin)


## Wraps a Geo into a node with an optional set of box colliders ([centre, size, yaw_deg]).
static func _finish(g: Geo, node_name: String, boxes: Array = [], shadows: bool = true) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = g.commit()
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	if not boxes.is_empty():
		var sb := StaticBody3D.new()
		sb.name = "Collider"
		sb.collision_layer = CollisionLayers.OBSTACLE
		sb.collision_mask = CollisionLayers.NONE
		for b in boxes:
			var cs := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = b[1]
			cs.shape = shape
			cs.position = b[0]
			cs.rotation_degrees.y = b[2] if b.size() > 2 else 0.0
			sb.add_child(cs)
		root.add_child(sb)
	return root


# ------------------------------------------------------------------------ houses

## Dry-stacked limestone rubble on the faces of a box footprint (front and sides; the
## back is never seen): rows of irregular stones standing a few cm proud.
static func _rubble_faces(g: Geo, rng: RandomNumberGenerator, w: float, d: float, y0: float, y1: float, faces: Array = ["front", "left", "right"]) -> void:
	for face in faces:
		var length: float = w if face == "front" or face == "back" else d
		var y: float = y0
		while y < y1 - 0.08:
			var row_h: float = minf(rng.randf_range(0.2, 0.3), y1 - y)
			var x: float = -length * 0.5 + rng.randf_range(0.0, 0.2)
			while x < length * 0.5 - 0.12:
				var sw: float = minf(rng.randf_range(0.28, 0.6), length * 0.5 - x)
				var sh: float = row_h - 0.035
				var key: String = STONE_TONES[rng.randi() % STONE_TONES.size()]
				var proud: float = rng.randf_range(0.025, 0.06)
				var c := Vector3(x + sw * 0.5, y + sh * 0.5, 0.0)
				var size := Vector3(sw - 0.04, sh, proud * 2.0)
				var xf: Transform3D
				match face:
					"front":
						xf = Transform3D(Basis.IDENTITY, Vector3(c.x, c.y, -d * 0.5))
					"back":
						xf = Transform3D(Basis.IDENTITY, Vector3(-c.x, c.y, d * 0.5))
					"left":
						xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-w * 0.5, c.y, -c.x))
					_:
						xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(w * 0.5, c.y, c.x))
				g.box(key, xf, size, [3])
				x += sw
			y += row_h


## Protruding dar beam ends under the roof slab along the front (and back) wall.
static func _dar_beams(g: Geo, w: float, d: float, y: float, both: bool = true) -> void:
	var count: int = maxi(3, int(w / 0.62))
	for i in range(count):
		var x: float = -w * 0.5 + 0.3 + (w - 0.6) * float(i) / float(count - 1)
		g.box("dar", _t(Vector3(x, y, -d * 0.5 - 0.2)), Vector3(0.13, 0.13, 0.42), [])
		if both:
			g.box("dar", _t(Vector3(x, y, d * 0.5 + 0.2)), Vector3(0.13, 0.13, 0.42), [])


## Flat compacted clay roof with a low lip, a stone roller (bagurdan) and a tin stovepipe.
static func _flat_roof(g: Geo, rng: RandomNumberGenerator, w: float, d: float, h: float, roller: bool, pipe: bool) -> void:
	var ow: float = w + 0.36
	var od: float = d + 0.36
	g.box("roof", _t(Vector3(0, h + 0.12, 0)), Vector3(ow, 0.24, od), [])
	var lip: float = 0.12
	g.box_at("roof_edge", Transform3D.IDENTITY, Vector3(-ow * 0.5, h + 0.24, -od * 0.5), Vector3(ow, lip, 0.16))
	g.box_at("roof_edge", Transform3D.IDENTITY, Vector3(-ow * 0.5, h + 0.24, od * 0.5 - 0.16), Vector3(ow, lip, 0.16))
	g.box_at("roof_edge", Transform3D.IDENTITY, Vector3(-ow * 0.5, h + 0.24, -od * 0.5 + 0.16), Vector3(0.16, lip, od - 0.32))
	g.box_at("roof_edge", Transform3D.IDENTITY, Vector3(ow * 0.5 - 0.16, h + 0.24, -od * 0.5 + 0.16), Vector3(0.16, lip, od - 0.32))
	# Wooden rain spout through the front lip.
	g.box("dar", _t(Vector3(rng.randf_range(-w * 0.3, w * 0.3), h + 0.28, -od * 0.5 - 0.22)), Vector3(0.12, 0.1, 0.55), [])
	if roller:
		var rx: float = rng.randf_range(-w * 0.25, w * 0.25)
		g.cylinder("lime_warm", Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(rx + 0.35, h + 0.42, d * 0.2)), 0.17, 0.17, 0.7, 7)
	if pipe:
		g.cylinder("tin", _t(Vector3(w * 0.3, h + 0.24, d * 0.18)), 0.07, 0.07, 0.75, 6)
		g.cylinder("tin", _t(Vector3(w * 0.3, h + 0.99, d * 0.18)), 0.11, 0.02, 0.12, 6)


## Door with a timber lintel and a stone step, centred at x on the front wall.
static func _door(g: Geo, x: float, d: float, sill: float = 0.22, door_h: float = 1.85, key_door: String = "dar") -> void:
	var z: float = -d * 0.5
	g.box(key_door, _t(Vector3(x, sill + door_h * 0.5, z - 0.07)), Vector3(0.95, door_h, 0.06), [3])
	g.box("dar", _t(Vector3(x, sill + door_h + 0.09, z - 0.1)), Vector3(1.4, 0.16, 0.2), [])
	g.box("lime_warm", _t(Vector3(x, sill * 0.5, z - 0.32)), Vector3(1.35, sill, 0.55), [3])


## Small window with sill, lintel and (optionally) two open shutters, on the front wall.
static func _window(g: Geo, x: float, y: float, d: float, shutters: String = "", ww: float = 0.62, wh: float = 0.7) -> void:
	var z: float = -d * 0.5
	g.box("window", _t(Vector3(x, y + wh * 0.5, z - 0.03)), Vector3(ww, wh, 0.04), [3])
	g.box("dar", _t(Vector3(x, y - 0.05, z - 0.08)), Vector3(ww + 0.2, 0.08, 0.16), [])
	g.box("dar", _t(Vector3(x, y + wh + 0.06, z - 0.08)), Vector3(ww + 0.26, 0.11, 0.16), [])
	if shutters != "":
		g.box(shutters, _t(Vector3(x - ww * 0.5 - 0.2, y + wh * 0.5, z - 0.05)), Vector3(0.36, wh, 0.04), [3])
		g.box(shutters, _t(Vector3(x + ww * 0.5 + 0.2, y + wh * 0.5, z - 0.05)), Vector3(0.36, wh, 0.04), [3])


## Window on a side wall (x = ±w/2), facing outward.
static func _side_window(g: Geo, side: float, z: float, y: float, w: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(side * w * 0.5, 0.0, z))
	g.box("window", xf * _t(Vector3(0.0, y + 0.22, -0.03)), Vector3(0.45, 0.45, 0.04), [3])
	g.box("dar", xf * _t(Vector3(0.0, y - 0.04, -0.07)), Vector3(0.6, 0.07, 0.14), [])


## Patches where the mud plaster has fallen away and the limestone shows through.
static func _bare_patches(g: Geo, rng: RandomNumberGenerator, w: float, d: float, y0: float, y1: float, count: int) -> void:
	for _i in range(count):
		var pw: float = rng.randf_range(0.5, 1.1)
		var ph: float = rng.randf_range(0.35, 0.7)
		var py: float = rng.randf_range(y0 + ph * 0.5, maxf(y0 + ph * 0.5, y1 - ph * 0.5 - 0.1))
		var on_side: bool = rng.randf() < 0.35
		if on_side:
			var side: float = -1.0 if rng.randf() < 0.5 else 1.0
			var pz: float = rng.randf_range(-d * 0.35, d * 0.35)
			g.box("lime_buff", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(side * (w * 0.5 + 0.01), py, pz)), Vector3(pw, ph, 0.03), [3])
		else:
			var px: float = rng.randf_range(-w * 0.4, w * 0.4)
			g.box("lime_buff", _t(Vector3(px, py, -d * 0.5 - 0.012)), Vector3(pw, ph, 0.03), [3])
			# a couple of loose stones inside the patch
			for _k in range(2):
				g.box(STONE_TONES[rng.randi() % 3], _t(Vector3(px + rng.randf_range(-pw * 0.3, pw * 0.3), py + rng.randf_range(-ph * 0.25, ph * 0.25), -d * 0.5 - 0.035)), Vector3(rng.randf_range(0.16, 0.3), rng.randf_range(0.1, 0.16), 0.05), [3])


## Single-storey stone-and-mud house (w along X, d deep, h to the roof).
## opts: plaster (key), door_x, windows (front count), shutters (mat key or ""),
##   roller, pipe, tank (water tank on the roof), awning (çînko over the door),
##   patches (count), annex ("axur" / "cinder" / ""), annex_side (-1 left / +1 right),
##   annex_w, annex_d.
static func house(w: float, d: float, h: float, seed_v: int, opts: Dictionary = {}) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var g := Geo.new()
	var plinth: float = opts.get("plinth", 0.75)
	var plaster: String = opts.get("plaster", PLASTERS[seed_v % PLASTERS.size()])
	# Foundation (buried 1.6 m) and rubble plinth.
	g.box("lime_dark", _t(Vector3(0, (plinth - 1.6) * 0.5, 0)), Vector3(w + 0.1, plinth + 1.6, d + 0.1), [3])
	_rubble_faces(g, rng, w + 0.1, d + 0.1, 0.0, plinth)
	# Mud-plastered walls.
	g.box(plaster, _t(Vector3(0, plinth + (h - plinth) * 0.5, 0)), Vector3(w, h - plinth, d), [3])
	_bare_patches(g, rng, w, d, plinth + 0.2, h - 0.25, int(opts.get("patches", 2)))
	_flat_roof(g, rng, w, d, h, bool(opts.get("roller", rng.randf() < 0.5)), bool(opts.get("pipe", rng.randf() < 0.6)))
	_dar_beams(g, w + 0.36, d + 0.36, h - 0.02, true)
	var door_x: float = opts.get("door_x", rng.randf_range(-w * 0.18, w * 0.18))
	_door(g, door_x, d)
	var shutters: String = opts.get("shutters", "shutter" if rng.randf() < 0.5 else "")
	var n_win: int = opts.get("windows", 2 if w > 5.0 else 1)
	var slots: Array[float] = []
	if n_win >= 1:
		slots.append(door_x - 1.35 if door_x > -w * 0.5 + 1.8 else door_x + 1.35)
	if n_win >= 2:
		slots.append(door_x + 1.45 if door_x + 1.9 < w * 0.5 else door_x - 2.6)
	for sx in slots:
		if absf(sx) < w * 0.5 - 0.5:
			_window(g, sx, plinth + 0.55, d, shutters)
	_side_window(g, -1.0 if rng.randf() < 0.5 else 1.0, rng.randf_range(-d * 0.2, d * 0.2), plinth + 0.75, w)
	var boxes: Array = [[Vector3(0, h * 0.5, 0), Vector3(w + 0.1, h + 0.3, d + 0.1)]]
	if bool(opts.get("awning", false)):
		_awning(g, Transform3D(Basis.IDENTITY, Vector3(door_x, 0.0, -d * 0.5)), 2.3, 1.5, h - 0.45)
	if bool(opts.get("tank", false)):
		_water_tank(g, _t(Vector3(-w * 0.28, h + 0.24, d * 0.1)))
	var annex: String = opts.get("annex", "")
	if annex != "":
		var side: float = opts.get("annex_side", 1.0)
		var aw: float = opts.get("annex_w", 3.0)
		var ad: float = opts.get("annex_d", d * 0.8)
		var ax: float = side * (w * 0.5 + aw * 0.5 - 0.02)
		var az: float = (d - ad) * 0.5 + 0.02
		var axf := _t(Vector3(ax, 0.0, az))
		if annex == "cinder":
			_cinder_annex(g, axf, aw, ad, minf(h - 0.35, 2.35), rng)
		else:
			_axur(g, axf, aw, ad, minf(h - 0.5, 2.2), rng)
		boxes.append([Vector3(ax, 1.1, az), Vector3(aw, 2.4, ad)])
	var root := _finish(g, "KitHouse", boxes)
	root.set_meta("door_local", Vector3(door_x, 0.0, -d * 0.5 - 0.6))
	return root


## Axur: a low limestone stable/store with a brushwood-and-clay roof and an open doorway.
static func _axur(g: Geo, xf: Transform3D, w: float, d: float, h: float, rng: RandomNumberGenerator) -> void:
	g.box("lime_dark", xf * _t(Vector3(0, (h - 1.6) * 0.5, 0)), Vector3(w, h + 1.6, d), [3])
	var sub := Geo.new()
	_rubble_faces(sub, rng, w, d, 0.0, h - 0.05)
	_merge(g, sub, xf)
	g.box("window", xf * _t(Vector3(rng.randf_range(-w * 0.15, w * 0.15), 0.8, -d * 0.5 - 0.02)), Vector3(0.9, 1.6, 0.04), [3])
	g.box("dar", xf * _t(Vector3(0, 1.68, -d * 0.5 - 0.08)), Vector3(1.3, 0.14, 0.18), [])
	g.box("roof", xf * _t(Vector3(0, h + 0.1, 0)), Vector3(w + 0.3, 0.2, d + 0.3), [])
	_dar_beams_xf(g, xf, w + 0.3, d + 0.3, h - 0.03)
	# Brushwood and winter fodder stacked on the roof.
	for i in range(5):
		var bx: float = rng.randf_range(-w * 0.35, w * 0.35)
		var bz: float = rng.randf_range(-d * 0.3, d * 0.3)
		g.box("brush", xf * Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, PI)), Vector3(bx, h + 0.3 + float(i % 2) * 0.1, bz)), Vector3(1.2, 0.12, 0.35), [3])


static func _dar_beams_xf(g: Geo, xf: Transform3D, w: float, d: float, y: float) -> void:
	var count: int = maxi(3, int(w / 0.62))
	for i in range(count):
		var x: float = -w * 0.5 + 0.3 + (w - 0.6) * float(i) / float(count - 1)
		g.box("dar", xf * _t(Vector3(x, y, -d * 0.5 - 0.18)), Vector3(0.12, 0.12, 0.38), [])


## Grey cinder-block annex in running bond (blocks as quads over a darker mortar core),
## with a sloping corrugated tin roof and a plank door.
static func _cinder_annex(g: Geo, xf: Transform3D, w: float, d: float, h: float, rng: RandomNumberGenerator) -> void:
	g.box("lime_dark", xf * _t(Vector3(0, -0.6, 0)), Vector3(w + 0.06, 1.4, d + 0.06), [3])
	g.box("mortar", xf * _t(Vector3(0, h * 0.5, 0)), Vector3(w, h, d), [3])
	_block_face(g, xf * _t(Vector3(0, 0, -d * 0.5)), w, h, rng, Vector2(-0.3, 1.85))
	_block_face(g, xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-w * 0.5, 0, 0)), d, h, rng)
	_block_face(g, xf * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(w * 0.5, 0, 0)), d, h, rng)
	g.box("wood_weathered", xf * _t(Vector3(-0.3, 0.92, -d * 0.5 - 0.04)), Vector3(0.85, 1.84, 0.05), [3])
	# Roof sheet sloping to the back, weighed down with stones.
	var slope: float = 0.16
	var roof_xf: Transform3D = xf * Transform3D(Basis(Vector3.RIGHT, slope), Vector3(0, h + 0.08, 0))
	g.corrugated("tin_rust" if rng.randf() < 0.5 else "tin", roof_xf, w + 0.3, d + 0.5)
	for i in range(3):
		g.box(STONE_TONES[i], roof_xf * _t(Vector3(rng.randf_range(-w * 0.35, w * 0.35), 0.1, rng.randf_range(-d * 0.3, d * 0.3)), rng.randf_range(0, 90)), Vector3(0.3, 0.16, 0.24), [3])


## Blocks 0.4 x 0.2 m on a wall face (local XY at z = 0, facing -Z); skips a door hole
## given as (centre x, height).
static func _block_face(g: Geo, xf: Transform3D, w: float, h: float, rng: RandomNumberGenerator, door: Vector2 = Vector2(INF, 0.0)) -> void:
	var n: Vector3 = (xf.basis * Vector3.FORWARD).normalized()
	var row: int = 0
	var y: float = 0.0
	while y < h - 0.05:
		var x: float = -w * 0.5 - (0.2 if row % 2 == 1 else 0.0)
		while x < w * 0.5:
			var x0: float = maxf(x, -w * 0.5) + 0.012
			var x1: float = minf(x + 0.4, w * 0.5) - 0.012
			var cx: float = (x0 + x1) * 0.5
			if x1 - x0 > 0.05 and not (absf(cx - door.x) < 0.48 and y < door.y):
				var key: String = "block_a" if rng.randf() < 0.55 else "block_b"
				var z: float = -0.012
				g.quad(key, xf * Vector3(x0, y + 0.012, z), xf * Vector3(x1, y + 0.012, z), xf * Vector3(x1, y + 0.188, z), xf * Vector3(x0, y + 0.188, z), n)
			x += 0.4
		y += 0.2
		row += 1


static func _merge(dst: Geo, src: Geo, xf: Transform3D) -> void:
	for key in src._verts:
		var v: Array = src._verts[key]
		var nn: Array = src._norms[key]
		for i in range(0, v.size(), 3):
			dst.tri(key, xf * (v[i] as Vector3), xf * (v[i + 1] as Vector3), xf * (v[i + 2] as Vector3), (xf.basis * (nn[i] as Vector3)).normalized())


# ------------------------------------------------------------------------ 1988 props

## Çînko awning: a corrugated sheet on two poles leaning off a wall (xf: on the wall
## foot, sheet sticking out toward local -Z), top edge at height y_top.
static func _awning(g: Geo, xf: Transform3D, width: float, depth: float, y_top: float) -> void:
	var drop: float = 0.35
	var tilt: float = atan2(drop, depth)
	var sheet_xf: Transform3D = xf * Transform3D(Basis(Vector3.RIGHT, -tilt), Vector3(0, y_top - drop * 0.5, -depth * 0.5 - 0.05))
	g.corrugated("tin", sheet_xf, width, depth + 0.2)
	for sx in [-width * 0.5 + 0.12, width * 0.5 - 0.12]:
		g.box("wood_weathered", xf * _t(Vector3(sx, (y_top - drop) * 0.5, -depth)), Vector3(0.09, y_top - drop, 0.09), [3])
	g.box("wood_weathered", xf * _t(Vector3(0, y_top - drop - 0.04, -depth)), Vector3(width, 0.08, 0.08), [])


static func awning(width: float, depth: float, y_top: float) -> Node3D:
	var g := Geo.new()
	_awning(g, Transform3D.IDENTITY, width, depth, y_top)
	return _finish(g, "CinkoAwning", [], true)


## Black rooftop water tank on an angle-iron stand (origin: roof surface).
static func _water_tank(g: Geo, xf: Transform3D) -> void:
	var leg_h: float = 0.5
	for c in [Vector2(-0.4, -0.4), Vector2(0.4, -0.4), Vector2(0.4, 0.4), Vector2(-0.4, 0.4)]:
		g.box("steel", xf * _t(Vector3(c.x, leg_h * 0.5, c.y)), Vector3(0.05, leg_h, 0.05), [3])
	g.box("steel", xf * _t(Vector3(0, leg_h, 0)), Vector3(0.95, 0.05, 0.95), [])
	g.cylinder("tank", xf * _t(Vector3(0, leg_h + 0.03, 0)), 0.52, 0.52, 1.05, 10)
	g.cylinder("tank", xf * _t(Vector3(0, leg_h + 1.08, 0)), 0.2, 0.2, 0.06, 8)
	g.cylinder("steel", xf * _t(Vector3(0.45, -0.2, 0.25)), 0.03, 0.03, 0.75, 5, false)


static func water_tank() -> Node3D:
	var g := Geo.new()
	_water_tank(g, Transform3D.IDENTITY)
	return _finish(g, "WaterTank")


## 20-litre plastic jerrycans. spec: Array of [Vector3 local pos, yaw_deg, "blue"/"yellow", tipped].
static func jerrycans(spec: Array) -> Node3D:
	var g := Geo.new()
	for s in spec:
		var key: String = "can_blue" if s[2] == "blue" else "can_yellow"
		var basis := Basis(Vector3.UP, deg_to_rad(s[1]))
		var lift: float = 0.0
		if s.size() > 3 and s[3]:
			basis = basis * Basis(Vector3.FORWARD, PI * 0.5)
			lift = 0.09
		var xf := Transform3D(basis, (s[0] as Vector3) + Vector3(0, lift, 0))
		g.box(key, xf * _t(Vector3(0, 0.2, 0)), Vector3(0.34, 0.4, 0.17), [3])
		g.box(key, xf * _t(Vector3(-0.04, 0.44, 0)), Vector3(0.2, 0.05, 0.05), [])
		g.box(key, xf * _t(Vector3(-0.13, 0.42, 0)), Vector3(0.04, 0.05, 0.05), [])
		g.box(key, xf * _t(Vector3(0.05, 0.42, 0)), Vector3(0.04, 0.05, 0.05), [])
		g.cylinder(key, xf * _t(Vector3(0.12, 0.4, 0)), 0.035, 0.035, 0.07, 6)
	return _finish(g, "Jerrycans", [], false)


## Wooden utility pole with a crossarm and porcelain insulators (origin: pole foot).
## Returns the node; meta "tips" holds the insulator tops (local) for hanging wires.
static func utility_pole(height: float = 7.0) -> Node3D:
	var g := Geo.new()
	g.cylinder("wood_weathered", _t(Vector3(0, -0.6, 0)), 0.13, 0.1, height + 0.6, 7)
	g.box("wood_weathered", _t(Vector3(0, height - 0.35, 0)), Vector3(1.7, 0.1, 0.12), [])
	g.box("wood_weathered", Transform3D(Basis(Vector3.FORWARD, 0.6), Vector3(0.35, height - 0.65, 0.0)), Vector3(0.05, 0.6, 0.05), [])
	var tips: Array[Vector3] = []
	for x in [-0.72, -0.25, 0.72]:
		g.cylinder("porcelain", _t(Vector3(x, height - 0.3, 0)), 0.05, 0.035, 0.14, 6)
		tips.append(Vector3(x, height - 0.14, 0))
	var root := _finish(g, "UtilityPole", [[Vector3(0, height * 0.5, 0), Vector3(0.3, height, 0.3)]])
	root.set_meta("tips", tips)
	return root


## A sagging wire between two world points (thin square tube along a catenary-ish curve).
static func wire(a: Vector3, b: Vector3, sag: float, segs: int = 10) -> MeshInstance3D:
	var g := Geo.new()
	var prev: Vector3 = a
	for i in range(1, segs + 1):
		var t: float = float(i) / float(segs)
		var p: Vector3 = a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var dir: Vector3 = p - prev
		var mid: Vector3 = (p + prev) * 0.5
		var z_axis: Vector3 = dir.normalized()
		var x_axis: Vector3 = Vector3.UP.cross(z_axis).normalized()
		if x_axis.length() < 0.5:
			x_axis = Vector3.RIGHT
		var y_axis: Vector3 = z_axis.cross(x_axis).normalized()
		g.box("wire", Transform3D(Basis(x_axis, y_axis, z_axis), mid), Vector3(0.025, 0.025, dir.length() + 0.01), [])
		prev = p
	var mi := MeshInstance3D.new()
	mi.name = "Wire"
	mi.mesh = g.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A generic early-1980s compact pickup, faded and rusting, abandoned with a flat tyre.
## Origin: ground under the middle, nose toward -Z.
static func pickup_truck() -> Node3D:
	var g := Geo.new()
	var hw: float = 0.82
	# wheels
	for wz in [-1.45, 1.25]:
		for sx in [-1.0, 1.0]:
			var r: float = 0.34 if not (wz > 0.0 and sx > 0.0) else 0.27 # rear right flat
			g.cylinder("tire", Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx * (hw + 0.02) - 0.12, r, wz)), r, r, 0.24, 9)
	# body sills, hood, cab, bed
	g.box("paint", _t(Vector3(0, 0.72, -0.1)), Vector3(hw * 2.0, 0.5, 4.5), [3])
	g.box("paint", _t(Vector3(0, 1.08, -1.65)), Vector3(hw * 2.0 - 0.04, 0.22, 1.3), [3])
	g.box("paint", _t(Vector3(0, 1.32, -0.45)), Vector3(hw * 2.0 - 0.08, 0.7, 1.2), [3])
	g.box("window", _t(Vector3(0, 1.38, -1.06)), Vector3(hw * 2.0 - 0.2, 0.42, 0.04), [3])
	g.box("window", _t(Vector3(-hw + 0.02, 1.4, -0.45)), Vector3(0.04, 0.38, 0.9), [3])
	g.box("window", _t(Vector3(hw - 0.02, 1.4, -0.45)), Vector3(0.04, 0.38, 0.9), [3])
	for sx in [-1.0, 1.0]:
		g.box("paint", _t(Vector3(sx * (hw - 0.04), 1.17, 1.1)), Vector3(0.08, 0.4, 2.0), [3])
	g.box("paint", _t(Vector3(0, 1.17, 2.08)), Vector3(hw * 2.0, 0.4, 0.08), [3])
	g.box("rust", _t(Vector3(0, 0.98, 1.1)), Vector3(hw * 2.0 - 0.16, 0.03, 1.9), [3])
	# bumpers, grille, lights, rust
	g.box("chrome", _t(Vector3(0, 0.52, -2.4)), Vector3(hw * 2.0 + 0.08, 0.14, 0.12), [])
	g.box("chrome", _t(Vector3(0, 0.52, 2.18)), Vector3(hw * 2.0 + 0.04, 0.12, 0.1), [])
	g.box("window", _t(Vector3(0, 0.88, -2.36)), Vector3(1.0, 0.22, 0.04), [3])
	for sx in [-0.62, 0.62]:
		g.box("porcelain", _t(Vector3(sx, 0.88, -2.37)), Vector3(0.2, 0.16, 0.04), [3])
	g.box("rust", _t(Vector3(hw + 0.005, 0.7, 0.9)), Vector3(0.02, 0.28, 0.7), [3])
	g.box("rust", _t(Vector3(-hw - 0.005, 0.62, -1.7)), Vector3(0.02, 0.22, 0.5), [3])
	g.box("rust", _t(Vector3(0.3, 1.195, -1.7)), Vector3(0.5, 0.02, 0.4), [3])
	return _finish(g, "Pickup", [[Vector3(0, 0.8, -0.1), Vector3(hw * 2.0 + 0.1, 1.6, 4.7)]])


# ------------------------------------------------------------------------ walls

## Dry-stone wall along a world-space polyline (XZ points), stones stacked in rows of
## irregular limestone blocks with a cap row; each segment follows ground_y (Callable
## (x, z) -> y). Collides when `collide` (one box per segment).
static func stone_wall_run(points: PackedVector2Array, ground_y: Callable, h: float, seed_v: int, collide: bool = true, thick: float = 0.55) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var g := Geo.new()
	var boxes: Array = []
	for i in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var seg: Vector2 = b - a
		var length: float = seg.length()
		var steps: int = maxi(1, int(ceil(length / 2.2)))
		for s in range(steps):
			var p0: Vector2 = a + seg * (float(s) / float(steps))
			var p1: Vector2 = a + seg * (float(s + 1) / float(steps))
			var mid: Vector2 = (p0 + p1) * 0.5
			var sl: float = (p1 - p0).length()
			var y: float = minf(float(ground_y.call(p0.x, p0.y)), float(ground_y.call(p1.x, p1.y)))
			var yaw: float = atan2(seg.x, seg.y) # local +Z along the wall
			var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, y, mid.y))
			g.box("lime_dark", xf * _t(Vector3(0, (h - 0.8) * 0.5 - 0.1, 0)), Vector3(thick - 0.08, h + 0.6, sl + 0.04), [3])
			var yy: float = 0.0
			while yy < h - 0.12:
				var rh: float = rng.randf_range(0.18, 0.26)
				var zz: float = -sl * 0.5 + rng.randf_range(0.0, 0.15)
				while zz < sl * 0.5 - 0.1:
					var sw: float = minf(rng.randf_range(0.3, 0.55), sl * 0.5 - zz)
					var key: String = STONE_TONES[rng.randi() % STONE_TONES.size()]
					g.box(key, xf * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)), Vector3(rng.randf_range(-0.03, 0.03), yy + rh * 0.5, zz + sw * 0.5)), Vector3(thick + rng.randf_range(-0.04, 0.06), rh - 0.03, sw - 0.04), [3])
					zz += sw
				yy += rh
			# cap stones
			var cz: float = -sl * 0.5
			while cz < sl * 0.5 - 0.1:
				var cw: float = minf(rng.randf_range(0.35, 0.6), sl * 0.5 - cz)
				g.box(STONE_TONES[rng.randi() % 3], xf * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.15, 0.15)), Vector3(0, yy + 0.07, cz + cw * 0.5)), Vector3(thick * 0.8, 0.14, cw - 0.05), [3])
				cz += cw
			if collide:
				boxes.append([Vector3(mid.x, y + h * 0.5, mid.y), Vector3(thick, h + 0.6, sl + 0.1), rad_to_deg(yaw)])
	return _finish(g, "DryStoneWall", boxes)


# ------------------------------------------------------------------------ graves

## A village goristan's graves merged into one mesh: low earth mounds edged with rough
## limestone kerbs, an upright uncut slab at the head and a smaller one at the foot.
## No names carved, no railings: a mountain village's burial ground, not a town's.
## spec: Array of Dictionaries {pos: Vector3 (world, ground at the middle), yaw: radians
## (local +Z = head end), len, seed, and optional "old" (sunken, stones leaning, no
## footstone) or "fresh" (a dark new mound, no kerb, only a stick at the head)}.
static func graves(spec: Array, ground_y: Callable) -> Node3D:
	var g := Geo.new()
	for gs in spec:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(gs.get("seed", 1))
		var length: float = float(gs.get("len", 1.9))
		var width: float = clampf(length * 0.38, 0.45, 0.72)
		var old: bool = gs.get("old", false)
		var fresh: bool = gs.get("fresh", false)
		var pos: Vector3 = gs["pos"]
		var yaw: float = float(gs.get("yaw", 0.0))
		var b := Basis(Vector3.UP, yaw)
		# Graves are laid level, not along the slope: on a hillside the downhill side stands
		# on a low dry-stone footing down to the ground, the uphill side is dug in. Only the
		# old, half-ruined ones have settled a few degrees out of true.
		var lo: float = INF
		var hi: float = -INF
		for c in [Vector2(0, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var q: Vector3 = pos + b * Vector3(c.x * (width * 0.5 + 0.1), 0, c.y * (length * 0.5 + 0.1))
			var gy: float = float(ground_y.call(q.x, q.z))
			lo = minf(lo, gy)
			hi = maxf(hi, gy)
		var cy: float = lerpf(lo, hi, 0.65)
		var tilt := Basis.IDENTITY
		if old:
			tilt = Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-4.0, 4.0))) * Basis(Vector3.FORWARD, deg_to_rad(rng.randf_range(-4.0, 4.0)))
		var xf := Transform3D(b * tilt, Vector3(pos.x, cy, pos.z))
		if cy - lo > 0.06:
			var fh: float = cy - lo + 0.15
			var foot_key: String = "grave_earth_fresh" if fresh else "lime_dark"
			g.box(foot_key, Transform3D(b, Vector3(pos.x, cy - fh * 0.5 + 0.02, pos.z)), Vector3(width + 0.34, fh, length + 0.4), [3])
			if not fresh:
				# Rough facing stones on the footing's long sides.
				for side in [-1.0, 1.0]:
					var z: float = -length * 0.5 - 0.15
					while z < length * 0.5 + 0.1:
						var sl: float = rng.randf_range(0.3, 0.5)
						g.box(STONE_TONES[rng.randi() % STONE_TONES.size()], Transform3D(b * Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)), Vector3(pos.x, cy - fh * 0.5 + 0.02, pos.z) + b * Vector3(side * (width * 0.5 + 0.17), 0, z + sl * 0.5)), Vector3(0.06, fh - 0.04, sl - 0.04), [3])
						z += sl
		var hl: float = length * 0.5
		var hw: float = width * 0.5
		if fresh:
			# A heaped mound of dark turned earth, rounded off, clods rolled down its sides.
			g.box("grave_earth_fresh", xf * _t(Vector3(0, -0.12, 0)), Vector3(width + 0.3, 0.4, length + 0.25), [3])
			g.box("grave_earth_fresh", xf * _t(Vector3(0, 0.04, 0), rng.randf_range(-3.0, 3.0)), Vector3(width + 0.05, 0.22, length - 0.05), [3])
			g.box("grave_earth_fresh", xf * _t(Vector3(0, 0.16, 0), rng.randf_range(-3.0, 3.0)), Vector3(width * 0.55, 0.14, length - 0.45), [3])
			for k in range(6):
				var side: float = -1.0 if k % 2 == 0 else 1.0
				g.box("grave_earth_fresh", xf * _t(Vector3(side * (hw + rng.randf_range(0.15, 0.4)), 0.0, rng.randf_range(-hl, hl)), rng.randf_range(0.0, 90.0)), Vector3(0.14, 0.1, 0.16), [3])
			# Only a bare stick at the head for now; the slabs come later.
			g.box("wood_weathered", xf * Transform3D(Basis(Vector3.FORWARD, rng.randf_range(-0.12, 0.12)), Vector3(0, 0.25, hl + 0.05)), Vector3(0.05, 0.8, 0.05), [3])
			continue
		# Low earth hump inside the kerb, stepped to read as a rounded mound.
		var mound_h: float = 0.06 if old else 0.13
		g.box("grave_earth", xf * _t(Vector3(0, mound_h * 0.5 - 0.25, 0)), Vector3(width - 0.1, mound_h + 0.5, length - 0.12), [3])
		if not old:
			g.box("grave_earth", xf * _t(Vector3(0, mound_h + 0.04, 0)), Vector3(width * 0.55, 0.08, length - 0.5), [3])
		for k in range(3):
			g.box(STONE_TONES[rng.randi() % 3], xf * _t(Vector3(rng.randf_range(-hw, hw) * 0.5, mound_h + 0.02, rng.randf_range(-hl, hl) * 0.7), rng.randf_range(0.0, 90.0)), Vector3(0.09, 0.07, 0.1), [3])
		# Kerb of rough stones laid flat round the mound, a few missing on the old ones.
		for side in [-1.0, 1.0]:
			var z: float = -hl
			while z < hl - 0.05:
				var sl: float = minf(rng.randf_range(0.28, 0.46), hl - z)
				if not (old and rng.randf() < 0.3):
					var key: String = STONE_TONES[rng.randi() % STONE_TONES.size()]
					var sh: float = rng.randf_range(0.07, 0.12)
					g.box(key, xf * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)), Vector3(side * hw + rng.randf_range(-0.02, 0.02), sh * 0.5 - 0.1, z + sl * 0.5)), Vector3(rng.randf_range(0.15, 0.22), sh + 0.2, sl - 0.04), [3])
				z += sl
		# Head slab: an upright uncut limestone stone, slightly askew; shouldered on some.
		var lean: float = rng.randf_range(-0.05, 0.05) + (rng.randf_range(0.12, 0.25) * (1.0 if rng.randf() < 0.5 else -1.0) if old else 0.0)
		var sw: float = clampf(width * 0.8, 0.32, 0.5)
		var shh: float = rng.randf_range(0.75, 1.0) * clampf(length / 1.9, 0.6, 1.0)
		var head_xf: Transform3D = xf * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)) * Basis(Vector3.FORWARD, lean) * Basis(Vector3.RIGHT, rng.randf_range(-0.06, 0.04)), Vector3(rng.randf_range(-0.03, 0.03), 0.0, hl + 0.04))
		var slab_key: String = "lime_chalk" if rng.randf() < 0.6 else "lime_warm"
		g.box(slab_key, head_xf * _t(Vector3(0, shh * 0.5 - 0.2, 0)), Vector3(sw, shh + 0.4, 0.11), [3])
		if rng.randf() < 0.6:
			g.box(slab_key, head_xf * _t(Vector3(0, shh + 0.05, 0)), Vector3(sw * 0.55, 0.12, 0.11), [3])
		if not old:
			var fh: float = shh * rng.randf_range(0.4, 0.5)
			var foot_xf: Transform3D = xf * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)) * Basis(Vector3.FORWARD, rng.randf_range(-0.07, 0.07)), Vector3(0.0, 0.0, -hl - 0.03))
			g.box("lime_warm", foot_xf * _t(Vector3(0, fh * 0.5 - 0.2, 0)), Vector3(sw * 0.7, fh + 0.4, 0.09), [3])
	return _finish(g, "Graves")


## A narrow trodden footpath along a world-space polyline (XZ points): a strip of bare
## packed earth a couple of centimetres over the ground, its edges wandering, with a few
## flat stones worn into it. No collision.
static func footpath(points: PackedVector2Array, ground_y: Callable, width: float, seed_v: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var g := Geo.new()
	var samples: Array[Vector2] = []
	for i in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var n: int = maxi(1, int(ceil(a.distance_to(b) / 0.35)))
		for k in range(n):
			samples.append(a.lerp(b, float(k) / float(n)))
	samples.append(points[points.size() - 1])
	var lift: float = 0.025
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for i in range(samples.size()):
		var p: Vector2 = samples[i]
		var dir: Vector2 = (samples[mini(i + 1, samples.size() - 1)] - samples[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-dir.y, dir.x)
		# Narrower at both ends, the edges wandering a little.
		var t: float = float(i) / float(samples.size() - 1)
		var hw: float = width * 0.5 * clampf(minf(t, 1.0 - t) * 8.0, 0.35, 1.0)
		var l2: Vector2 = p + side * hw * rng.randf_range(0.8, 1.15)
		var r2: Vector2 = p - side * hw * rng.randf_range(0.8, 1.15)
		var l := Vector3(l2.x, float(ground_y.call(l2.x, l2.y)) + lift, l2.y)
		var r := Vector3(r2.x, float(ground_y.call(r2.x, r2.y)) + lift, r2.y)
		if i > 0:
			var nrm: Vector3 = (prev_r - prev_l).cross(l - prev_l).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			g.quad("path_earth", prev_l, l, r, prev_r, nrm)
		if i % 4 == 2 and rng.randf() < 0.7:
			var sp: Vector2 = p + side * rng.randf_range(-hw, hw) * 0.5
			var key: String = STONE_TONES[rng.randi() % 3]
			g.box(key, _t(Vector3(sp.x, float(ground_y.call(sp.x, sp.y)) + 0.01, sp.y), rng.randf_range(0.0, 90.0)), Vector3(rng.randf_range(0.16, 0.26), 0.05, rng.randf_range(0.14, 0.22)), [3])
		prev_l = l
		prev_r = r
	return _finish(g, "Footpath", [], false)


## A short flight of cast-concrete steps climbing `rise` over `run` metres toward local -Z,
## `width` wide; origin at the foot of the bottom step, on the ground. Solid down into the
## ground, low cheek walls either side, edges a little chipped and stained.
static func concrete_steps(rise: float, width: float, run: float, seed_v: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var g := Geo.new()
	var n: int = maxi(2, int(ceil(rise / 0.19)))
	var r: float = rise / float(n)
	# The top step is a landing as deep as two treads.
	var tread: float = run / float(n + 1)
	for i in range(n):
		var z0: float = -tread * float(i)
		var depth: float = run - tread * float(i)
		var top: float = r * float(i + 1)
		var key: String = "concrete" if rng.randf() < 0.75 else "concrete_dark"
		g.box(key, _t(Vector3(0, (top - 0.4) * 0.5, z0 - depth * 0.5)), Vector3(width, top + 0.4, depth), [3])
		# A chipped corner on some nosings.
		if rng.randf() < 0.4:
			var sx: float = (width * 0.5 - 0.12) * (1.0 if rng.randf() < 0.5 else -1.0)
			g.box("concrete_dark", _t(Vector3(sx, top - 0.02, z0 - 0.06)), Vector3(0.2, 0.05, 0.1), [3])
	for side in [-1.0, 1.0]:
		g.box("concrete_dark", _t(Vector3(side * (width * 0.5 + 0.07), (rise + 0.18 - 0.4) * 0.5, -run * 0.5 - 0.05)), Vector3(0.14, rise + 0.18 + 0.4, run + 0.1), [3])
	return _finish(g, "ConcreteSteps")
