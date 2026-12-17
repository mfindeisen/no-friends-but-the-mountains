extends CharacterBody3D
class_name AvinController

## Player controller for Avin: camera-relative WASD/Arrow Walk & Shift Run,
## Click-to-Move (single click = walk, double-click or far click = run),
## Click-to-Interact (click a person or object: Avîn walks there and interacts, like E),
## articulated biomechanical limb animation, carried kelim pose, and interactions.

signal nearest_interactable_changed(interactable: Node)

@export var walk_speed: float = 2.85
@export var run_speed: float = 5.35
@export var rotation_speed: float = 10.0
@export var gravity: float = 18.0
@export var click_arrival_radius: float = 0.35
@export var click_run_distance: float = 4.6
## How close (metres) a click ray must pass an interactable's centre to pick it.
@export var click_pick_radius: float = 1.25

@onready var visual_root: Node3D = $VisualRoot
@onready var avin_model: Node3D = $VisualRoot/AvinModel
@onready var carried_kelim: Node3D = $VisualRoot/CarriedKelim
@onready var carried_cira: Node3D = $VisualRoot/CarriedCira
@onready var cira_light: OmniLight3D = $VisualRoot/CarriedCira/CiraLight
@onready var interact_area: Area3D = $InteractArea

var _animator: HumanoidAnimator = null
var _camera: Camera3D = null
var _has_click_target: bool = false
var _click_target: Vector3 = Vector3.ZERO
var _click_wants_run: bool = false
var _click_wall_side: float = 0.0
var _click_best_dist: float = INF
var _click_stuck_time: float = 0.0
var _last_click_ms: int = 0
var _click_marker: MeshInstance3D = null
var _step_dust: GPUParticles3D = null
var _cold_breath: GPUParticles3D = null
## Interactable Avîn walks towards after it was clicked; triggered once in reach.
var _pending_click_interactable: Node = null
var _hover_cursor_active: bool = false

var _nearby_interactables: Array[Node] = []
var _current_interactable: Node = null
var _cinematic_walk_active: bool = false
var _cinematic_target: Vector3 = Vector3.ZERO
var _cinematic_speed: float = 2.2
var _action_lock_movement: bool = false
var _face_target_active: bool = false
var _face_target_yaw: float = 0.0
var _on_midpoint_cb: Callable = Callable()
var _on_finished_cb: Callable = Callable()
var _holding_cira: bool = false
var _cira_flicker_t: float = 0.0
## Walking someone arm in arm: no running, left arm around them.
var _supporting: bool = false
var _crouched: bool = false
var _escort_walk_t: float = 0.0
var _escort_next_pause: float = 5.5
var _escort_pause_left: float = 0.0
var _escort_pace: float = 1.0
## Slowest pace of the laboured stretches while walking someone arm in arm (never a full stop).
const ESCORT_SLOW_PACE: float = 0.4
var _click_blocked_time: float = 0.0
## Click-to-move pathfinding: the chapter's pre-baked grid (set once it is ready), the local
## fallback search while it is not (if any), and the smoothed waypoints.
var nav_grid: NavGrid = null
var _path_finder: ClickPathfinder = null
var _path: PackedVector3Array = PackedVector3Array()
var _path_idx: int = 0
var _repaths_left: int = 0
const PATH_WAYPOINT_RADIUS: float = 0.5
const PATH_MAX_REPATHS: int = 2


