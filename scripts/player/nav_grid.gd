extends RefCounted
class_name NavGrid

## Pre-baked walkability grid for click-to-move. Once per chapter, right after the set is
## built, the whole playable area (the union of its boundary walls) is probed with physics
## queries in small time slices: ground height per 0.5 m cell, and whether Avîn's capsule
## fits there (normal and wide, for walking arm in arm). Each click is then answered by
## Godot's native AStarGrid2D in well under a millisecond, with no search window, so a far
## detour like the Chapter I river ford is always found.
##
## Bodies that can move or appear later (people, a fire lane set alight mid-scene) are not
## baked in: every planned path is checked live along its legs, blocked cells are marked
## for that one query and the path is planned again.

const CELL: float = 0.5
const MAX_STEP_UP: float = 0.42        # height change allowed between orthogonal neighbours
const MIN_FLOOR_NORMAL_Y: float = 0.66 # matches Avîn's floor_max_angle (~0.85 rad)
const RADIUS_NORMAL: float = 0.38
const RADIUS_WIDE: float = 0.5
const CAPSULE_HEIGHT: float = 1.15
## Obstacles this close to Avîn are ignored by the live check (she may be sliding along one).
const START_FREE_RADIUS: float = 0.75
const MAX_REPLANS: int = 4
## Bigger grids are refused (the click pathfinder's local search takes over).
const MAX_CELLS: int = 160000
## Group for obstacle bodies that move or may vanish: never baked, only checked live.
const DYNAMIC_GROUP: StringName = &"dynamic_blocker"

const FLAG_NORMAL: int = 1
const FLAG_WIDE: int = 2

var baked: bool = false
## Microseconds of physics probing the bake took (for tests and tuning).
var bake_usec: int = 0

var _space: PhysicsDirectSpaceState3D
var _exclude: Array[RID] = []
var _origin: Vector2  # world XZ of the centre of cell (0, 0)
var _w: int = 0
var _h: int = 0
var _top_y: float = 0.0
var _bottom_y: float = 0.0
var _heights := PackedFloat32Array()  # NAN = no walkable floor
var _flags := PackedByteArray()       # FLAG_NORMAL / FLAG_WIDE: the capsule fits here
var _cursor: int = 0
var _astar_normal: AStarGrid2D
var _astar_wide: AStarGrid2D

var _ray := PhysicsRayQueryParameters3D.new()
var _shape_normal := CapsuleShape3D.new()
var _shape_wide := CapsuleShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()


## Grid over `bounds` (world AABB; only its XZ extent and height range are used).
## Returns null when the area is empty or too large.
static func create(space: PhysicsDirectSpaceState3D, bounds: AABB, exclude: Array[RID]) -> NavGrid:
	var w: int = int(ceil(bounds.size.x / CELL)) + 1
	var h: int = int(ceil(bounds.size.z / CELL)) + 1
	if bounds.size.x <= 0.0 or bounds.size.z <= 0.0 or w * h > MAX_CELLS:
		return null
	var g := NavGrid.new()
	g._space = space
	g._exclude = exclude
	g._origin = Vector2(bounds.position.x, bounds.position.z)
	g._w = w
	g._h = h
	g._top_y = bounds.end.y + 2.0
	g._bottom_y = bounds.position.y - 6.0
	g._heights.resize(w * h)
	g._flags.resize(w * h)
	g._ray.collision_mask = CollisionLayers.GROUND
	g._ray.exclude = exclude
	g._shape_normal.radius = RADIUS_NORMAL
	g._shape_normal.height = CAPSULE_HEIGHT
	g._shape_wide.radius = RADIUS_WIDE
	g._shape_wide.height = CAPSULE_HEIGHT
	g._shape_query.collision_mask = CollisionLayers.OBSTACLE
	g._shape_query.exclude = exclude
	return g


## The playable area of a chapter: the union of its boundary walls.
static func bounds_of_walls(tree: SceneTree) -> AABB:
	var out := AABB()
	var first: bool = true
	for node in tree.get_nodes_in_group("boundary_wall"):
		for child in (node as Node).get_children():
			var cs := child as CollisionShape3D
			if cs == null or not (cs.shape is BoxShape3D):
				continue
			var size: Vector3 = (cs.shape as BoxShape3D).size
			var box: AABB = cs.global_transform * AABB(-size * 0.5, size)
			out = box if first else out.merge(box)
			first = false
	return out


## RIDs of bodies the bake must skip: the given ones plus every DYNAMIC_GROUP body.
static func dynamic_excludes(tree: SceneTree, base: Array[RID]) -> Array[RID]:
	var out: Array[RID] = base.duplicate()
	for node in tree.get_nodes_in_group(DYNAMIC_GROUP):
		if node is CollisionObject3D:
			out.append((node as CollisionObject3D).get_rid())
	return out


func cell_count() -> int:
	return _w * _h


