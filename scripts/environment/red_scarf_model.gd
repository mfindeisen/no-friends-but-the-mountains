extends Node3D

## Nesrîn's red wool scarf, built as one cloth strip in code: a long band with a darker
## woven border near each end, a fringe on both ends and a tear along one hem.
## `draped` hangs it over a branch (the thorn bush on the pass); otherwise it lies loosely
## folded, as it is turned in the hands in the inventory.

@export var draped: bool = false

const LENGTH: float = 1.25
const WIDTH: float = 0.22
const SEGMENTS: int = 48
const WOOL := Color("#8C1F27")
const BORDER := Color("#4A1016")
const STRIPE := Color("#B7863A")


func _ready() -> void:
	for c in get_children():
		c.queue_free()
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Mat_ClothRedScarf"
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Scarf"
	mi.mesh = _build_mesh()
	mi.material_override = mat
	add_child(mi)


## Centre line of the band at u (0..1 along its length) and its sideways direction.
func _spine(u: float) -> Array:
	var s: float = (u - 0.5) * LENGTH
	if draped:
		# Over a branch at the middle: both halves hang down, one longer, a little twisted.
		var side: float = signf(s)
		var a: float = absf(s)
		var drop: float = a * a * 1.1 + (0.12 if side > 0.0 else 0.0) * a
		var p := Vector3(s * 0.32, -drop, sin(a * 5.0) * 0.05 * side)
		var across := Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, side * a * 0.9)
		return [p, across]
	# Folded in two and laid down: out along one strand, round the fold, back along the
	# other a little higher, both fringed ends side by side.
	var half: float = 0.27
	var r: float = 0.11
	var straight: float = 0.42
	var wave: float = 0.012 * sin(u * PI * 7.0)
	if u < straight:
		var k: float = u / straight
		return [Vector3(lerpf(-half, half, k), wave, -r), Vector3(0.0, 0.0, 1.0)]
	if u > 1.0 - straight:
		var k2: float = (u - (1.0 - straight)) / straight
		return [Vector3(lerpf(half, -half, k2), 0.035 + wave, r), Vector3(0.0, 0.0, -1.0)]
	var a: float = (u - straight) / (1.0 - 2.0 * straight) * PI - PI * 0.5
	var p2 := Vector3(half + cos(a) * r, 0.035 * (a + PI * 0.5) / PI + 0.01, sin(a) * r)
	var across2 := Vector3(-cos(a), 0.0, -sin(a))
	return [p2, across2]


func _color_at(u: float) -> Color:
	var from_end: float = minf(u, 1.0 - u) * LENGTH
	if from_end > 0.05 and from_end < 0.12:
		return STRIPE if absf(from_end - 0.085) < 0.014 else BORDER
	# Faint woven ribs along the band.
	return WOOL.darkened(0.07) if int(u * float(SEGMENTS)) % 3 == 0 else WOOL


func _build_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for i in SEGMENTS + 1:
		var u: float = float(i) / float(SEGMENTS)
		var sp: Array = _spine(u)
		rows.append(sp)
	for i in SEGMENTS:
		var u0: float = float(i) / float(SEGMENTS)
		var u1: float = float(i + 1) / float(SEGMENTS)
		var p0: Vector3 = rows[i][0]
		var p1: Vector3 = rows[i + 1][0]
		var a0: Vector3 = rows[i][1] * WIDTH * 0.5
		var a1: Vector3 = rows[i + 1][1] * WIDTH * 0.5
		# The tear: one hem is ripped back a little over a short stretch.
		var tear0: float = 0.55 if (u0 > 0.62 and u0 < 0.72) else 1.0
		var tear1: float = 0.55 if (u1 > 0.62 and u1 < 0.72) else 1.0
		var q00: Vector3 = p0 - a0
		var q01: Vector3 = p0 + a0 * tear0
		var q10: Vector3 = p1 - a1
		var q11: Vector3 = p1 + a1 * tear1
		_quad(st, q00, q10, q11, q01, _color_at(u0), _color_at(u1))
	# Fringe: short twisted tassels on both ends.
	for end in [0, SEGMENTS]:
		var p: Vector3 = rows[end][0]
		var across: Vector3 = rows[end][1]
		var along: Vector3 = ((rows[end][0] - rows[end - 1][0]) if end > 0 else (rows[0][0] - rows[1][0])).normalized()
		for k in 7:
			var off: float = (float(k) / 6.0 - 0.5) * WIDTH * 0.9
			var base: Vector3 = p + across * off
			var tip: Vector3 = base + along * 0.07 + Vector3(0.0, -0.025, 0.0)
			var w: Vector3 = across * 0.012
			_quad(st, base - w, tip - w * 0.5, tip + w * 0.5, base + w, BORDER, BORDER.darkened(0.2))
	st.generate_normals()
	return st.commit()


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.add_vertex(c)
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(c)
	st.set_color(ca)
	st.add_vertex(d)
