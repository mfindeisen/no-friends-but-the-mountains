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

## Sun/moon shadows (see tools/perf_probe.gd: shadow passes were most of the draw calls).
## Two cascades over this distance from the camera cover everything the follow camera
## frames; farther shadows are lost in the pixel look anyway.
const SUN_SHADOW_MAX_DISTANCE: float = 60.0
## Set meshes smaller than this (longest side of their world box, metres) cast no shadow:
## at the art resolution their shadow is a pixel or two, but each one costs a draw call
## per cascade. Characters (group "characters", the player) always keep theirs.
const SMALL_CASTER_SIZE: float = 1.0

## Omni/spot lights fade out between these distances from the camera and are skipped
## beyond: the follow camera frames about 25 m around Avîn from ~18 m away, so farther
## lights only light ground off screen (their flames and glow meshes stay visible).
const LIGHT_FADE_BEGIN: float = 40.0
const LIGHT_FADE_LENGTH: float = 12.0
## Light shadows (each omni shadow renders six cube faces) only this close to the camera
## (Forward+ / Mobile; the browser build has none, see _tune_light).
const LIGHT_SHADOW_FADE: float = 30.0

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
## Draws the static set in bulk once the chapter is built (see StaticBatcher); null in
## the voxel test look or when batching is off.
var _static_batcher: StaticBatcher = null
## Merged shadow-only casters per cell on top of the static set (fewer shadow-pass draws).
var _shadow_proxies: ShadowProxies = null
## Draws each character as one skinned mesh (see CharacterBatcher); null in the voxel
## test look or when it is off.
var _character_batcher: CharacterBatcher = null
## Browser build: CPU twins for the small GPU particle systems.
var _particle_twins: ParticleTwins = null


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_tune_light):
		get_tree().node_added.disconnect(_tune_light)
	if get_tree().node_added.is_connected(_on_particles_added):
		get_tree().node_added.disconnect(_on_particles_added)
	WorldStyle.clear_cache()
	SurfaceMerger.clear_cache()


## Runs the chapter's build steps synchronously (direct launch / tests) or across frames
## while SceneFader displays the chapter title card and loading bar.
func _run_chapter_setup(steps: Array[Callable], on_complete: Callable) -> void:
	steps.append(func() -> void:
		# After WorldStyle (each chapter's last build step): one skinned mesh per
		# character, then fewer surfaces per mesh for everything else.
		_character_batcher = CharacterBatcher.batch_tree(self)
		SurfaceMerger.merge_tree(self))
	if not SceneFader.is_loading_chapter():
		for step in steps:
			step.call()
		on_complete.call(false)
		_tune_shadows()
		_batch_static_set()
		_twin_particles()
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
	_tune_shadows()
	_batch_static_set()
	_twin_particles()
	await _warm_up_hidden_nodes()
	if not is_inside_tree():
		return
	_bake_nav_grid()
	if avin != null:
		avin.velocity = Vector3.ZERO
		avin.set_physics_process(true)
	set_process(true)
	SceneFader.notify_chapter_ready(chapter_transition)


func _tune_shadows() -> void:
	for n in find_children("*", "DirectionalLight3D", true, false):
		var dl := n as DirectionalLight3D
		dl.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		dl.directional_shadow_max_distance = SUN_SHADOW_MAX_DISTANCE
	_drop_small_casters(self)
	for n in find_children("*", "Light3D", true, false):
		_tune_light(n)
	# Lights built later (a fire rekindled mid-scene, carried lanterns) get the same.
	if not get_tree().node_added.is_connected(_tune_light):
		get_tree().node_added.connect(_tune_light)


func _tune_light(node: Node) -> void:
	if not (node is OmniLight3D or node is SpotLight3D):
		return
	if not is_ancestor_of(node) or node.get_viewport() != get_viewport():
		return
	var l := node as Light3D
	l.distance_fade_enabled = true
	l.distance_fade_begin = LIGHT_FADE_BEGIN
	l.distance_fade_length = LIGHT_FADE_LENGTH
	l.distance_fade_shadow = LIGHT_SHADOW_FADE
	# Browser build (Compatibility renderer): omni/spot shadows were ~13 ms of a ~60 ms
	# Prologue frame (tools/perf_probe.gd --ablate) for shadows barely visible in the
	# pixel look, so lights there go without, as the searchlight already does.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		l.shadow_enabled = false