func _ready() -> void:
	add_to_group("player")
	_animator = HumanoidAnimator.new()
	_animator.name = "HumanoidAnimator"
	_animator.walk_ref_speed = walk_speed
	_animator.run_ref_speed = run_speed
	add_child(_animator)
	_animator.bind_to_model(avin_model)
	_animator.footstep_triggered.connect(_on_footstep_triggered)
	_animator.action_midpoint.connect(_on_action_midpoint)
	_animator.action_finished.connect(_on_action_finished)
	# The lamp's light sits inside its brass cage: if the cage cast shadows it
	# would shade its own light and the çira would light nothing around Avîn.
	_disable_shadows(carried_cira)

	var holding_kelim: bool = (GameState.prologue_choice == "kelim")
	carried_kelim.visible = holding_kelim
	_animator.carrying_right_shoulder = holding_kelim

	GameState.prologue_choice_made.connect(_on_prologue_choice_made)
	GameState.dialogue_state_changed.connect(_on_dialogue_state_changed)
	GameState.inventory_toggled.connect(_on_dialogue_state_changed)
	GameState.pause_toggled.connect(_on_dialogue_state_changed)
	GameState.cira_covered_changed.connect(_on_cira_covered_changed)
	interact_area.area_entered.connect(_on_interact_area_entered)
	interact_area.area_exited.connect(_on_interact_area_exited)
	_create_click_marker()
	if GameState.is_mobile():
		click_pick_radius = maxf(click_pick_radius, 1.55)
	_step_dust = OrganicFX.make_step_dust()
	add_child(_step_dust)
	_cold_breath = OrganicFX.make_cold_breath(Vector3(0.0, 1.42, -0.18))
	_cold_breath.emitting = false
	visual_root.add_child(_cold_breath)


func set_camera(cam: Camera3D) -> void:
	_camera = cam


func set_carrying_kelim(carrying: bool) -> void:
	carried_kelim.visible = carrying
	if _animator != null:
		_animator.carrying_right_shoulder = carrying


## Plans a path from Avîn to `target` (the click target): instantly on the chapter's baked
## grid, else with the local search (while it runs, Avîn waits). A found path is walked
## waypoint by waypoint, a failed one falls back to direct steering.
func _plan_path_to(target: Vector3) -> void:
	if nav_grid != null and nav_grid.baked and nav_grid.contains(global_position):
		var res: Dictionary = nav_grid.find_path(global_position, target, _supporting)
		if not res.is_empty():
			_path_finder = null
			_apply_found_path(res["path"], res["reached"])
			_reset_click_tracking()
			return
	var clearance: float = 0.5 if _supporting else 0.38
	_path_finder = ClickPathfinder.new(get_world_3d().direct_space_state, global_position, target, [get_rid()], clearance)
	_path = PackedVector3Array()
	_path_idx = 0
	_step_path_search()


func _step_path_search() -> void:
	if _path_finder == null:
		return
	if not _path_finder.step(3500):
		return
	if _path_finder.state == ClickPathfinder.State.DONE:
		_apply_found_path(_path_finder.path, _path_finder.reached_goal)
	_path_finder = null
	_reset_click_tracking()


func _apply_found_path(path: PackedVector3Array, reached_goal: bool) -> void:
	_path = path
	_path_idx = 0
	if not reached_goal and _pending_click_interactable == null and not _path.is_empty():
		# The spot itself cannot be reached: walk to the closest point that can.
		_click_target = _path[_path.size() - 1]
		_click_marker.global_position = _click_target + Vector3(0.0, 0.05, 0.0)


## Blocked on the way: plan again from here a couple of times before giving up.
func _try_repath() -> bool:
	if _repaths_left <= 0 or not _has_click_target:
		return false
	_repaths_left -= 1
	_reset_click_tracking()
	_plan_path_to(_click_target)
	return true


func _path_steer_point() -> Vector3:
	while _path_idx < _path.size():
		var wp: Vector3 = _path[_path_idx]
		var is_last: bool = _path_idx == _path.size() - 1
		if is_last or Vector2(wp.x - global_position.x, wp.z - global_position.z).length() > PATH_WAYPOINT_RADIUS:
			return wp
		_path_idx += 1
	return _click_target


## Avîn's arm around someone walking at her left; she cannot run while supporting them.
func set_supporting_left(supporting: bool) -> void:
	_supporting = supporting
	if supporting:
		_escort_walk_t = 0.0
		_escort_pause_left = 0.0
		_escort_next_pause = randf_range(4.5, 7.5)
		_escort_pace = 1.0
	else:
		_escort_pause_left = 0.0
		_escort_pace = 1.0
	if _animator != null:
		_animator.supporting_left = supporting


