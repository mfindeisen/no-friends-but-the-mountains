extends Node3D
class_name ChapterBase

## Shared base class for chapter controllers (Prologue, Chapter I, Chapter II).
## Holds common scene node references, prop placement, interactable zone wiring,
## NPC idle animation binding, save/restore scaffolding, and gentle foliage sway.

const INTERACTABLE_SCRIPT: Script = preload("res://scripts/prologue/interactable_zone.gd")
## Props placed with _place_prop that collide against a convex hull of their own mesh
## instead of a hand-sized box (any add_blocker box is ignored for them): irregular
## rocks, dry-stone walls, ruins, houses and other solid stonework.
const HULL_COLLIDER_SCENES: PackedStringArray = [
	"res://assets/models/limestone_rock.glb",
	"res://assets/models/dry_stone_wall.glb",
	"res://assets/models/stone_ruin_arch.glb",
	"res://assets/models/tanur_oven.glb",
	"res://assets/models/stone_kani_fountain.glb",
	"res://assets/models/wooden_cart.glb",
	"res://assets/models/kurdish_house.glb",
	"res://assets/models/kurdish_house_stone_tower.glb",
	"res://assets/models/kurdish_house_stone_tower_burned.glb",
	"res://assets/models/kurdish_house_low_hut.glb",
	"res://assets/models/kurdish_house_low_hut_burned.glb",
	"res://assets/models/kurdish_house_terrace.glb",
]

## Convex hull points per Mesh, shared across chapters (prop meshes are cached resources).
static var _hull_cache: Dictionary = {}

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var avin: AvinController = $Avin
@onready var camera_rig: CameraRig = $CameraRig
@onready var dialogue_box: DialogueController = $DialogueBox
@onready var hud: GameHUD = $HUD
@onready var pause_menu: SettingsPauseMenu = $SettingsPauseMenu
@onready var chapter_transition: ChapterTransition = $ChapterTransition
@onready var env_root: Node3D = $EnvironmentRoot

var _ground: GroundKit.Grid = null
var _sway_nodes: Array[Node3D] = []
var _npc_animators: Array[HumanoidAnimator] = []
var _env_time: float = 0.0
## Nodes a chapter only reveals mid-scene (a rekindled fire with its shadowed light,
## steam). They are shown for a few rendered frames behind the title card so the GPU
## compiles their shaders and light/shadow variants there: WebGL keeps no shader cache,
## so otherwise the first reveal stalls the browser for seconds.
var _shader_warmup_nodes: Array[Node3D] = []


func _exit_tree() -> void:
	WorldStyle.clear_cache()


## Runs the chapter's build steps synchronously (direct launch / tests) or across frames
## while SceneFader displays the chapter title card and loading bar.
func _run_chapter_setup(steps: Array[Callable], on_complete: Callable) -> void:
	if not SceneFader.is_loading_chapter():
		for step in steps:
			step.call()
		on_complete.call(false)
		_bake_nav_grid()
		return
	set_process(false)
	if avin != null:
		avin.set_physics_process(false)
	_run_chapter_setup_async(steps, on_complete)


func _run_chapter_setup_async(steps: Array[Callable], on_complete: Callable) -> void:
	var total: int = maxi(steps.size(), 1)
	for i in range(steps.size()):
		if not is_inside_tree():
			return
		steps[i].call()
		SceneFader.report_build_progress(float(i + 1) / float(total))
		await get_tree().process_frame
	if not is_inside_tree():
		return
	on_complete.call(true)
	await _warm_up_hidden_nodes()
	if not is_inside_tree():
		return
	_bake_nav_grid()
	if avin != null:
		avin.velocity = Vector3.ZERO
		avin.set_physics_process(true)
	set_process(true)
	SceneFader.notify_chapter_ready(chapter_transition)


## Bakes the click-to-move grid over the playable area in small slices per physics frame
## (it is usually done while the chapter title card is still up) and hands it to Avîn.
## Until then her local search answers clicks.
func _bake_nav_grid() -> void:
	if avin == null:
		return
	# Bodies added this frame only show up in physics queries after a physics step.
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var grid := NavGrid.create(avin.get_world_3d().direct_space_state, NavGrid.bounds_of_walls(get_tree()),
		NavGrid.dynamic_excludes(get_tree(), [avin.get_rid()]))
	if grid == null:
		return
	while not grid.bake_step(4000):
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	avin.nav_grid = grid