## Probes cells for at most `budget_usec` microseconds. Returns true once the grid is ready.
func bake_step(budget_usec: int = 4000) -> bool:
	if baked:
		return true
	var t0: int = Time.get_ticks_usec()
	var total: int = _w * _h
	while _cursor < total:
		if (_cursor & 7) == 0 and Time.get_ticks_usec() - t0 > budget_usec:
			bake_usec += Time.get_ticks_usec() - t0
			return false
		_probe_cell(_cursor)
		_cursor += 1
	bake_usec += Time.get_ticks_usec() - t0
	_build_astar()
	baked = true
	return true


func _probe_cell(idx: int) -> void:
	var x: float = _origin.x + float(idx % _w) * CELL
	var z: float = _origin.y + float(idx / _w) * CELL
	_heights[idx] = NAN
	_flags[idx] = 0
	# Rays exactly on a HeightMapShape3D grid line can slip through it, and cell centres
	# often land on those lines: probe just off the centre, and once more on a miss.
	var hit: Dictionary = _ground_hit(x + 0.013, z + 0.009)
	if hit.is_empty():
		hit = _ground_hit(x - 0.021, z - 0.017)
	if hit.is_empty() or (hit["normal"] as Vector3).y < MIN_FLOOR_NORMAL_Y:
		return
	var gy: float = (hit["position"] as Vector3).y
	_heights[idx] = gy
	if _capsule_free(_shape_normal, x, gy, z):
		_flags[idx] = FLAG_NORMAL
		if _capsule_free(_shape_wide, x, gy, z):
			_flags[idx] = FLAG_NORMAL | FLAG_WIDE


func _ground_hit(x: float, z: float) -> Dictionary:
	_ray.from = Vector3(x, _top_y, z)
	_ray.to = Vector3(x, _bottom_y, z)
	return _space.intersect_ray(_ray)


func _capsule_free(shape: CapsuleShape3D, x: float, gy: float, z: float) -> bool:
	_shape_query.shape = shape
	# Capsule bottom sits 0.2 m above the ground: pebbles and ground bumps don't count.
	_shape_query.transform = Transform3D(Basis.IDENTITY, Vector3(x, gy + 0.2 + CAPSULE_HEIGHT * 0.5, z))
	return _space.intersect_shape(_shape_query, 1).is_empty()


func _build_astar() -> void:
	# A cell on the edge of a ledge (a step higher than Avîn can take to any neighbour)
	# is closed, so no path ever steps off or up a ledge.
	var ledge := PackedByteArray()
	ledge.resize(_w * _h)
	for cy in range(_h):
		for cx in range(_w):
			var idx: int = cy * _w + cx
			var hh: float = _heights[idx]
			if is_nan(hh):
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
				var nx: int = cx + d.x
				var ny: int = cy + d.y
				if nx < 0 or ny < 0 or nx >= _w or ny >= _h:
					continue
				var nidx: int = ny * _w + nx
				var nh: float = _heights[nidx]
				var limit: float = MAX_STEP_UP * (1.41421 if d.x != 0 and d.y != 0 else 1.0)
				if not is_nan(nh) and absf(nh - hh) > limit:
					ledge[idx] = 1
					ledge[nidx] = 1
	_astar_normal = _new_astar()
	_astar_wide = _new_astar()
	for idx in range(_w * _h):
		var f: int = _flags[idx] if ledge[idx] == 0 else 0
		var cell := Vector2i(idx % _w, idx / _w)
		if (f & FLAG_NORMAL) == 0:
			_astar_normal.set_point_solid(cell, true)
		if (f & FLAG_WIDE) == 0:
			_astar_wide.set_point_solid(cell, true)


func _new_astar() -> AStarGrid2D:
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, _w, _h)
	a.cell_size = Vector2.ONE
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.update()
	return a


func contains(p: Vector3) -> bool:
	return _in_grid(_cell_of(p))


## Plans a walk from `from` to `to`. Returns {} when the grid cannot answer (not baked,
## Avîn outside it, no open cell near her); otherwise
## {"path": PackedVector3Array of waypoints, "reached": true if it ends at `to` itself}.
func find_path(from: Vector3, to: Vector3, wide: bool = false) -> Dictionary:
	if not baked:
		return {}
	var astar: AStarGrid2D = _astar_wide if wide else _astar_normal
	var shape: CapsuleShape3D = _shape_wide if wide else _shape_normal
	var start: Vector2i = _nearest_open(astar, _cell_of(from), 3, Vector2.ZERO)
	if start.x < 0:
		return {}
	var goal_cell: Vector2i = _cell_of(to)
	var substituted: bool = false
	if not _in_grid(goal_cell) or astar.is_point_solid(goal_cell):
		# A click on a person, a prop or past the edge: aim at the nearest open cell,
		# preferring the side that faces Avîn.
		var toward := Vector2(from.x - to.x, from.z - to.z).normalized()
		var alt: Vector2i = _nearest_open(astar, _clamp_cell(goal_cell), 5, toward)
		if alt.x < 0:
			alt = _clamp_cell(goal_cell)
		goal_cell = alt
		substituted = true

	var marked: Array[Vector2i] = []
	var checked: Dictionary = {}
	var ids: Array[Vector2i] = []
	var pts: Array[Vector3] = []
	for attempt in range(MAX_REPLANS + 1):
		ids = astar.get_id_path(start, goal_cell, true)
		if ids.is_empty():
			break
		pts = _smooth(astar, from, ids)
		var blocked: Vector2i = _first_blocked(shape, from, pts, checked)
		if blocked.x < 0 or attempt == MAX_REPLANS:
			break
		astar.set_point_solid(blocked, true)
		marked.append(blocked)
	for c in marked:
		astar.set_point_solid(c, false)
	if ids.is_empty():
		return {}

	var reached: bool = ids[ids.size() - 1] == goal_cell and not substituted
	if reached:
		pts[pts.size() - 1] = to
	var out := PackedVector3Array()
	for i in range(1, pts.size()):
		out.append(pts[i])
	if out.is_empty():
		out.append(pts[0] if reached else _world_of(ids[ids.size() - 1]))
	return {"path": out, "reached": reached}


