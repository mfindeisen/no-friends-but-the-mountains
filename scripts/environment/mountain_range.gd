extends RefCounted
class_name MountainRange

## A continuous mountain flank built in code, in place of single peak/cliff models: one
## faceted mesh that runs along a foot line and rises, seen from the valley, as
##   talus apron -> cliff band (stacked limestone beds, each a near-vertical face with a
##   harder bed jutting out on top) -> sloping grassy bench -> next cliff band ... -> crest.
## The bands stay continuous along the whole range (the same bed at the same place),
## while slow noise swells and thins them, so one band stands 30 m tall in one place and
## runs out into a mere step further on. Gullies cut notches back through every band,
## with a talus fan below. Both ends sink into the ground.
##
## Foot line: walk it with the valley on your LEFT; the mountain rises to your right.
## Points are world positions; their y is the ground at the foot (pass foot_y to sample).
##
## Colours go in the vertex colours (alpha = "wildness" for the pixel terrain shader, which
## then grows dry grass on the benches and talus and keeps the cliff faces bare).

const FACE_COLORS: Array[Color] = [
	Color("#9A7E62"), # rust ochre
	Color("#8C8070"), # warm grey
	Color("#A68D6E"), # sand
	Color("#7E6A58"), # dark rust
	Color("#968672"), # grey sand
]
const LIP_COLOR := Color("#B3A086")
const TALUS_COLOR := Color("#7A6E5A")
const BENCH_COLOR := Color("#6F6650")
const CREST_COLOR := Color("#857A66")

enum Kind { APRON, TALUS, FACE, LIP, BENCH, CREST }