func _warm_up_hidden_nodes() -> void:
	var shown: Array[Node3D] = []
	var started: Array[GPUParticles3D] = []
	for n in _shader_warmup_nodes:
		if not is_instance_valid(n):
			continue
		if not n.visible:
			n.visible = true
			shown.append(n)
		if n is GPUParticles3D and not (n as GPUParticles3D).emitting:
			(n as GPUParticles3D).emitting = true
			started.append(n)
	if shown.is_empty() and started.is_empty():
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	for n in shown:
		if is_instance_valid(n):
			n.visible = false
	for p in started:
		if is_instance_valid(p):
			p.restart()  # clears the warm-up particles
			p.emitting = false


func _wait_sec(seconds: float) -> bool:
	if not is_inside_tree():
		return false
	await get_tree().create_timer(seconds).timeout
	return is_inside_tree()


func _connect_common_signals() -> void:
	avin.set_camera(camera_rig.camera)
	camera_rig.set_target(avin)
	avin.nearest_interactable_changed.connect(_on_nearest_interactable_changed)
	pause_menu.save_requested.connect(_on_save_requested)


func _place_prop(
	packed: PackedScene,
	pos: Vector3,
	rot_deg_y: float = 0.0,
	scale_vec: Vector3 = Vector3.ONE,
	add_blocker: Vector3 = Vector3.ZERO
) -> Node3D:
	var inst := packed.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = rot_deg_y
	inst.scale = scale_vec
	env_root.add_child(inst)
	if HULL_COLLIDER_SCENES.has(packed.resource_path):
		# Collide against the real silhouette instead of a hand-sized box, which either
		# left corners walk-through, sat off-centre or was missing altogether.
		_add_hull_collider(inst)
	elif add_blocker != Vector3.ZERO:
		var sb := StaticBody3D.new()
		sb.collision_layer = CollisionLayers.OBSTACLE
		sb.collision_mask = CollisionLayers.NONE
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = add_blocker
		cs.shape = box
		cs.position = Vector3(0.0, add_blocker.y * 0.5, 0.0)
		sb.add_child(cs)
		inst.add_child(sb)
	return inst


## Gives [param inst] a static OBSTACLE collider per mesh: the convex hull of the mesh,
## with the prop's scale baked into the points (physics shapes don't like non-uniform
## scale). The body hangs under the prop with the scale undone, so it moves and frees
## with it. Hull points are computed once per mesh.
func _add_hull_collider(inst: Node3D) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = CollisionLayers.OBSTACLE
	sb.collision_mask = CollisionLayers.NONE
	var s := inst.scale
	sb.transform = Transform3D(Basis.from_scale(Vector3(1.0 / s.x, 1.0 / s.y, 1.0 / s.z)), Vector3.ZERO)
	_collect_hulls(inst, Transform3D(Basis.from_scale(s), Vector3.ZERO), sb)
	if sb.get_child_count() > 0:
		inst.add_child(sb)
	else:
		sb.free()


func _collect_hulls(node: Node, xf: Transform3D, sb: StaticBody3D) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		var pts: PackedVector3Array = _hull_cache.get(mesh, PackedVector3Array())
		if pts.is_empty():
			var hull := mesh.create_convex_shape(true, false) as ConvexPolygonShape3D
			if hull != null:
				pts = hull.points
				_hull_cache[mesh] = pts
		if not pts.is_empty():
			var shape := ConvexPolygonShape3D.new()
			shape.points = xf * pts
			var cs := CollisionShape3D.new()
			cs.shape = shape
			sb.add_child(cs)
	for child in node.get_children():
		if child is Node3D:
			_collect_hulls(child, xf * (child as Node3D).transform, sb)