func is_supporting() -> bool:
	return _supporting


func set_crouched(crouched: bool, instant: bool = false) -> void:
	_crouched = crouched
	if _animator != null:
		if instant:
			_animator.snap_crouch(crouched)
		else:
			_animator.crouched = crouched
	if _cold_breath != null:
		_cold_breath.position.y = 0.92 if crouched else 1.42


func face_point(world_pos: Vector3) -> void:
	var to_t: Vector3 = world_pos - global_position
	to_t.y = 0.0
	if to_t.length_squared() > 0.002:
		_face_target_yaw = atan2(-to_t.x, -to_t.z)
		_face_target_active = true


func is_crouched() -> bool:
	return _crouched


func is_escort_pausing() -> bool:
	return _supporting and _escort_pause_left > 0.0


func get_animator() -> HumanoidAnimator:
	return _animator


func _disable_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_disable_shadows(c)


func set_holding_cira(holding: bool) -> void:
	_holding_cira = holding
	carried_cira.visible = holding
	GameState.set_holding_cira(holding)
	if _animator != null:
		_animator.holding_cira_lamp = holding
		_animator.cira_covered = GameState.is_cira_covered if holding else false
	_apply_cira_visuals(GameState.is_cira_covered)


func toggle_cira_cover() -> void:
	if not _holding_cira or not GameState.can_player_move() or _action_lock_movement:
		return
	AudioManager.play_foley("cloth")
	GameState.set_cira_covered(not GameState.is_cira_covered)


func is_holding_cira() -> bool:
	return _holding_cira


func _on_cira_covered_changed(covered: bool) -> void:
	if not _holding_cira:
		return
	if _animator != null:
		_animator.cira_covered = covered
	_apply_cira_visuals(covered)


func _apply_cira_visuals(covered: bool) -> void:
	if not _holding_cira:
		return
	# Tuck lamp close to chest & dim flame beneath shawl when covered
	carried_cira.position = Vector3(0.14, 1.02, -0.18) if covered else Vector3(0.28, 1.06, -0.36)
	cira_light.omni_range = 2.2 if covered else 9.2


func start_cinematic_walk(target_pos: Vector3, spd: float = 2.2) -> void:
	_clear_click_target()
	_cinematic_target = target_pos
	_cinematic_speed = spd
	_cinematic_walk_active = true


func stop_cinematic_walk() -> void:
	_cinematic_walk_active = false


func play_interaction(
	action_name: String,
	look_at_world_pos: Vector3,
	hold_peak: bool = false,
	lock_movement: bool = true,
	on_midpoint: Callable = Callable(),
	on_finished: Callable = Callable()
) -> void:
	_clear_click_target()
	velocity = Vector3.ZERO
	_on_midpoint_cb = on_midpoint
	_on_finished_cb = on_finished
	_action_lock_movement = lock_movement

	var to_target: Vector3 = look_at_world_pos - global_position
	to_target.y = 0.0
	if to_target.length_squared() > 0.002:
		_face_target_yaw = atan2(-to_target.x, -to_target.z)
		_face_target_active = true

	if _animator != null:
		_animator.play_action(action_name, hold_peak)


func release_interaction_hold() -> void:
	_action_lock_movement = false
	_face_target_active = false
	if _animator != null:
		_animator.release_held_action()


func _on_action_midpoint(_action_name: String) -> void:
	if _animator != null and _animator.is_action_holding():
		_action_lock_movement = false
	if _on_midpoint_cb.is_valid():
		var cb: Callable = _on_midpoint_cb
		_on_midpoint_cb = Callable()
		cb.call()


func _on_action_finished(_action_name: String) -> void:
	_action_lock_movement = false
	_face_target_active = false
	if _on_finished_cb.is_valid():
		var cb: Callable = _on_finished_cb
		_on_finished_cb = Callable()
		cb.call()