## Closest open cell to `c` within `radius` rings; ties lean along `toward` (may be zero).
func _nearest_open(astar: AStarGrid2D, c: Vector2i, radius: int, toward: Vector2) -> Vector2i:
	if _in_grid(c) and not astar.is_point_solid(c):
		return c
	for r in range(1, radius + 1):
		var best := Vector2i(-1, -1)
		var best_score: float = INF
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var n: Vector2i = c + Vector2i(dx, dy)
				if not _in_grid(n) or astar.is_point_solid(n):
					continue
				var off := Vector2(dx, dy)
				var score: float = off.length() - 0.35 * off.normalized().dot(toward)
				if score < best_score:
					best_score = score
					best = n
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


## Keeps the cells where the grid path turns, then greedily pulls the string: from each
## anchor jump to the furthest point still in clear sight on the grid.
func _smooth(astar: AStarGrid2D, from: Vector3, ids: Array[Vector2i]) -> Array[Vector3]:
	var pts: Array[Vector3] = [from]
	for i in range(1, ids.size()):
		var is_last: bool = i == ids.size() - 1
		if not is_last and (ids[i + 1] - ids[i]) == (ids[i] - ids[i - 1]):
			continue
		pts.append(_world_of(ids[i]))
	if pts.size() == 1:
		return pts
	var out: Array[Vector3] = [from]
	var i: int = 0
	var last: int = pts.size() - 1
	while i < last:
		var j: int = i + 1
		var k: int = j + 1
		while k <= last and _grid_clear(astar, pts[i], pts[k]):
			j = k
			k += 1
		out.append(pts[j])
		i = j
	return out


## Straight line a→b crosses only open cells, with no ledge between consecutive samples.
func _grid_clear(astar: AStarGrid2D, a: Vector3, b: Vector3) -> bool:
	var flat := Vector2(b.x - a.x, b.z - a.z)
	var steps: int = maxi(1, int(ceil(flat.length() / (CELL * 0.4))))
	var prev := Vector2i(-1, -1)
	var prev_h: float = NAN
	for s in range(steps + 1):
		var t: float = float(s) / float(steps)
		var c: Vector2i = _cell_of(Vector3(lerpf(a.x, b.x, t), 0.0, lerpf(a.z, b.z, t)))
		if c == prev:
			continue
		if s > 0 and (not _in_grid(c) or astar.is_point_solid(c)):
			return false
		if not _in_grid(c):
			prev = c
			continue
		var hh: float = _heights[c.y * _w + c.x]
		if not is_nan(prev_h) and not is_nan(hh) and absf(hh - prev_h) > MAX_STEP_UP * 1.41421:
			return false
		prev = c
		prev_h = hh
	return true


## Live check of the planned legs against bodies the bake skipped. Returns the first
## blocked cell, or (-1, -1) if the way is clear.
func _first_blocked(shape: CapsuleShape3D, from: Vector3, pts: Array[Vector3], checked: Dictionary) -> Vector2i:
	for i in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var steps: int = maxi(1, int(ceil(Vector2(b.x - a.x, b.z - a.z).length() / (CELL * 0.5))))
		for s in range(1, steps + 1):
			var t: float = float(s) / float(steps)
			var c: Vector2i = _cell_of(Vector3(lerpf(a.x, b.x, t), 0.0, lerpf(a.z, b.z, t)))
			if checked.has(c) or not _in_grid(c):
				continue
			checked[c] = true
			var w: Vector3 = _world_of(c)
			if Vector2(w.x - from.x, w.z - from.z).length() <= START_FREE_RADIUS:
				continue
			if not _capsule_free(shape, w.x, w.y, w.z):
				return c
	return Vector2i(-1, -1)


func _in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < _w and c.y < _h


func _clamp_cell(c: Vector2i) -> Vector2i:
	return Vector2i(clampi(c.x, 0, _w - 1), clampi(c.y, 0, _h - 1))


func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(roundi((p.x - _origin.x) / CELL), roundi((p.z - _origin.y) / CELL))


func _world_of(c: Vector2i) -> Vector3:
	var hh: float = _heights[c.y * _w + c.x] if _in_grid(c) else NAN
	return Vector3(_origin.x + float(c.x) * CELL, 0.0 if is_nan(hh) else hh, _origin.y + float(c.y) * CELL)