func _add_interact_zone(
	zone_name: String,
	pos: Vector3,
	radius: float,
	prompt: String,
	one_shot: bool,
	callback: Callable,
	parent: Node = null
) -> InteractableZone:
	var zone := INTERACTABLE_SCRIPT.new() as InteractableZone
	zone.name = zone_name
	zone.prompt_text = prompt
	zone.one_shot = one_shot
	zone.collision_layer = CollisionLayers.INTERACTABLE
	zone.collision_mask = CollisionLayers.NONE
	zone.position = pos
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = clampf(radius * 0.85, 0.68, 1.25)
	cs.shape = sph
	zone.add_child(cs)
	zone.interacted.connect(callback)
	var target_parent: Node = parent
	if target_parent == null:
		target_parent = get_node_or_null("InteractablesRoot")
	if target_parent == null:
		target_parent = env_root
	target_parent.add_child(zone)
	return zone


func _add_player_trigger(
	trigger_name: String,
	pos: Vector3,
	box_size: Vector3,
	callback: Callable,
	parent: Node = null
) -> Area3D:
	var area := Area3D.new()
	area.name = trigger_name
	area.collision_layer = CollisionLayers.NONE
	area.collision_mask = CollisionLayers.PLAYER
	area.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = box_size
	cs.shape = box
	area.add_child(cs)
	var fired: Array[bool] = [false]
	area.body_entered.connect(func(body: Node3D) -> void:
		if body == avin and not fired[0]:
			fired[0] = true
			callback.call()
	)
	var target_parent: Node = parent if parent != null else env_root
	target_parent.add_child(area)
	return area


func _add_boundary_wall(
	wall_name: String,
	pos: Vector3,
	box_size: Vector3,
	rot_deg_y: float = 0.0,
	parent: Node = null
) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = wall_name
	sb.add_to_group("boundary_wall")
	sb.collision_layer = CollisionLayers.OBSTACLE
	sb.collision_mask = CollisionLayers.NONE
	sb.position = pos
	sb.rotation_degrees.y = rot_deg_y
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = box_size
	cs.shape = box
	sb.add_child(cs)
	var target_parent: Node = parent if parent != null else env_root
	target_parent.add_child(sb)
	return sb


func _attach_npc_animator(npc_node: Node3D, style: String) -> HumanoidAnimator:
	var anim := HumanoidAnimator.new()
	anim.name = "NpcAnimator"
	anim.npc_idle_style = style
	npc_node.add_child(anim)
	anim.bind_to_model(npc_node)
	anim.set_look_target(avin)
	_npc_animators.append(anim)
	return anim


func _on_nearest_interactable_changed(interactable: Node) -> void:
	if interactable != null and interactable.has_method("get_prompt_text"):
		hud.show_interact_prompt(String(interactable.call("get_prompt_text")))
	else:
		hud.hide_interact_prompt()


func _on_save_requested() -> void:
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, false)


func _restore_player_transform(saved: Dictionary, fallback_pos: Vector3, ground_y: Callable) -> void:
	var pos_arr: Variant = saved.get("player_pos", [])
	if pos_arr is Array and pos_arr.size() >= 3:
		var px: float = float(pos_arr[0])
		var pz: float = float(pos_arr[2])
		var py: float = maxf(float(pos_arr[1]), float(ground_y.call(px, pz)) + 0.15)
		avin.global_position = Vector3(px, py, pz)
	else:
		avin.global_position = fallback_pos
	avin.visual_root.rotation.y = float(saved.get("player_yaw", 0.0))


func _restore_objective(fallback_objective: String) -> void:
	if GameState.current_objective != "":
		GameState.set_objective(GameState.current_objective)
	else:
		GameState.set_objective(fallback_objective)


func _update_npc_idles(delta: float) -> void:
	for anim in _npc_animators:
		anim.update_npc_idle(delta)


func _update_foliage_sway(
	time: float,
	speed: float = 1.45,
	phase_step: float = 0.7,
	amplitude: float = 0.025
) -> void:
	for i in range(_sway_nodes.size()):
		var n: Node3D = _sway_nodes[i]
		if is_instance_valid(n):
			n.rotation.z = sin(time * speed + float(i) * phase_step) * amplitude