func _on_footstep_triggered(run_amount: float) -> void:
	AudioManager.play_footstep(run_amount)
	if _step_dust != null:
		var count: int = 2 if run_amount > 0.35 else 1
		for _i in range(count):
			var off := Vector3(randf_range(-0.14, 0.14), 0.04, randf_range(-0.14, 0.14))
			var xform := Transform3D(Basis.IDENTITY, global_position + off)
			var vel := Vector3(randf_range(-0.22, 0.22), randf_range(0.18, 0.38), randf_range(-0.22, 0.22))
			_step_dust.emit_particle(xform, vel, Color.WHITE, Color.WHITE, GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY)


func set_cold_breath(enabled: bool) -> void:
	if _cold_breath != null:
		_cold_breath.emitting = enabled


## Click-to-move target: a thin, flat, half-transparent grey ring on the ground.
## Deliberately quiet: it only shows where Avîn is heading.
func _create_click_marker() -> void:
	_click_marker = MeshInstance3D.new()
	_click_marker.name = "ClickTargetMarker"
	_click_marker.mesh = _ring_mesh(0.26, 0.32)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.78, 0.78, 0.76, 0.45)
	_click_marker.material_override = mat
	_click_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_click_marker.visible = false
	_click_marker.top_level = true
	add_child(_click_marker)


## Flat ring (annulus) in the XZ plane.
static func _ring_mesh(inner_r: float, outer_r: float) -> ArrayMesh:
	const SEGMENTS: int = 40
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in SEGMENTS:
		var d0 := Vector3(cos(TAU * i / SEGMENTS), 0.0, sin(TAU * i / SEGMENTS))
		var d1 := Vector3(cos(TAU * (i + 1) / SEGMENTS), 0.0, sin(TAU * (i + 1) / SEGMENTS))
		st.add_vertex(d0 * inner_r)
		st.add_vertex(d1 * outer_r)
		st.add_vertex(d0 * outer_r)
		st.add_vertex(d0 * inner_r)
		st.add_vertex(d1 * inner_r)
		st.add_vertex(d1 * outer_r)
	return st.commit()


func _on_prologue_choice_made(choice: String) -> void:
	set_carrying_kelim(choice == "kelim")


func _on_dialogue_state_changed(active: bool) -> void:
	if active:
		_clear_click_target()
		velocity = Vector3.ZERO


func _clear_click_target() -> void:
	_has_click_target = false
	_pending_click_interactable = null
	_click_wants_run = false
	_path_finder = null
	_path = PackedVector3Array()
	_path_idx = 0
	_reset_click_tracking()
	if _click_marker != null:
		_click_marker.visible = false


func _reset_click_tracking() -> void:
	_click_wall_side = 0.0
	_click_best_dist = INF
	_click_stuck_time = 0.0
	_click_blocked_time = 0.0


func _stop_click_at_wall() -> void:
	var near_pending: bool = _pending_click_interactable != null and _nearby_interactables.has(_pending_click_interactable)
	if not near_pending and _try_repath():
		return
	if near_pending:
		var target: Node = _pending_click_interactable
		_clear_click_target()
		velocity.x = 0.0
		velocity.z = 0.0
		if is_instance_valid(target) and GameState.can_player_move() and not _action_lock_movement:
			target.call("trigger_interact")
		return
	_clear_click_target()


func _is_boundary_wall_collision() -> bool:
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider: Object = col.get_collider()
		if collider is Node and (collider as Node).is_in_group("boundary_wall"):
			if absf(col.get_normal().y) < 0.5:
				return true
	return false