func _drop_small_casters(node: Node) -> void:
	if node is CharacterBody3D or node.is_in_group("characters") or node is SubViewport:
		return
	if node is GeometryInstance3D and not (node is MultiMeshInstance3D):
		var gi := node as GeometryInstance3D
		if gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			var box: AABB = gi.global_transform * gi.get_aabb()
			if box.size[box.get_longest_axis_index()] < SMALL_CASTER_SIZE:
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_drop_small_casters(c)


## After the build and the shadow tuning (which still changes cast_shadow on set meshes):
## the static set is drawn in bulk from here on.
func _batch_static_set() -> void:
	if is_instance_valid(_static_batcher):
		return
	_static_batcher = StaticBatcher.batch(self, _sway_nodes)
	_shadow_proxies = ShadowProxies.build(self, _sway_nodes, _static_batcher)


## Browser build: small particle systems drawn by CPU twins (before the warm-up, so the
## twins' shaders compile there too); systems made later get one once configured.
func _twin_particles() -> void:
	if is_instance_valid(_particle_twins):
		return
	_particle_twins = ParticleTwins.build(self)
	if _particle_twins != null and not get_tree().node_added.is_connected(_on_particles_added):
		get_tree().node_added.connect(_on_particles_added)


func _on_particles_added(node: Node) -> void:
	if node is GPUParticles3D and is_instance_valid(_particle_twins) and is_ancestor_of(node):
		_particle_twins.adopt.call_deferred(node)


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
	var warmed: Array[Node3D] = []
	for n in _shader_warmup_nodes:
		if not is_instance_valid(n):
			continue
		# Nodes that know how to look "in use" (a lit flare) show themselves.
		if n.has_method("warm_up"):
			n.call("warm_up", true)
			warmed.append(n)
			continue
		if not n.visible:
			n.visible = true
			shown.append(n)
		if n is GPUParticles3D and not (n as GPUParticles3D).emitting:
			(n as GPUParticles3D).emitting = true
			started.append(n)
	for i in 3:
		await RenderingServer.frame_post_draw
	await _warm_up_light_variants()
	for n in shown:
		if is_instance_valid(n):
			n.visible = false
	for n in warmed:
		if is_instance_valid(n):
			n.call("warm_up", false)
	for p in started:
		if is_instance_valid(p):
			ParticleTwins.restart(p)  # clears the warm-up particles
			p.emitting = false