## opts (all optional):
##   step: metres between cross-sections along the foot (2.5)
##   talus: Vector2(width, height) of the scree apron (14, 6)
##   bands: Array of Vector3(cliff height, bench width, bench rise) bottom to top
##   strata: beds per cliff band (3)
##   crest: Vector2(depth back, height) of the rounded top above the last bench (18, 8)
##   ground_color: colour of the talus and valley floor (to match the chapter's terrain)
##   swell: 0..1, how much the bands swell and thin along the range (0.45)
##   gullies: number of gullies (length / 45)
##   taper: metres at each end where the range sinks into the ground (30); Vector2 for (start, end)
##   bury: how far below the foot the apron starts, toward the valley (6)
##   valley_floor: Vector2(width, rise): instead of the buried apron, a valley floor running
##     `width` metres out from the foot, ending `rise` metres above it (to tuck under a
##     terrace edge on the far side); for ranges seen across an open valley
##   block: size of the jointed blocks in the cliff beds (1 = 5-16 m wide, jutting up to 1 m)
##   fold: metres the bedded stack bows up and down along the range (6)
##   scrub / boulders: how many oak-scrub clusters and talus blocks to scatter
##   scatter_scale: size of those
##   shadows: cast shadows (true); turn off for distant ranges
##   seed: int
##   foot_y: Callable(x, z) -> ground height at the foot (else the points' own y)
##   material: Material (else a pixel terrain material in dry mountain tones)
##   name: node name
static func build(foot_pts: PackedVector3Array, opts: Dictionary = {}) -> MeshInstance3D:
	var step: float = float(opts.get("step", 2.5))
	var seed_v: int = int(opts.get("seed", 1988))
	var talus: Vector2 = opts.get("talus", Vector2(14.0, 6.0))
	var bands: Array = opts.get("bands", [Vector3(14.0, 9.0, 4.0), Vector3(22.0, 12.0, 5.0), Vector3(16.0, 0.0, 0.0)])
	var strata: int = int(opts.get("strata", 3))
	var crest: Vector2 = opts.get("crest", Vector2(18.0, 8.0))
	var swell: float = float(opts.get("swell", 0.45))
	var bury: float = float(opts.get("bury", 6.0))
	var taper_v = opts.get("taper", 30.0)
	var taper: Vector2 = taper_v if taper_v is Vector2 else Vector2(float(taper_v), float(taper_v))
	var foot_y: Callable = opts.get("foot_y", Callable())
	var block: float = float(opts.get("block", 1.0))
	var fold: float = float(opts.get("fold", 6.0))
	var floor_v: Vector2 = opts.get("valley_floor", Vector2.ZERO)
	var ground_col: Color = opts.get("ground_color", TALUS_COLOR)
	var bench_col: Color = ground_col.lerp(BENCH_COLOR, 0.5) if opts.has("ground_color") else BENCH_COLOR

	var feet: Array = _resample(foot_pts, step)
	var count: int = feet.size()
	if count < 2:
		return MeshInstance3D.new()
	var total_len: float = float(count - 1) * step

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = seed_v
	noise.frequency = 1.0
	noise.fractal_octaves = 2

	# Fixed per-range bed proportions (each bed keeps its share of its band all along).
	var bed_share: Array = []
	var bed_step: Array = []
	for b in range(bands.size()):
		var shares: Array[float] = []
		var steps: Array[float] = []
		var sum: float = 0.0
		for s in range(strata):
			var w: float = rng.randf_range(0.6, 1.4)
			shares.append(w)
			sum += w
			steps.append(rng.randf_range(0.35, 1.3))
		for s in range(strata):
			shares[s] /= sum
		bed_share.append(shares)
		bed_step.append(steps)

	# Jointed beds: each bed breaks into blocks a few metres wide, each jutting out or set
	# back by its own amount (the vertical cracks of a real limestone face).
	var joints: Array = [] # per bed: [PackedFloat32Array ends, PackedFloat32Array juts]
	for b in range(bands.size()):
		for _s in range(strata):
			var ends := PackedFloat32Array()
			var juts := PackedFloat32Array()
			var at: float = -rng.randf_range(0.0, 8.0)
			while at < total_len + 12.0:
				at += rng.randf_range(5.0, 16.0) * block
				ends.append(at)
				juts.append(rng.randf_range(-1.0, 1.0) * block)
			joints.append([ends, juts, 0])

	var gully_n: int = int(opts.get("gullies", int(total_len / 45.0)))
	var gullies: Array[Vector3] = [] # (u, half width, depth)
	for _g in range(gully_n):
		gullies.append(Vector3(rng.randf_range(0.08, 0.92) * total_len, rng.randf_range(10.0, 18.0), rng.randf_range(4.0, 9.0)))

	# Cross-sections: profile[k] = Vector2(d outward, h up), kinds/colours per point.
	var sections: Array = []
	var colors_all: Array = []
	var kinds: Array = []
	for i in range(count):
		var u: float = float(i) * step
		var end_t: float = minf(smoothstep(0.0, taper.x, u) if taper.x > 0.0 else 1.0, smoothstep(0.0, taper.y, total_len - u) if taper.y > 0.0 else 1.0)
		var h_scale: float = lerpf(0.06, 1.0, end_t)
		var g: float = 0.0
		for gl in gullies:
			var gd: float = absf(u - gl.x) / gl.y
			if gd < 1.0:
				g = maxf(g, pow(1.0 - gd, 1.4) * gl.z)
		var prof := PackedVector2Array()
		var kc: Array[int] = []
		var jts: Array[float] = []
		var cols: Array[Color] = []
		var tw: float = talus.x * (1.0 + 0.35 * noise.get_noise_2d(u * 0.02, 11.0)) + g * 0.8
		var th: float = talus.y * (1.0 + 0.4 * noise.get_noise_2d(u * 0.025, 12.0)) + g * 0.5
		if floor_v.x > 0.0:
			prof.append(Vector2(-floor_v.x, floor_v.y)); kc.append(Kind.APRON); jts.append(0.0)
		else:
			prof.append(Vector2(-bury * 2.0, -bury)); kc.append(Kind.APRON); jts.append(0.0)
		prof.append(Vector2(0.0, 0.0)); kc.append(Kind.TALUS); jts.append(0.0)
		prof.append(Vector2(tw * 0.55, th * 0.3)); kc.append(Kind.TALUS); jts.append(0.0)
		prof.append(Vector2(tw, th)); kc.append(Kind.TALUS); jts.append(0.0)
		var d: float = tw + g
		var h: float = th
		for b in range(bands.size()):
			var bv: Vector3 = bands[b]
			var n_b: float = noise.get_noise_2d(u * 0.006, 30.0 + b * 7.0)
			var band_h: float = bv.x * maxf(0.12, 1.0 + swell * 1.6 * n_b)
			for s in range(strata):
				var jt: Array = joints[b * strata + s]
				var ends: PackedFloat32Array = jt[0]
				while int(jt[2]) < ends.size() - 1 and ends[int(jt[2])] < u:
					jt[2] = int(jt[2]) + 1
				var jut: float = (jt[1] as PackedFloat32Array)[int(jt[2])]
				var r: float = band_h * float(bed_share[b][s])
				var lean: float = r * 0.12
				var jag: float = noise.get_noise_2d(u * 0.15, 50.0 + b * 5.0 + s) * 0.9
				var bd: float = d - jut + jag * 0.4
				# Foot of the block (a narrow ledge where it is set back, an overhang where it juts).
				prof.append(Vector2(bd, h + 0.05)); kc.append(Kind.FACE); jts.append(jut)
				h += r
				prof.append(Vector2(bd + lean, h)); kc.append(Kind.FACE); jts.append(jut)
				var lip: float = minf(0.6, r * 0.12)
				prof.append(Vector2(bd + lean - 0.35, h + lip)); kc.append(Kind.LIP); jts.append(jut)
				h += lip * 1.1
				d = bd + jut - jag * 0.4 + lean + float(bed_step[b][s]) * (1.0 + 0.5 * jag)
				prof.append(Vector2(d, h)); kc.append(Kind.LIP); jts.append(0.0)
			if bv.y > 0.0:
				var n_w: float = noise.get_noise_2d(u * 0.02, 70.0 + b * 3.0)
				var bw: float = bv.y * (1.0 + 0.5 * n_w)
				var br: float = bv.z * (1.0 + 0.4 * n_w)
				prof.append(Vector2(d + bw * 0.5, h + br * 0.35)); kc.append(Kind.BENCH); jts.append(0.0)
				d += bw
				h += br
				prof.append(Vector2(d, h)); kc.append(Kind.BENCH); jts.append(0.0)
		var n_c: float = noise.get_noise_2d(u * 0.03, 90.0)
		var ch: float = crest.y * (1.0 + 0.6 * n_c)
		prof.append(Vector2(d + crest.x * 0.4, h + ch * 0.8)); kc.append(Kind.CREST); jts.append(0.0)
		prof.append(Vector2(d + crest.x, h + ch)); kc.append(Kind.CREST); jts.append(0.0)
		prof.append(Vector2(d + crest.x + 30.0, h + ch - 22.0)); kc.append(Kind.CREST); jts.append(0.0)
		# Gentle folding: the whole bedded stack bows up and down along the range (the long
		# anticlines of the fold mountains), so the strata lines read tilted, not ruled.
		var bow: float = sin(u * 0.009 + float(seed_v % 17)) * fold + noise.get_noise_2d(u * 0.004, 140.0) * fold * 0.6
		for k in range(4, prof.size()):
			prof[k] = Vector2(prof[k].x, prof[k].y + bow * clampf((prof[k].y - th) / (th + fold * 3.0 + 1.0), 0.0, 1.0))
		# End taper: everything above the foot sinks toward the ground.
		for k in range(prof.size()):
			if prof[k].y > 0.0:
				prof[k] = Vector2(prof[k].x * lerpf(0.5, 1.0, end_t), prof[k].y * h_scale)
		# Colours.
		var tone: float = noise.get_noise_2d(u * 0.05, 120.0) * 0.06
		var face_i: int = 0
		for k in range(prof.size()):
			var c: Color
			match kc[k]:
				Kind.APRON, Kind.TALUS:
					c = ground_col
					c.a = 1.0
				Kind.FACE:
					var band_k: int = (face_i / 2 + seed_v) % FACE_COLORS.size()
					# Blocks set back sit in shade-coloured rock, jutting ones are paler.
					c = FACE_COLORS[band_k].lightened(maxf(0.0, jts[k]) / block * 0.02).darkened(maxf(0.0, -jts[k]) / block * 0.03)
					c.a = 0.0
					face_i += 1
				Kind.LIP:
					c = LIP_COLOR
					c.a = 0.0
				Kind.BENCH:
					c = bench_col
					c.a = 1.0
				_:
					c = CREST_COLOR
					c.a = 0.8
			cols.append(Color(c.r + tone, c.g + tone, c.b + tone, c.a))
		sections.append(prof)
		colors_all.append(cols)
		kinds.append(kc)

	# Frames along the foot.
	var pos: Array[Vector3] = []
	var outw: Array[Vector3] = []
	for i in range(count):
		var p: Vector3 = feet[i]
		if foot_y.is_valid():
			p.y = float(foot_y.call(p.x, p.z))
		pos.append(p)
		# Tangent over a wider window, so tight bends do not fold the sections into each other.
		var a: Vector3 = feet[maxi(i - 4, 0)]
		var b: Vector3 = feet[mini(i + 4, count - 1)]
		var t := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
		outw.append(Vector3(-t.z, 0.0, t.x))

	# Flat-shaded triangles.
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var vcols := PackedColorArray()
	var nk: int = (sections[0] as PackedVector2Array).size()
	for i in range(count - 1):
		var pa: PackedVector2Array = sections[i]
		var pb: PackedVector2Array = sections[i + 1]
		var ca: Array = colors_all[i]
		var cb: Array = colors_all[i + 1]
		for k in range(nk - 1):
			var v00: Vector3 = pos[i] + outw[i] * pa[k].x + Vector3.UP * pa[k].y
			var v01: Vector3 = pos[i] + outw[i] * pa[k + 1].x + Vector3.UP * pa[k + 1].y
			var v10: Vector3 = pos[i + 1] + outw[i + 1] * pb[k].x + Vector3.UP * pb[k].y
			var v11: Vector3 = pos[i + 1] + outw[i + 1] * pb[k + 1].x + Vector3.UP * pb[k + 1].y
			# Facing: the air side of the profile segment (left of its direction in d/h).
			var seg: Vector2 = pa[k + 1] - pa[k]
			var expect: Vector3 = outw[i] * (-seg.y) + Vector3.UP * seg.x
			_tri(verts, norms, vcols, v00, v01, v10, ca[k], ca[k + 1], cb[k], expect)
			_tri(verts, norms, vcols, v01, v11, v10, ca[k + 1], cb[k + 1], cb[k], expect)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = vcols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat: Material = opts.get("material", null)
	if mat == null:
		mat = default_material()
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = String(opts.get("name", "MountainRange"))
	mi.mesh = mesh
	if not bool(opts.get("shadows", true)):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var scrub: int = int(opts.get("scrub", int(total_len * 0.5)))
	var boulders: int = int(opts.get("boulders", int(total_len * 0.35)))
	if scrub > 0 or boulders > 0:
		_scatter(mi, sections, kinds, pos, outw, scrub, boulders, float(opts.get("scatter_scale", 1.0)), rng)
	return mi