## Probes whether stepping sideways along `tangent * side` clears a blocking obstacle
## (true for small props like a campfire ring or boulder; false for long walls/cliffs).
func _is_side_clear(wn: Vector3, tangent: Vector3, side: float) -> bool:
	var space := get_world_3d().direct_space_state
	var origin: Vector3 = global_position + Vector3(0.0, 0.85, 0.0)
	var side_pt: Vector3 = origin + tangent * (side * 1.45)
	var q_side := PhysicsRayQueryParameters3D.create(origin, side_pt)
	q_side.collision_mask = CollisionLayers.OBSTACLE
	q_side.exclude = [get_rid()]
	if not space.intersect_ray(q_side).is_empty():
		return false
	var q_fwd := PhysicsRayQueryParameters3D.create(side_pt, side_pt - wn * 1.25)
	q_fwd.collision_mask = CollisionLayers.OBSTACLE
	q_fwd.exclude = [get_rid()]
	return space.intersect_ray(q_fwd).is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if not GameState.can_player_move() or _action_lock_movement:
		_set_hover_cursor(false)
		return

	if event is InputEventMouseMotion:
		if not GameState.is_mobile():
			_set_hover_cursor(_pick_interactable_at((event as InputEventMouseMotion).position) != null)
		return

	if _holding_cira and event.is_action_pressed("toggle_cira"):
		toggle_cira_cover()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("interact") and _current_interactable != null:
		if _current_interactable.has_method("trigger_interact"):
			_clear_click_target()
			_current_interactable.call("trigger_interact")
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var picked: Node = _pick_interactable_at(mb.position)
			if picked != null:
				_click_interactable(picked)
				get_viewport().set_input_as_handled()
			else:
				_try_click_to_move(mb.position)


## Interact with whatever the HUD prompt shows (clicking the prompt = pressing E).
func interact_with_current() -> void:
	if not GameState.can_player_move() or _action_lock_movement:
		return
	if _current_interactable != null and _current_interactable.has_method("trigger_interact"):
		_clear_click_target()
		_current_interactable.call("trigger_interact")


## The available interactable whose centre lies closest to the click ray, if any
## passes within click_pick_radius. Zones float about a metre off the ground beside
## the person or object they belong to, so a click on that thing picks the zone.
func _pick_interactable_at(screen_pos: Vector2) -> Node:
	var cam: Camera3D = _camera if _camera != null else get_viewport().get_camera_3d()
	if cam == null:
		return null
	var origin: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	var best: Node = null
	var best_dist: float = click_pick_radius
	for candidate in get_tree().get_nodes_in_group("interactable"):
		if not (candidate is Node3D) or not (candidate as Node3D).is_visible_in_tree():
			continue
		if candidate.has_method("is_available") and not bool(candidate.call("is_available")):
			continue
		var p: Vector3 = (candidate as Node3D).global_position
		var along: float = (p - origin).dot(dir)
		if along <= 0.0:
			continue
		var d: float = (p - (origin + dir * along)).length()
		if d < best_dist:
			best_dist = d
			best = candidate
	return best


func _click_interactable(target: Node) -> void:
	if _nearby_interactables.has(target):
		_clear_click_target()
		target.call("trigger_interact")
		return
	var p: Vector3 = (target as Node3D).global_position
	var now_ms: int = Time.get_ticks_msec()
	var is_double_click: bool = (now_ms - _last_click_ms) < 360
	_last_click_ms = now_ms
	_click_target = Vector3(p.x, global_position.y, p.z)
	_has_click_target = true
	_pending_click_interactable = target
	_reset_click_tracking()
	var dist: float = global_position.distance_to(_click_target)
	_click_wants_run = is_double_click or dist >= click_run_distance or Input.is_action_pressed("sprint")
	_click_marker.visible = false
	_repaths_left = PATH_MAX_REPATHS
	_plan_path_to(_click_target)


## Avîn arrived in reach of a clicked interactable: interact as if E was pressed.
func _resolve_pending_click_interaction() -> void:
	if _pending_click_interactable == null:
		return
	if not is_instance_valid(_pending_click_interactable) \
			or (_pending_click_interactable.has_method("is_available") and not bool(_pending_click_interactable.call("is_available"))):
		_clear_click_target()
		return
	if not _nearby_interactables.has(_pending_click_interactable):
		return
	if not GameState.can_player_move() or _action_lock_movement:
		return
	var target_node := _pending_click_interactable as Node3D
	var horiz_dist: float = Vector2(target_node.global_position.x - global_position.x, target_node.global_position.z - global_position.z).length()
	var stuck_close: bool = _has_click_target and Vector2(velocity.x, velocity.z).length() < 0.08
	if horiz_dist > 0.90 and _has_click_target and not stuck_close:
		return
	var target: Node = _pending_click_interactable
	_clear_click_target()
	velocity.x = 0.0
	velocity.z = 0.0
	target.call("trigger_interact")


