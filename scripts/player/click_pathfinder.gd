extends RefCounted
class_name ClickPathfinder

## Lightweight on-demand pathfinding for click-to-move: a grid A* over the XZ plane whose cells
## are probed lazily with physics queries (a ray down onto GROUND, a capsule overlap against
## OBSTACLE). Needs no baked navigation mesh, so it works for every procedurally built set.
## The search runs incrementally (step() with a time budget) so a long search never hitches
## a frame; the result is smoothed into a few straight legs by line-of-sight string pulling.

const CELL: float = 0.5
const MAX_EXPANSIONS: int = 4500
const SEARCH_MARGIN: float = 14.0
const MAX_STEP_UP: float = 0.42        # height change allowed between orthogonal neighbours
const PROBE_UP: float = 2.2            # ray starts this far above the expected height
const PROBE_DOWN: float = 3.2          # and searches this far below it
const MIN_FLOOR_NORMAL_Y: float = 0.66 # matches Avîn's floor_max_angle (~0.85 rad)
## Obstacles closer than this to the start are ignored: Avîn may stand right beside
## (or arm in arm with) a body she is already sliding along.
const START_FREE_RADIUS: float = 0.75

const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

enum State { SEARCHING, DONE, FAILED }

var state: int = State.SEARCHING
## World-space waypoints (final one is the reachable point closest to the goal).
var path: PackedVector3Array = PackedVector3Array()
## True when the path ends at the requested goal (not just as close as possible).
var reached_goal: bool = false

var _space: PhysicsDirectSpaceState3D
var _exclude: Array[RID] = []
var _start: Vector3
var _goal: Vector3
var _origin: Vector2  # world XZ of cell (0, 0)
var _goal_cell: Vector2i
var _start_cell: Vector2i
var _min_cell: Vector2i
var _max_cell: Vector2i

## cell -> height (float) or NAN when blocked
var _heights: Dictionary = {}
var _g: Dictionary = {}
var _came: Dictionary = {}
var _closed: Dictionary = {}
var _open: Array = []  # binary heap of [f, h, cell]
var _expansions: int = 0
var _best_cell: Vector2i
var _best_h: float = INF
## The goal cell itself was blocked (a person, a prop): the search aims at the nearest open cell.
var _goal_substituted: bool = false

var _shape := CapsuleShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()
var _ray_query := PhysicsRayQueryParameters3D.new()


func _init(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID], clearance: float = 0.38) -> void:
	_space = space
	_exclude = exclude
	_start = from
	_goal = to
	_origin = Vector2(from.x, from.z)

	_shape.radius = clearance
	_shape.height = 1.15
	_shape_query.shape = _shape
	_shape_query.collision_mask = CollisionLayers.OBSTACLE
	_shape_query.exclude = exclude
	_ray_query.collision_mask = CollisionLayers.GROUND
	_ray_query.exclude = exclude

	_start_cell = Vector2i.ZERO
	_goal_cell = _cell_of(to)
	var margin: int = int(ceil(SEARCH_MARGIN / CELL))
	_min_cell = Vector2i(mini(0, _goal_cell.x) - margin, mini(0, _goal_cell.y) - margin)
	_max_cell = Vector2i(maxi(0, _goal_cell.x) + margin, maxi(0, _goal_cell.y) + margin)

	_heights[_start_cell] = from.y
	_retarget_blocked_goal()
	_g[_start_cell] = 0.0
	_best_cell = _start_cell
	_best_h = _heuristic(_start_cell)
	_heap_push([_best_h, _best_h, _start_cell])

	# Fast path: a clear straight line needs no search at all.
	if _segment_clear(from, to):
		path = PackedVector3Array([to])
		reached_goal = true
		state = State.DONE


