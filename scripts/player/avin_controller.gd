extends CharacterBody3D
class_name AvinController

## Player controller for Avin: camera-relative WASD/Arrow movement,
## Click-to-Move via ground raycast, subtle walk motion, carried kelim visual,
## and contextual interaction detection.

signal nearest_interactable_changed(interactable: Node)

@export var base_move_speed: float = 4.4
@export var rotation_speed: float = 9.0
@export var gravity: float = 18.0
@export var click_arrival_radius: float = 0.35

@onready var visual_root: Node3D = $VisualRoot
@onready var carried_kelim: Node3D = $VisualRoot/CarriedKelim
@onready var interact_area: Area3D = $InteractArea

var _camera: Camera3D = null
var _has_click_target: bool = false
var _click_target: Vector3 = Vector3.ZERO
var _click_marker: MeshInstance3D = null

var _walk_cycle: float = 0.0
var _step_timer: float = 0.0
var _nearby_interactables: Array[Node] = []
var _current_interactable: Node = null


func _ready() -> void:
	carried_kelim.visible = GameState.prologue_choice == "kelim"
	GameState.prologue_choice_made.connect(_on_prologue_choice_made)
	GameState.dialogue_state_changed.connect(_on_dialogue_state_changed)
	GameState.inventory_toggled.connect(_on_dialogue_state_changed)
	interact_area.area_entered.connect(_on_interact_area_entered)
	interact_area.area_exited.connect(_on_interact_area_exited)
	_create_click_marker()


func set_camera(cam: Camera3D) -> void:
	_camera = cam


func _create_click_marker() -> void:
	_click_marker = MeshInstance3D.new()
	_click_marker.name = "ClickTargetMarker"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.24
	torus.outer_radius = 0.32
	_click_marker.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#F2A93B")
	mat.emission_enabled = true
	mat.emission = Color("#E85D22")
	mat.emission_energy_multiplier = 1.4
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = 0.75
	_click_marker.material_override = mat
	_click_marker.visible = false
	_click_marker.top_level = true
	add_child(_click_marker)


func _on_prologue_choice_made(choice: String) -> void:
	carried_kelim.visible = (choice == "kelim")


func _on_dialogue_state_changed(active: bool) -> void:
	if active:
		_clear_click_target()
		velocity = Vector3.ZERO


func _clear_click_target() -> void:
	_has_click_target = false
	if _click_marker != null:
		_click_marker.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not GameState.can_player_move():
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
			_try_click_to_move(mb.position)


func _try_click_to_move(screen_pos: Vector2) -> void:
	var cam: Camera3D = _camera if _camera != null else get_viewport().get_camera_3d()
	if cam == null:
		return
	var origin: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 120.0)
	query.collision_mask = 1 # Ground / walkable terrain layer
	query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	_click_target = hit["position"]
	_has_click_target = true
	_click_marker.global_position = _click_target + Vector3(0.0, 0.06, 0.0)
	_click_marker.visible = true


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.5

	var move_dir: Vector3 = Vector3.ZERO

	if GameState.can_player_move():
		var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if input_vec.length() > 0.05:
			_clear_click_target()
			move_dir = _camera_relative_dir(input_vec)
		elif _has_click_target:
			var to_target: Vector3 = _click_target - global_position
			to_target.y = 0.0
			if to_target.length() <= click_arrival_radius:
				_clear_click_target()
			else:
				move_dir = to_target.normalized()

	var speed: float = base_move_speed * GameState.player_speed_multiplier
	velocity.x = lerpf(velocity.x, move_dir.x * speed, clampf(delta * 10.0, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, move_dir.z * speed, clampf(delta * 10.0, 0.0, 1.0))

	move_and_slide()

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if horiz_speed > 0.15:
		var target_yaw: float = atan2(-velocity.x, -velocity.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(delta * rotation_speed, 0.0, 1.0))
		_walk_cycle += delta * (7.2 if GameState.player_speed_multiplier > 0.9 else 5.6)
		visual_root.position.y = absf(sin(_walk_cycle)) * 0.055
		visual_root.rotation.z = sin(_walk_cycle) * 0.032
		_step_timer -= delta
		if _step_timer <= 0.0:
			AudioManager.play_footstep()
			_step_timer = 0.36 if GameState.player_speed_multiplier > 0.9 else 0.46
	else:
		visual_root.position.y = lerpf(visual_root.position.y, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		visual_root.rotation.z = lerpf(visual_root.rotation.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		_step_timer = 0.08

	_refresh_nearest_interactable()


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
		nearest_interactable_changed.emit(_current_interactable)