func _set_hover_cursor(on: bool) -> void:
	if on == _hover_cursor_active:
		return
	_hover_cursor_active = on
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if on else Input.CURSOR_ARROW)


func _exit_tree() -> void:
	_set_hover_cursor(false)


func _try_click_to_move(screen_pos: Vector2) -> void:
	var cam: Camera3D = _camera if _camera != null else get_viewport().get_camera_3d()
	if cam == null:
		return
	var origin: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 140.0)
	query.collision_mask = CollisionLayers.GROUND
	query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var now_ms: int = Time.get_ticks_msec()
	var is_double_click: bool = (now_ms - _last_click_ms) < 360
	_last_click_ms = now_ms

	_click_target = hit["position"]
	_has_click_target = true
	_pending_click_interactable = null
	_reset_click_tracking()
	var dist: float = global_position.distance_to(_click_target)
	_click_wants_run = is_double_click or dist >= click_run_distance or Input.is_action_pressed("sprint")
	_click_marker.global_position = _click_target + Vector3(0.0, 0.05, 0.0)
	_click_marker.visible = true
	_repaths_left = PATH_MAX_REPATHS
	_plan_path_to(_click_target)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.5

	var move_dir: Vector3 = Vector3.ZERO
	var wants_run: bool = false

	if _cinematic_walk_active:
		var to_cin: Vector3 = _cinematic_target - global_position
		to_cin.y = 0.0
		if to_cin.length() > 0.25:
			move_dir = to_cin.normalized()
	elif GameState.can_player_move() and not _action_lock_movement:
		var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if input_vec.length() > 0.05:
			_clear_click_target()
			move_dir = _camera_relative_dir(input_vec)
			wants_run = Input.is_action_pressed("sprint") and not _supporting
		elif _has_click_target and _path_finder != null:
			# Still searching for a way (a few frames at most): stand and wait.
			_step_path_search()
		elif _has_click_target:
			var to_target: Vector3 = _click_target - global_position
			to_target.y = 0.0
			var dist_left: float = to_target.length()
			if dist_left <= click_arrival_radius:
				_clear_click_target()
			else:
				var escort_pausing: bool = is_escort_pausing() or (_supporting and _escort_pace < 0.35)
				var stuck_speed_thresh: float = 0.15 if _supporting else 0.35
				if escort_pausing:
					_click_stuck_time = 0.0
				elif dist_left < _click_best_dist - 0.06:
					_click_best_dist = dist_left
					_click_stuck_time = 0.0
				elif is_on_wall() or Vector2(velocity.x, velocity.z).length() < stuck_speed_thresh:
					_click_stuck_time += delta

				move_dir = to_target / dist_left
				if not _path.is_empty():
					var steer: Vector3 = _path_steer_point() - global_position
					steer.y = 0.0
					if steer.length_squared() > 0.0004:
						move_dir = steer.normalized()
				# Slide cleanly along level boundaries without flip-flopping, and steer
				# around small blocking props (e.g. campfire ring, boulders) on a committed side.
				# (Only without a planned path: a path already goes around them.)
				if is_on_wall() and _path.is_empty():
					var wn: Vector3 = get_wall_normal()
					wn.y = 0.0
					if wn.length_squared() > 0.01:
						wn = wn.normalized()
						var into_wall: float = -move_dir.dot(wn)
						if into_wall > 0.05:
							var tangent := Vector3(-wn.z, 0.0, wn.x)
							var along: float = move_dir.dot(tangent)
							if _is_boundary_wall_collision():
								if absf(along) <= 0.22:
									_stop_click_at_wall()
									move_dir = Vector3.ZERO
								else:
									move_dir = (tangent * signf(along) - wn * 0.12).normalized()
							else:
								if _click_wall_side == 0.0:
									var clear_pos: bool = _is_side_clear(wn, tangent, 1.0)
									var clear_neg: bool = _is_side_clear(wn, tangent, -1.0)
									if clear_pos and not clear_neg:
										_click_wall_side = 1.0
									elif clear_neg and not clear_pos:
										_click_wall_side = -1.0
									elif clear_pos and clear_neg:
										_click_wall_side = -1.0 if along < 0.0 else 1.0
									elif absf(along) <= 0.22:
										_stop_click_at_wall()
										move_dir = Vector3.ZERO
									else:
										move_dir = (tangent * signf(along) - wn * 0.12).normalized()
								if _click_wall_side != 0.0 and _has_click_target:
									move_dir = (move_dir * 0.25 + tangent * _click_wall_side * 0.90).normalized()
				else:
					_click_wall_side = 0.0

				var stuck_limit: float = 0.85 if _supporting else 0.45
				if _has_click_target and not escort_pausing and _click_stuck_time > stuck_limit:
					_stop_click_at_wall()
					move_dir = Vector3.ZERO

				wants_run = _click_wants_run and _has_click_target and dist_left > 1.4 and not _supporting

	var target_base: float = _cinematic_speed if _cinematic_walk_active else (run_speed if wants_run else walk_speed)
	var crouch_mul: float = (0.72 if wants_run else 0.78) if (_crouched and not _cinematic_walk_active) else 1.0
	var escort_cadence: float = 1.0 if _cinematic_walk_active else _update_escort_cadence(delta, move_dir.length() > 0.05)
	var speed: float = target_base * crouch_mul * (1.0 if _cinematic_walk_active else GameState.player_speed_multiplier * escort_cadence)
	var accel: float = 10.5 if move_dir.length() > 0.05 else 12.0
	velocity.x = lerpf(velocity.x, move_dir.x * speed, clampf(delta * accel, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, move_dir.z * speed, clampf(delta * accel, 0.0, 1.0))

	var prev_pos: Vector3 = global_position
	move_and_slide()

	var disp := Vector2(global_position.x - prev_pos.x, global_position.z - prev_pos.z)
	var actual_speed: float = disp.length() / maxf(delta, 0.001)
	var escort_pausing_post: bool = is_escort_pausing() or (_supporting and _escort_pace < 0.35)
	if _has_click_target and _pending_click_interactable == null and is_on_wall() and not escort_pausing_post:
		if actual_speed < (0.12 if _supporting else 0.25):
			_click_blocked_time += delta
			if _click_blocked_time > (0.35 if _supporting else 0.14):
				velocity.x = 0.0
				velocity.z = 0.0
				if not _try_repath():
					_clear_click_target()
		else:
			_click_blocked_time = 0.0
	else:
		_click_blocked_time = 0.0

	var horiz_speed: float = minf(Vector2(velocity.x, velocity.z).length(), actual_speed)
	var prev_yaw: float = visual_root.rotation.y
	if actual_speed > 0.22:
		_face_target_active = false
		var target_yaw: float = atan2(-disp.x, -disp.y)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(delta * rotation_speed, 0.0, 1.0))
	elif move_dir.length() > 0.15 and not _has_click_target:
		# Pressing gently against a barrier: hold steady facing direction without wobbling.
		_face_target_active = false
		var want_yaw: float = atan2(-move_dir.x, -move_dir.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, want_yaw, clampf(delta * 5.0, 0.0, 1.0))
	elif _face_target_active:
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, _face_target_yaw, clampf(delta * 11.0, 0.0, 1.0))

	if _holding_cira and cira_light != null:
		_cira_flicker_t += delta
		var base_e: float = 0.24 if GameState.is_cira_covered else 3.25
		cira_light.light_energy = base_e + sin(_cira_flicker_t * 7.8) * (0.04 if GameState.is_cira_covered else 0.26) + sin(_cira_flicker_t * 14.3) * (0.02 if GameState.is_cira_covered else 0.12)

	if _animator != null:
		var grade: float = 0.0
		if is_on_floor():
			var fwd: Vector3 = -visual_root.global_transform.basis.z
			fwd.y = 0.0
			if fwd.length_squared() > 0.001:
				grade = -get_floor_normal().dot(fwd.normalized())
		_animator.slope_grade = grade
		var yaw_rate: float = angle_difference(prev_yaw, visual_root.rotation.y) / maxf(delta, 0.001)
		_animator.turn_bank = clampf(yaw_rate * 0.22, -1.0, 1.0) if (horiz_speed > 0.45 and not is_on_wall()) else 0.0
		_animator.update_locomotion(delta, horiz_speed, wants_run)

	_refresh_nearest_interactable()
	_resolve_pending_click_interaction()