## Runs the search for at most `budget_usec` microseconds. Returns true once finished.
func step(budget_usec: int = 3500) -> bool:
	if state != State.SEARCHING:
		return true
	var t0: int = Time.get_ticks_usec()
	while not _open.is_empty():
		if Time.get_ticks_usec() - t0 > budget_usec:
			return false
		var entry: Array = _heap_pop()
		var cell: Vector2i = entry[2]
		if _closed.has(cell):
			continue
		_closed[cell] = true
		_expansions += 1
		var h: float = entry[1]
		if h < _best_h:
			_best_h = h
			_best_cell = cell
		if cell == _goal_cell:
			_finish(cell, true)
			return true
		if _expansions >= MAX_EXPANSIONS:
			break
		var cell_h: float = _heights[cell]
		var cell_g: float = _g[cell]
		for d: Vector2i in NEIGHBOURS:
			var n: Vector2i = cell + d
			if _closed.has(n) or n.x < _min_cell.x or n.y < _min_cell.y or n.x > _max_cell.x or n.y > _max_cell.y:
				continue
			var diag: bool = d.x != 0 and d.y != 0
			if diag:
				# No corner cutting: both orthogonal cells must be open too.
				if is_nan(_height_at(cell + Vector2i(d.x, 0), cell_h)) or is_nan(_height_at(cell + Vector2i(0, d.y), cell_h)):
					continue
			var nh: float = _height_at(n, cell_h)
			if is_nan(nh):
				continue
			var step_len: float = 1.41421 if diag else 1.0
			if absf(nh - cell_h) > MAX_STEP_UP * step_len:
				continue
			var ng: float = cell_g + step_len
			if ng < float(_g.get(n, INF)):
				_g[n] = ng
				_came[n] = cell
				var nh_cost: float = _heuristic(n)
				_heap_push([ng + nh_cost, nh_cost, n])
	# Goal unreachable (or search budget spent): walk as close as we can get.
	if _best_cell != _start_cell and _best_h < _heuristic(_start_cell) - 1.0:
		_finish(_best_cell, false)
	else:
		state = State.FAILED
	return true


## If the goal cell is blocked, aim instead at the nearest open cell within ~2.5 m of it
## (ties go to the side facing Avîn). Without this, a click on a person would make the
## search flood the whole area before settling for the closest point.
func _retarget_blocked_goal() -> void:
	if _goal_cell == _start_cell or not is_nan(_height_at(_goal_cell, _goal.y)):
		return
	var to_start := Vector2(_start.x - _goal.x, _start.z - _goal.z).normalized()
	for r in range(1, 6):
		var best: Vector2i = _goal_cell
		var best_score: float = INF
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c: Vector2i = _goal_cell + Vector2i(dx, dy)
				if is_nan(_height_at(c, _goal.y)):
					continue
				var off := Vector2(dx, dy)
				var score: float = off.length() - 0.35 * off.normalized().dot(to_start)
				if score < best_score:
					best_score = score
					best = c
		if best != _goal_cell:
			_goal_cell = best
			_goal_substituted = true
			_min_cell = Vector2i(mini(_min_cell.x, best.x), mini(_min_cell.y, best.y))
			_max_cell = Vector2i(maxi(_max_cell.x, best.x), maxi(_max_cell.y, best.y))
			return


func _finish(end_cell: Vector2i, exact: bool) -> void:
	var cells: Array[Vector2i] = []
	var c: Vector2i = end_cell
	while c != _start_cell:
		cells.push_front(c)
		c = _came[c]
	# Keep only the cells where the grid path turns: straight runs need no extra checks.
	var pts: Array[Vector3] = [_start]
	var prev: Vector2i = _start_cell
	for idx in range(cells.size()):
		var cur: Vector2i = cells[idx]
		var is_last: bool = idx == cells.size() - 1
		if not is_last and (cells[idx + 1] - cur) == (cur - prev):
			prev = cur
			continue
		pts.append(_world_of(cur))
		prev = cur
	if exact and not _goal_substituted:
		pts[pts.size() - 1] = _goal
	reached_goal = exact and not _goal_substituted
	path = _smooth(pts)
	state = State.DONE


## Greedy string pulling: from each anchor jump to the furthest point still in clear sight.
func _smooth(pts: Array[Vector3]) -> PackedVector3Array:
	var out := PackedVector3Array()
	var i: int = 0
	var last: int = pts.size() - 1
	while i < last:
		var j: int = i + 1
		var k: int = j + 1
		while k <= last and _segment_clear(pts[i], pts[k]):
			j = k
			k += 1
		out.append(pts[j])
		i = j
	return out