## Dwarf-oak scrub on the benches, talus and crest (dark leaf blobs, as the oaks dotting
## the slopes read from afar), and fallen blocks on the talus.
static func _scatter(mi: MeshInstance3D, sections: Array, kinds: Array, pos: Array[Vector3], outw: Array[Vector3], scrub: int, boulders: int, sc: float, rng: RandomNumberGenerator) -> void:
	var nk: int = (sections[0] as PackedVector2Array).size()
	var kc0: Array = kinds[0]
	# Gentle segments where things can stand: [k, kind].
	var spots: Array[int] = []
	var talus_spots: Array[int] = []
	for k in range(nk - 1):
		var a: int = kc0[k]
		var b: int = kc0[k + 1]
		if a == Kind.APRON:
			continue
		if (a == Kind.TALUS and b == Kind.TALUS):
			talus_spots.append(k)
			spots.append(k)
		elif b == Kind.BENCH or (a == Kind.CREST and b == Kind.CREST and k < nk - 2):
			spots.append(k)
	var count: int = sections.size()
	var at := func(i: int, k: int, fu: float, fk: float) -> Vector3:
		var pa: PackedVector2Array = sections[i]
		var pb: PackedVector2Array = sections[i + 1]
		var q0: Vector2 = pa[k].lerp(pa[k + 1], fk)
		var q1: Vector2 = pb[k].lerp(pb[k + 1], fk)
		var w0: Vector3 = pos[i] + outw[i] * q0.x + Vector3.UP * q0.y
		var w1: Vector3 = pos[i + 1] + outw[i + 1] * q1.x + Vector3.UP * q1.y
		return w0.lerp(w1, fu)
	var slope_ok := func(i: int, k: int) -> bool:
		var seg: Vector2 = (sections[i] as PackedVector2Array)[k + 1] - (sections[i] as PackedVector2Array)[k]
		return seg.x > 1.5 and seg.y < seg.x * 0.9

	if scrub > 0 and spots.size() > 0:
		var tints: Array[Color] = [Color("#5C6B3A"), Color("#6B7444"), Color("#7A7650")]
		var blob := SphereMesh.new()
		blob.radius = 0.5
		blob.height = 0.8
		blob.radial_segments = 6
		blob.rings = 2
		for t_idx in range(tints.size()):
			var xforms: Array[Transform3D] = []
			for _n in range(scrub / tints.size()):
				var i: int = rng.randi() % (count - 1)
				var k: int = spots[rng.randi() % spots.size()]
				if not slope_ok.call(i, k):
					continue
				var p: Vector3 = at.call(i, k, rng.randf(), rng.randf_range(0.1, 0.9))
				# Oaks grow in loose clusters.
				for _c in range(rng.randi_range(1, 3)):
					var sz: float = rng.randf_range(1.6, 4.2) * sc
					var off := Vector3(rng.randf_range(-2.0, 2.0), 0.0, rng.randf_range(-2.0, 2.0)) * sc
					var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sz, sz * rng.randf_range(0.6, 0.85), sz))
					xforms.append(Transform3D(basis, p + off + Vector3.UP * sz * 0.2))
			_add_multimesh(mi, blob, WorldStyle.foliage_material(tints[t_idx]), xforms, "MountainScrub")
	if boulders > 0 and talus_spots.size() > 0:
		var rock := SphereMesh.new()
		rock.radius = 0.5
		rock.height = 0.8
		rock.radial_segments = 5
		rock.rings = 2
		var rock_mat := StandardMaterial3D.new()
		rock_mat.resource_name = "Mat_TalusRock"
		rock_mat.albedo_color = Color("#9A8A72")
		rock_mat.roughness = 0.97
		OrganicFX.apply_ground_detail(rock_mat, 0.09)
		var xforms: Array[Transform3D] = []
		for _n in range(boulders):
			var i: int = rng.randi() % (count - 1)
			var k: int = talus_spots[rng.randi() % talus_spots.size()]
			# Most blocks come to rest low on the talus.
			var p: Vector3 = at.call(i, k, rng.randf(), pow(rng.randf(), 1.6))
			var sz: float = rng.randf_range(1.0, 3.4) * sc
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))).scaled(Vector3(sz * rng.randf_range(0.9, 1.4), sz * rng.randf_range(0.6, 0.9), sz))
			xforms.append(Transform3D(basis, p))
		_add_multimesh(mi, rock, rock_mat, xforms, "TalusBlocks")