## Browser build (Compatibility renderer): a material's shader is compiled once per
## combination of light kinds touching the object (none / omni / spot / both), on the frame
## that combination is first drawn, and the browser compiles slowly: an illumination
## flare's spot light opening over the village stalled frames for ~140 ms, again for every
## shader it reached. So while loading, the whole set is drawn once from above with each
## combination: a spot light over everything on and off, the set's own lights on and off,
## inside and beyond the sun's shadow distance.
func _warm_up_light_variants() -> void:
	if RenderingServer.get_current_rendering_method() != "gl_compatibility" or not is_inside_tree():
		return
	var bounds := AABB()
	var any: bool = false
	for n in find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var box: AABB = g.global_transform * g.get_aabb()
		bounds = bounds.merge(box) if any else box
		any = true
	if not any:
		return
	var c: Vector3 = bounds.get_center()
	var above := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(c.x, bounds.end.y + 100.0, c.z))
	var cam := Camera3D.new()
	cam.name = "WarmUpCamera"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(bounds.size.x, bounds.size.z) * 1.1
	cam.near = 0.05
	cam.far = bounds.size.y + 300.0
	add_child(cam)
	cam.global_transform = above
	var spot := SpotLight3D.new()
	spot.name = "WarmUpSpot"
	add_child(spot)
	spot.global_transform = above
	spot.spot_angle = 89.0
	spot.spot_range = bounds.size.length() + 300.0
	spot.light_energy = 0.01
	spot.shadow_enabled = false
	spot.distance_fade_enabled = false # after add_child: _tune_light turned it on
	# The set's own lights, kept lit from the camera far above (their distance fade).
	var lights: Array[Light3D] = []
	var kept: Dictionary = {}
	for n in find_children("*", "Light3D", true, false):
		if n == spot or n is DirectionalLight3D or not (n as Light3D).is_visible_in_tree():
			continue
		var l := n as Light3D
		lights.append(l)
		kept[l] = l.distance_fade_enabled
		l.distance_fade_enabled = false
	var overlay: Node = get_node_or_null("CozyStyleOverlay")
	var prev_cam: Camera3D = get_viewport().get_camera_3d()
	if overlay != null and overlay.get("_world_view") != null and get_viewport().disable_3d:
		overlay.set("warm_up_camera", cam)
	else:
		cam.make_current()
	# Objects inside the sun's shadow distance draw with other shader variants than those
	# beyond it: once with the whole set inside, once as it is.
	var suns: Array[DirectionalLight3D] = []
	var sun_dist: Dictionary = {}
	for n in find_children("*", "DirectionalLight3D", true, false):
		var dl := n as DirectionalLight3D
		if dl.shadow_enabled and dl.is_visible_in_tree():
			suns.append(dl)
			sun_dist[dl] = dl.directional_shadow_max_distance
	for far_shadows in [true, false]:
		for dl in suns:
			dl.directional_shadow_max_distance = cam.far + 100.0 if far_shadows else sun_dist[dl]
		for combo in [[true, true], [true, false], [false, true], [false, false]]:
			spot.visible = combo[0]
			for l in lights:
				if is_instance_valid(l):
					l.visible = combo[1]
			for i in 2:
				await RenderingServer.frame_post_draw
	for dl in suns:
		if is_instance_valid(dl):
			dl.directional_shadow_max_distance = sun_dist[dl]
	for l in lights:
		if is_instance_valid(l):
			l.visible = true
			l.distance_fade_enabled = kept[l]
	if overlay != null and is_instance_valid(overlay):
		overlay.set("warm_up_camera", null)
	if prev_cam != null and is_instance_valid(prev_cam) and not prev_cam.current:
		prev_cam.make_current()
	spot.queue_free()
	cam.queue_free()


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
	dialogue_box.node_started.connect(_on_dialogue_node_started_frame)
	dialogue_box.line_cue.connect(_on_dialogue_line_cue)


## Sounds that belong to a dialogue line ("cue" in the dialogue files).
func _on_dialogue_line_cue(cue: String) -> void:
	match cue:
		"hum":
			AudioManager.play_hum(_speaker_node("Bapîr Hesen"))
		"hum_short":
			AudioManager.play_hum(_speaker_node("Bapîr Hesen"), 6.5)
		"breath":
			AudioManager.play_voice("breath", _speaker_node("Dayê"), Vector3(0.0, 1.3, 0.0))


## The character model of a speaker in this scene (by node name, see CameraRig).
func _speaker_node(speaker: String) -> Node3D:
	for n in get_tree().get_nodes_in_group("characters"):
		if n is Node3D and (n as Node3D).is_visible_in_tree() and CameraRig._speaker_of(n) == speaker:
			return n as Node3D
	return avin


## Each dialogue node brings the camera in to the people talking (CameraRig conversation
## shot). Deferred, so the chapter's own reactions to the node (turning, sitting) come first.
func _on_dialogue_node_started_frame(_node_id: String) -> void:
	if dialogue_box.current_camera() == "wide":
		camera_rig.hold_wide()
		return
	camera_rig.frame_conversation.call_deferred(dialogue_box.current_speakers())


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


func _attach_npc_animator(npc_node: Node3D, style: String, seated: bool = false) -> HumanoidAnimator:
	var anim := HumanoidAnimator.new()
	anim.name = "NpcAnimator"
	anim.npc_idle_style = style
	anim.npc_seated = seated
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