## True if a capsule of Avîn's width can walk the straight segment a→b on continuous ground.
func _segment_clear(a: Vector3, b: Vector3) -> bool:
	var flat := Vector2(b.x - a.x, b.z - a.z)
	var length: float = flat.length()
	if length < 0.05:
		return true
	var steps: int = maxi(1, int(ceil(length / (CELL * 0.6))))
	var prev_h: float = a.y
	for s in range(1, steps + 1):
		var t: float = float(s) / float(steps)
		var x: float = lerpf(a.x, b.x, t)
		var z: float = lerpf(a.z, b.z, t)
		var hint: float = lerpf(a.y, b.y, t)
		var h: float = _probe(x, z, prev_h if absf(prev_h - hint) < 1.5 else hint)
		if is_nan(h):
			return false
		if absf(h - prev_h) > MAX_STEP_UP * (length / float(steps)) / CELL + 0.05:
			return false
		prev_h = h
	return true


func _height_at(cell: Vector2i, hint: float) -> float:
	if _heights.has(cell):
		return _heights[cell]
	var w: Vector3 = _world_of(cell)
	var h: float = _probe(w.x, w.z, hint)
	_heights[cell] = h
	return h


## Ground height under (x, z) near `hint`, or NAN if there is no walkable floor or an
## obstacle stands there.
func _probe(x: float, z: float, hint: float) -> float:
	_ray_query.from = Vector3(x, hint + PROBE_UP, z)
	_ray_query.to = Vector3(x, hint - PROBE_DOWN, z)
	var hit: Dictionary = _space.intersect_ray(_ray_query)
	if hit.is_empty():
		# Rays exactly on a HeightMapShape3D grid line can slip through: try just beside it.
		_ray_query.from += Vector3(0.013, 0.0, 0.009)
		_ray_query.to += Vector3(0.013, 0.0, 0.009)
		hit = _space.intersect_ray(_ray_query)
		if hit.is_empty():
			return NAN
	var n: Vector3 = hit["normal"]
	if n.y < MIN_FLOOR_NORMAL_Y:
		return NAN
	var gy: float = (hit["position"] as Vector3).y
	if Vector2(x - _start.x, z - _start.z).length() > START_FREE_RADIUS:
		# Capsule bottom sits 0.2 m above the ground: pebbles and ground bumps don't count.
		_shape_query.transform = Transform3D(Basis.IDENTITY, Vector3(x, gy + 0.2 + _shape.height * 0.5, z))
		if not _space.intersect_shape(_shape_query, 1).is_empty():
			return NAN
	return gy


func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(roundi((p.x - _origin.x) / CELL), roundi((p.z - _origin.y) / CELL))


func _world_of(cell: Vector2i) -> Vector3:
	var h: float = float(_heights.get(cell, _start.y))
	if is_nan(h):
		h = _start.y
	return Vector3(_origin.x + cell.x * CELL, h, _origin.y + cell.y * CELL)


## Octile distance in cells.
func _heuristic(cell: Vector2i) -> float:
	var dx: int = absi(cell.x - _goal_cell.x)
	var dy: int = absi(cell.y - _goal_cell.y)
	return float(maxi(dx, dy)) + 0.41421 * float(mini(dx, dy))


# --- binary min-heap on [f, h, cell] (ties broken by lower h) ---

static func _less(a: Array, b: Array) -> bool:
	return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])


func _heap_push(item: Array) -> void:
	_open.append(item)
	var i: int = _open.size() - 1
	while i > 0:
		var parent: int = (i - 1) >> 1
		if _less(_open[i], _open[parent]):
			var tmp: Array = _open[i]
			_open[i] = _open[parent]
			_open[parent] = tmp
			i = parent
		else:
			break


func _heap_pop() -> Array:
	var top: Array = _open[0]
	var last: Array = _open.pop_back()
	if not _open.is_empty():
		_open[0] = last
		var i: int = 0
		var n: int = _open.size()
		while true:
			var l: int = i * 2 + 1
			var r: int = l + 1
			var m: int = i
			if l < n and _less(_open[l], _open[m]):
				m = l
			if r < n and _less(_open[r], _open[m]):
				m = r
			if m == i:
				break
			var tmp: Array = _open[i]
			_open[i] = _open[m]
			_open[m] = tmp
			i = m
	return top