static func _add_multimesh(parent: Node3D, mesh: Mesh, mat: Material, xforms: Array[Transform3D], node_name: String) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for j in range(xforms.size()):
		mm.set_instance_transform(j, xforms[j])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


## Pixel terrain material in dry mountain tones: the vertex colours carry the bands, the
## shader adds dithered patches, dry grass on the benches and fine bedding on the faces.
static func default_material(opts: Dictionary = {}) -> ShaderMaterial:
	var o: Dictionary = {
		"grass_color": Color("#5E5A3E"),
		"grass_amount": 0.5,
		"rock_slope_color": Color("#A08A70"),
		"rock_slope_amount": 0.22,
		"macro_size": 28.0,
		"dark_mul": Vector3(0.82, 0.79, 0.76),
		"light_mul": Vector3(1.1, 1.06, 1.0),
	}
	o.merge(opts, true)
	return GroundKit.terrain_material(o)


static func _tri(verts: PackedVector3Array, norms: PackedVector3Array, vcols: PackedColorArray, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, expect: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 1e-8:
		return
	n = n.normalized()
	# Godot's front faces wind clockwise seen from the front.
	if n.dot(expect) > 0.0:
		verts.append_array([a, c, b])
		vcols.append_array([ca, cc, cb])
	else:
		verts.append_array([a, b, c])
		vcols.append_array([ca, cb, cc])
		n = -n
	norms.append_array([n, n, n])


## Catmull-Rom through the foot points, resampled every `step` metres.
static func _resample(pts: PackedVector3Array, step: float) -> Array:
	var dense: Array[Vector3] = []
	var n: int = pts.size()
	if n < 2:
		return []
	for i in range(n - 1):
		var p0: Vector3 = pts[maxi(i - 1, 0)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(i + 2, n - 1)]
		var seg_n: int = maxi(2, int(p1.distance_to(p2) / (step * 0.25)))
		for s in range(seg_n):
			var t: float = float(s) / float(seg_n)
			var t2: float = t * t
			var t3: float = t2 * t
			dense.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	dense.append(pts[n - 1])
	var out: Array = [dense[0]]
	var acc: float = 0.0
	for i in range(1, dense.size()):
		var a: Vector3 = dense[i - 1]
		var b: Vector3 = dense[i]
		var seg: float = a.distance_to(b)
		while acc + seg >= step:
			var t: float = (step - acc) / seg
			a = a.lerp(b, t)
			out.append(a)
			seg = a.distance_to(b)
			acc = 0.0
		acc += seg
	if (out[out.size() - 1] as Vector3).distance_to(pts[n - 1]) > step * 0.3:
		out.append(pts[n - 1])
	return out