func _update_escort_cadence(delta: float, is_moving: bool) -> float:
	if not _supporting:
		_escort_pause_left = 0.0
		_escort_pace = 1.0
		return 1.0

	if not is_moving:
		if _escort_pause_left > 0.0:
			_escort_pause_left = maxf(_escort_pause_left - delta, 0.0)
		_escort_pace = move_toward(_escort_pace, 1.0, delta * 2.5)
		return _escort_pace

	# Laboured stretch: she never stops dead on the climb, the pair just slows to a heavy,
	# stooped shuffle and then gradually finds the stride again.
	if _escort_pause_left > 0.0:
		_escort_pause_left = maxf(_escort_pause_left - delta, 0.0)
		_escort_walk_t += delta * 0.35
		_escort_pace = lerpf(_escort_pace, ESCORT_SLOW_PACE, clampf(delta * 2.2, 0.0, 1.0))
		if _escort_pause_left <= 0.0:
			_escort_next_pause = _escort_walk_t + randf_range(5.0, 8.8)
		return _escort_pace

	_escort_walk_t += delta
	if _escort_walk_t >= _escort_next_pause:
		_escort_pause_left = randf_range(1.5, 2.3)
		AudioManager.play_foley("cloth")
		return _escort_pace

	# Irregular, limping uphill cadence: alternating slow hesitation and steadier steps.
	var uneven: float = 0.90 + sin(_escort_walk_t * 2.35) * 0.24 + sin(_escort_walk_t * 1.17 + 1.4) * 0.15 + sin(_escort_walk_t * 4.1) * 0.06
	var target_pace: float = clampf(uneven, 0.55, 1.22)
	# Speeding up again after a slow stretch is gradual; easing off is quicker.
	var rate: float = 1.6 if target_pace > _escort_pace else 4.0
	_escort_pace = lerpf(_escort_pace, target_pace, clampf(delta * rate, 0.0, 1.0))
	return _escort_pace


