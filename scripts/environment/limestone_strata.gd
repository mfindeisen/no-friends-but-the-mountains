extends RefCounted
class_name LimestoneStrata

## Stepped sedimentary limestone escarpment, built in code: a stack of bedded layers,
## each a slab with a ragged front edge that steps back from the one below (rock
## benches), a thin harder bed jutting out at its top as a ledge, the ends curling
## back so the formation runs out into the slope instead of ending like a box, and
## the whole stack tilted a few degrees along its length (dipping strata).
## Warm, sun-baked tones (cream, sand, warm grey, muted ochre) that still read as dry
## limestone under the cool night light. No colliders: it stands beyond the corridor.
##
## Local frame: length along X, the cliff face looks toward -Z, layers rise and step
## back toward +Z. Origin on the ground at the middle of the foot of the face; the
## lowest layer reaches `bury` metres below it.

const BANDS: Array[String] = ["strata_cream", "strata_sand", "strata_grey", "strata_ochre", "strata_sand", "strata_cream"]
const LEDGES: Array[String] = ["strata_grey", "strata_cream", "strata_ochre", "strata_cream"]


static func build(length: float, height: float, depth: float, tiers: int, seed_v: int, dip_deg: float = 5.0, bury: float = 6.0) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var g := VillageKit.Geo.new()
	var xf := Transform3D(Basis(Vector3.BACK, deg_to_rad(dip_deg)), Vector3.ZERO)
	var y: float = -bury
	var tier_h: float = height / float(tiers)
	var recede: float = 0.0
	var band_offset: int = rng.randi() % BANDS.size()
	for i in range(tiers):
		var th: float = tier_h * rng.randf_range(0.75, 1.25)
		if i == 0:
			th += bury
		var y_top: float = y + th
		var shrink: float = 1.0 - 0.07 * float(i)
		var x_lo: float = -length * 0.5 * shrink * rng.randf_range(0.8, 1.0)
		var x_hi: float = length * 0.5 * shrink * rng.randf_range(0.8, 1.0)
		var poly := _outline(rng, x_lo, x_hi, depth, recede, seed_v)
		var ledge_h: float = minf(0.45, th * 0.2)
		g.prism(BANDS[(i + band_offset) % BANDS.size()], xf, poly, y, y_top - ledge_h, "strata_bench")
		# The harder bed on top juts out a little: the strata line and the bench lip.
		var lip := PackedVector2Array()
		for p in poly:
			lip.append(Vector2(p.x, p.y - (0.3 if p.y < depth - 0.5 else 0.0)))
		g.prism(LEDGES[(i + band_offset) % LEDGES.size()], xf, lip, y_top - ledge_h, y_top, "strata_bench")
		y = y_top
		recede += rng.randf_range(2.8, 4.6)
	var root := Node3D.new()
	root.name = "LimestoneStrata"
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = g.commit()
	root.add_child(mi)
	return root


## Ragged front edge from x_lo to x_hi (stepped back by `recede`): jagged blocks, a few
## gullies where the face is cut back, and each end turning back toward the rear by its
## own amount; closed along z = depth (the front of the lowest layer runs along z ~ 0).
static func _outline(rng: RandomNumberGenerator, x_lo: float, x_hi: float, depth: float, recede: float, seed_v: int) -> PackedVector2Array:
	var poly := PackedVector2Array()
	var back_z: float = depth
	var span: float = x_hi - x_lo
	var steps: int = maxi(8, int(span / 1.6))
	# Gullies sit at the same places on every layer (seeded per formation), so they read
	# as clefts running down the whole face.
	var gully_rng := RandomNumberGenerator.new()
	gully_rng.seed = seed_v * 31 + 7
	var gullies: Array[Vector2] = []
	for _g in range(gully_rng.randi_range(2, 4)):
		gullies.append(Vector2(gully_rng.randf_range(-0.4, 0.4) * span, gully_rng.randf_range(2.0, 4.0)))
	var curl_lo: float = rng.randf_range(0.3, 0.7) * depth
	var curl_hi: float = rng.randf_range(0.3, 0.7) * depth
	var bulge_phase: float = rng.randf_range(0.0, TAU)
	var bulge_phase2: float = rng.randf_range(0.0, TAU)
	# Shorter formations get tighter bays, so each still winds in and out a few times.
	var wave_k: float = clampf(50.0 / span, 1.0, 1.9)
	for s in range(steps + 1):
		var t: float = float(s) / float(steps)
		var x: float = lerpf(x_lo, x_hi, t) + (rng.randf_range(-0.45, 0.45) if s > 0 and s < steps else 0.0)
		var z: float = recede
		# Long sweeping bays and spurs plus shorter wobbles, out of step from layer to layer.
		z += sin(x * 0.15 * wave_k + bulge_phase) * 2.8 + sin(x * 0.42 * wave_k + bulge_phase2) * 1.1 + rng.randf_range(-1.0, 1.0)
		if rng.randf() < 0.18:
			z += rng.randf_range(0.8, 1.8) # a block broken out of the face
		for g in gullies:
			var gd: float = absf(x - g.x)
			if gd < 2.6:
				z += g.y * (1.0 - gd / 2.6)
		if t < 0.25:
			z += pow(1.0 - t / 0.25, 2.2) * curl_lo
		elif t > 0.75:
			z += pow((t - 0.75) / 0.25, 2.2) * curl_hi
		poly.append(Vector2(x, minf(z, back_z - 1.2)))
	poly.append(Vector2(x_hi, back_z))
	poly.append(Vector2(x_lo, back_z))
	return poly