func _camera_relative_dir(input_vec: Vector2) -> Vector3:
	var cam: Camera3D = _camera if _camera != null else get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(input_vec.x, 0.0, input_vec.y).normalized()
	var cam_basis: Basis = cam.global_transform.basis
	var forward: Vector3 = -cam_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right: Vector3 = cam_basis.x
	right.y = 0.0
	right = right.normalized()
	return (right * input_vec.x - forward * input_vec.y).normalized()


func _on_interact_area_entered(area: Area3D) -> void:
	if area.is_in_group("interactable") and not _nearby_interactables.has(area):
		_nearby_interactables.append(area)
		_refresh_nearest_interactable()


func _on_interact_area_exited(area: Area3D) -> void:
	if _nearby_interactables.has(area):
		_nearby_interactables.erase(area)
		_refresh_nearest_interactable()


func _refresh_nearest_interactable() -> void:
	var best: Node = null
	var best_dist: float = INF
	for candidate in _nearby_interactables:
		if not is_instance_valid(candidate):
			continue
		if candidate.has_method("is_available") and not bool(candidate.call("is_available")):
			continue
		var d: float = global_position.distance_squared_to((candidate as Node3D).global_position)
		if d < best_dist:
			best_dist = d
			best = candidate

	if best != _current_interactable:
		_current_interactable = best
		if _animator != null:
			_animator.set_look_target(_current_interactable as Node3D)
		nearest_interactable_changed.emit(_current_interactable)
