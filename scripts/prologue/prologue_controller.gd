extends ChapterBase
class_name PrologueController

## Act 0 — Prologue: The Village (1988)
## Authentic stepped Hawraman / Zagros mountain village escape corridor using
## 4 distinct Kurdish house types, towering Zagros mountain ranges, burning roofs,
## illumination flares over the gorge, fleeing villagers, and the Doorstep Choice.

const CUTAWAY_SHADER: Shader = preload("res://assets/shaders/occlusion_cutaway.gdshader")
const FIRE_SCENE: PackedScene = preload("res://scenes/prologue/FireEmitter.tscn")
const VILLAGER_SCENE: PackedScene = preload("res://scenes/characters/FleeingVillager.tscn")
const FLARE_SCRIPT: Script = preload("res://scripts/prologue/illumination_flare.gd")
## Where Mam Rostem's burning roof comes down across the lane once Avîn has passed
## (AlleyFireTrigger): from then on the doorstep is out of reach.
const COLLAPSE_Z: float = -7.4
## Where Dapîr Gulê sits against the courtyard wall, halfway up the lane (metres off the
## route, z), and where her grandchildren stand by her (Hêvî at her shoulder, Azad at her feet).
const GULE_SIT := Vector2(-4.25, -15.6)
const GULE_KIDS: Array[Vector2] = [Vector2(-3.95, -14.75), Vector2(-2.55, -16.35)]
## Deep inside the rocky mountain passage, the three climb up the spur toward the high plateau ahead.
const GULE_CREST: Array[Vector2] = [Vector2(0.1, -65.0), Vector2(0.0, -74.0), Vector2(0.2, -84.0), Vector2(-1.4, -95.0)]
## Where Dapîr's own climb ends (z): just short of the pass exit.
const GULE_ROUTE_END: float = -73.5
## The farewell below the crest: Avîn past FAREWELL_Z with Dapîr Gulê within FAREWELL_RANGE.
const FAREWELL_Z: float = -62.5
const FAREWELL_RANGE: float = 4.0
## At the pass exit the three count as with Avîn within this distance (flat metres).
const WAIT_RANGE: float = 7.0
## Illumination flares. The first is fired as Avîn climbs past FLARE_TRIGGER_Z; the next
## FLARE_CHAIN_DELAY seconds later, so it opens while the first is guttering out.
## Each opens FLARE_AHEAD metres ahead of Avîn, between the camera's view direction and
## straight uphill, at about the camera's own height: with the camera's upward glance,
## Avîn at the bottom of the frame and the flare at the top fit into the 38° view.
const FLARE_TRIGGER_Z: float = -24.0
const FLARE_COUNT: int = 2
const FLARE_CHAIN_DELAY: float = 24.0
const FLARE_AHEAD: Array[float] = [13.0, 25.0]
const FLARE_GLANCE: Array[float] = [7.5, 5.0]
## Minimum height of the opening chute over the ground below it (m).
## It sinks about 8 m while it burns and should still go out well above the ground.
const FLARE_MIN_CLEARANCE: float = 14.0
## The helicopter, never seen: its rotors circle high over the gorge, echoing off the walls.
const HELI_ORBIT_CENTER := Vector3(-14.0, 26.0, -52.0)
const HELI_ORBIT_RADIUS: float = 22.0
const HELI_ORBIT_SPEED: float = 0.05

@onready var moon_light: DirectionalLight3D = $MoonLight
@onready var fires_root: Node3D = $FiresRoot
@onready var villagers_root: Node3D = $VillagersRoot
@onready var triggers_root: Node3D = $TriggersRoot

var _doorstep_kelim_node: Node3D = null
var _doorstep_photo_node: Node3D = null
var _doorstep_light: OmniLight3D = null
var _doorstep_zone: InteractableZone = null
var _pass_reached: bool = false
var _escort: GrandmotherEscort = null
var _farewell_done: bool = false
var _helicopter: Node3D = null
var _heli_t: float = 0.0
## Eyes used to the flare's glare: the night looks darker for a moment after it (1 = normal).
var _night_dim: float = 1.0
var _way_back_closed: bool = false
## Burning house nodes kept so roof/window fires and the animated roof collapse align
## directly in each house's local space.
var _burning_houses: Dictionary = {}
var _alley_cutaway_mats: Array[ShaderMaterial] = []
var _drifting_ash: GPUParticles3D = null
var _roof_collapsed: bool = false
var _tower_roof_parts: Dictionary = {}
var _tower_roof_fire: FireEmitter = null
var _tower_window_fires: Array[FireEmitter] = []
## The illumination flares, built while loading and waiting for _fire_flare.
var _flares: Array[IlluminationFlare] = []


func _ready() -> void:
	var is_loading: bool = GameState.has_pending_load()
	if not is_loading:
		GameState.reset_prologue()

	var steps: Array[Callable] = PrologueSetBuilder.build_steps(self)
	steps.append(func() -> void:
		_build_fires()
		_build_helicopter())
	steps.append(func() -> void:
		_build_fleeing_villagers()
		_build_stranded_villagers())
	steps.append(func() -> void:
		_build_grandmother_escort()
		_build_story_triggers())
	steps.append(func() -> void: WorldStyle.stylize(self))
	steps.append(_build_flares)
	_run_chapter_setup(steps, _finalize_ready.bind(is_loading))


func _finalize_ready(managed_by_fader: bool, is_loading: bool) -> void:
	_connect_common_signals()
	dialogue_box.choice_selected.connect(_on_dialogue_choice_selected)
	dialogue_box.dialogue_finished.connect(_on_dialogue_finished)
	chapter_transition.opening_card_finished.connect(_on_opening_card_finished)
	chapter_transition.continue_requested.connect(_on_continue_to_chapter1)

	AudioManager.start_prologue_ambience()
	AudioManager.set_prologue_mix(0.6, 0.4)

	if is_loading:
		var saved: Dictionary = GameState.consume_pending_load()
		_restore_loaded_state(saved)
	else:
		avin.global_position = Vector3(0.0, slope_y(8.0) + 0.15, 8.0)
		if not managed_by_fader:
			chapter_transition.play_opening_card()
	camera_rig.set_target(avin)


func _restore_loaded_state(saved: Dictionary) -> void:
	_restore_player_transform(
		saved,
		Vector3(0.0, slope_y(8.0) + 0.15, 8.0),
		func(_x: float, z: float) -> float: return slope_y(z)
	)

	if GameState.prologue_choice == "kelim":
		if _doorstep_kelim_node != null:
			_doorstep_kelim_node.visible = false
		if _doorstep_zone != null:
			_doorstep_zone.available = false
		avin.set_carrying_kelim(true)
	elif GameState.prologue_choice == "photograph":
		if _doorstep_photo_node != null:
			_doorstep_photo_node.visible = false
		if _doorstep_zone != null:
			_doorstep_zone.available = false
		avin.set_carrying_kelim(false)
	else:
		avin.set_carrying_kelim(false)

	_restore_objective("Flee uphill through the burning village toward the mountain pass.")
	if avin.global_position.z < -4.0:
		_collapse_tower_roof(false)
	if avin.global_position.z < -10.5:
		_close_the_way_back(false)

	_restore_escort_state()


func _restore_escort_state() -> void:
	match GameState.prologue_escort:
		"escorting":
			_escort.resume_escort()
			if _doorstep_zone != null:
				_doorstep_zone.available = false
		"done":
			_farewell_done = true
			_escort.queue_free()
			_escort = null
		_:
			# Saved between her plea and the first steps (Avîn already past the plea
			# trigger): ask again. A save from before this scene existed, far up the
			# alley, simply never meets her.
			var z: float = avin.global_position.z
			if z < -20.0:
				GameState.prologue_escort = "done"
				_escort.queue_free()
				_escort = null
			elif z < -12.8:
				_on_grandmother_plea.call_deferred()


## The escape route's centre line: x = 0 across the family courtyard, then an unpaved lane
## winding up through the village (a soft S, east then west, between the compounds and
## orchards), then a wider S through the limestone defile (east, then back west) that
## returns to x = 0 at the pass mouth. Everything along the way (houses, walls, triggers,
## villagers, Dapîr Gulê) is placed relative to it: see PrologueSetBuilder._on_trail.
const VILLAGE_CURVE_TOP: float = 1.0
const VILLAGE_CURVE_AMP: float = 2.6
const PASS_CURVE_TOP: float = -35.0
const PASS_CURVE_END: float = -84.0
const PASS_CURVE_AMP: float = 4.1


static func path_x(z: float) -> float:
	if z >= VILLAGE_CURVE_TOP or z <= PASS_CURVE_END:
		return 0.0
	# sin(PI u) eases both ends in, so each S leaves and rejoins x = 0 without a kink.
	if z >= PASS_CURVE_TOP:
		var uv: float = (VILLAGE_CURVE_TOP - z) / (VILLAGE_CURVE_TOP - PASS_CURVE_TOP)
		return sin(uv * TAU) * sin(uv * PI) * VILLAGE_CURVE_AMP
	var u: float = (PASS_CURVE_TOP - z) / (PASS_CURVE_TOP - PASS_CURVE_END)
	return sin(u * TAU) * sin(u * PI) * PASS_CURVE_AMP


## Yaw (degrees, about +Y) that turns something laid out for the straight lane to follow
## the route at z: add it to a house's or wall's rotation.
static func path_heading_deg(z: float) -> float:
	var dxdz: float = (path_x(z + 0.25) - path_x(z - 0.25)) / 0.5
	return rad_to_deg(atan(dxdz))


static func slope_y(z: float) -> float:
	if z >= 2.0:
		return 0.0
	if z >= -54.0:
		return (2.0 - z) * 0.175
	var pass_base: float = 56.0 * 0.175
	if z >= -86.0:
		return pass_base + (-54.0 - z) * 0.115
	return pass_base + 32.0 * 0.115


func _build_fires() -> void:
	# 1. Courtyard right low hut (half-collapsed roof cavity + front & side window flames)
	if _burning_houses.has("courtyard_hut"):
		var hut: Node3D = _burning_houses["courtyard_hut"]
		_attach_roof_fire(hut, Vector3(0.22, 2.48, -0.18), 7.5, 18.0, 1.05, false)
		_attach_window_fire(hut, Vector3(0.92, 1.68, -1.78), Vector3(0.0, 0.0, -1.0), Vector2(0.60, 0.68), 3.4, 9.5, 0.72)
		_attach_window_fire(hut, Vector3(-2.33, 1.72, 0.15), Vector3(-1.0, 0.0, 0.0), Vector2(0.54, 0.62), 2.4, 7.5, 0.58)

	# 2. First left stone tower (roof starts cracked & smoking, then collapses live as Avîn walks past!)
	if _burning_houses.has("alley_tower"):
		var tower: Node3D = _burning_houses["alley_tower"]
		_tower_roof_fire = _attach_roof_fire(tower, Vector3(0.05, 4.65, -0.12), 5.6, 18.0, 1.15, true, true)
		_tower_window_fires = [
			_attach_window_fire(tower, Vector3(-0.85, 3.82, -1.72), Vector3(0.0, 0.0, -1.0), Vector2(0.60, 0.74), 4.2, 11.0, 0.78),
			_attach_window_fire(tower, Vector3(0.88, 3.82, -1.72), Vector3(0.0, 0.0, -1.0), Vector2(0.60, 0.74), 4.0, 11.0, 0.74),
			_attach_window_fire(tower, Vector3(1.05, 1.55, -2.00), Vector3(0.0, 0.0, -1.0), Vector2(0.46, 0.50), 2.2, 7.0, 0.50),
		]
		_build_collapsible_tower_roof(tower)

	# 3. Mid-alley right low hut (half-collapsed roof + front window fire)
	if _burning_houses.has("mid_hut"):
		var mhut: Node3D = _burning_houses["mid_hut"]
		_attach_roof_fire(mhut, Vector3(0.22, 2.48, -0.18), 9.0, 22.0, 1.30, true, true)
		_attach_window_fire(mhut, Vector3(0.92, 1.68, -1.78), Vector3(0.0, 0.0, -1.0), Vector2(0.60, 0.68), 3.8, 10.5, 0.75)

	# 4. Upper-lane left low hut beside Dapîr Gulê's wall (roof well alight, both windows)
	if _burning_houses.has("upper_hut"):
		var uhut: Node3D = _burning_houses["upper_hut"]
		_attach_roof_fire(uhut, Vector3(0.22, 2.48, -0.18), 8.0, 20.0, 1.22, false)
		_attach_window_fire(uhut, Vector3(0.92, 1.68, -1.78), Vector3(0.0, 0.0, -1.0), Vector2(0.60, 0.68), 3.6, 10.5, 0.74)
		_attach_window_fire(uhut, Vector3(-2.33, 1.72, 0.15), Vector3(-1.0, 0.0, 0.0), Vector2(0.54, 0.62), 2.6, 8.0, 0.6)
		_build_charred_roof_debris(uhut, Vector3(0.22, 2.48, -0.18))

	# 5. Hut up on the western hillside (half-collapsed roof, glowing front window)
	if _burning_houses.has("hill_hut"):
		var hhut: Node3D = _burning_houses["hill_hut"]
		_attach_roof_fire(hhut, Vector3(0.22, 2.48, -0.18), 9.5, 24.0, 1.45, false, true)
		_attach_window_fire(hhut, Vector3(0.92, 1.68, -1.78), Vector3(0.0, 0.0, -1.0), Vector2(0.60, 0.68), 3.8, 12.0, 0.78)

	# Ground-level fires: courtyard tanûr & burning rubble beside the overturned cart
	var ground_fires: Array[Dictionary] = [
		{"pos": Vector3(3.5, slope_y(5.8) + 1.0, 5.8),      "energy": 2.4, "range": 7.5,  "scale": 0.4,  "shadow": false},
		{"pos": Vector3(-2.6 + path_x(-28.0), slope_y(-28.0) + 0.5, -28.0), "energy": 4.2, "range": 12.0, "scale": 0.65, "shadow": false},
	]
	for spec in ground_fires:
		var f := FIRE_SCENE.instantiate() as FireEmitter
		f.position = spec["pos"]
		f.base_energy = spec["energy"]
		f.light_range = spec["range"]
		f.fire_scale = spec["scale"]
		f.cast_shadows = spec["shadow"]
		fires_root.add_child(f)


func _attach_roof_fire(
	house: Node3D,
	local_pos: Vector3,
	energy: float,
	light_range: float,
	scale_f: float,
	shadow: bool,
	with_sound: bool = false
) -> FireEmitter:
	var f := FIRE_SCENE.instantiate() as FireEmitter
	f.position = local_pos
	f.base_energy = energy
	f.light_range = light_range
	f.fire_scale = scale_f
	f.cast_shadows = shadow
	house.add_child(f)
	if with_sound:
		f.add_sound(0.0, 34.0)
	return f


func _attach_window_fire(
	house: Node3D,
	local_pos: Vector3,
	outward: Vector3,
	win_size: Vector2,
	energy: float,
	light_range: float,
	scale_f: float
) -> FireEmitter:
	var f := FIRE_SCENE.instantiate() as FireEmitter
	f.position = local_pos
	f.window_mode = true
	f.outward_dir = outward
	f.window_size = win_size
	f.base_energy = energy
	f.light_range = light_range
	f.fire_scale = scale_f
	f.cast_shadows = false
	house.add_child(f)
	return f


## Charred broken dar beams & scorched earthen chunks on an intact house's burning roof.
func _build_charred_roof_debris(house: Node3D, center: Vector3) -> void:
	var root := Node3D.new()
	root.name = "CharredRoofDebris"
	root.position = center
	house.add_child(root)

	var wood := StandardMaterial3D.new()
	wood.resource_name = "Mat_CharredTimber"
	wood.albedo_color = Color("#261D18")
	wood.emission_enabled = true
	wood.emission = Color("#8A2E0A")
	wood.emission_energy_multiplier = 0.45

	var earth := StandardMaterial3D.new()
	earth.resource_name = "Mat_ScorchedEarth"
	earth.albedo_color = Color("#3D322B")
	earth.roughness = 0.98

	root.add_child(_beam(2.6, 0.085, wood, Vector3(-0.35, 0.14, 0.18), Vector3(8.0, 24.0, -14.0)))
	root.add_child(_beam(2.3, 0.075, wood, Vector3(0.45, 0.16, -0.25), Vector3(-6.0, -32.0, 16.0)))
	root.add_child(_beam(1.8, 0.070, wood, Vector3(0.10, 0.08, 0.55), Vector3(4.0, 72.0, -9.0)))

	var rng := RandomNumberGenerator.new()
	rng.seed = 198899
	for _i in range(8):
		var mi := MeshInstance3D.new()
		var s: float = rng.randf_range(0.28, 0.58)
		mi.mesh = OrganicFX.flagstone_mesh(rng, Vector2(s, s * rng.randf_range(0.7, 1.1)), rng.randf_range(0.14, 0.24))
		mi.set_surface_override_material(0, earth)
		var ang: float = rng.randf() * TAU
		var rad: float = rng.randf_range(0.75, 1.35)
		mi.position = Vector3(cos(ang) * rad, rng.randf_range(0.05, 0.14), sin(ang) * rad)
		mi.rotation_degrees = Vector3(rng.randf_range(-20.0, 20.0), rng.randf_range(0.0, 360.0), rng.randf_range(-20.0, 20.0))
		root.add_child(mi)


## Pre-collapse roof section covering the breach of the first burning stone tower
## (Blender breach center (0.05, 0.12), z_top = 4.93 -> Godot local (0.05, 4.93, -0.12)).
## Sits cracked & sagging until Avîn walks past for the first time, then caves inward.
func _build_collapsible_tower_roof(tower: Node3D) -> void:
	var root := Node3D.new()
	root.name = "CollapsibleRoof"
	root.position = Vector3(0.05, 4.93, -0.12)
	tower.add_child(root)

	var roof_mat := StandardMaterial3D.new()
	roof_mat.resource_name = "Mat_ScorchedEarth"
	roof_mat.albedo_color = Color("#5A4B3E")
	roof_mat.roughness = 0.98

	var wood_mat := StandardMaterial3D.new()
	wood_mat.resource_name = "Mat_CharredTimber"
	wood_mat.albedo_color = Color("#2C211B")
	wood_mat.emission_enabled = true
	wood_mat.emission = Color("#8A2E0A")
	wood_mat.emission_energy_multiplier = 0.42

	# Left & right earthen roof halves hinged at the breach edges so they fold inward.
	var left_hinge := Node3D.new()
	left_hinge.name = "LeftRoofHinge"
	left_hinge.position = Vector3(-1.26, 0.13, 0.0)
	root.add_child(left_hinge)
	var left_slab := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(1.28, 0.24, 2.22)
	left_slab.mesh = lb
	left_slab.set_surface_override_material(0, roof_mat)
	left_slab.position = Vector3(0.64, 0.0, 0.0)
	left_hinge.add_child(left_slab)

	var right_hinge := Node3D.new()
	right_hinge.name = "RightRoofHinge"
	right_hinge.position = Vector3(1.26, 0.13, 0.0)
	root.add_child(right_hinge)
	var right_slab := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(1.28, 0.24, 2.22)
	right_slab.mesh = rb
	right_slab.set_surface_override_material(0, roof_mat)
	right_slab.position = Vector3(-0.64, 0.0, 0.0)
	right_hinge.add_child(right_slab)

	# Front broken parapet section that tips forward/down when the roof gives way.
	var front_rim := MeshInstance3D.new()
	front_rim.name = "FrontParapetChunk"
	var fb := BoxMesh.new()
	fb.size = Vector3(2.35, 0.24, 0.24)
	front_rim.mesh = fb
	front_rim.set_surface_override_material(0, roof_mat)
	front_rim.position = Vector3(0.0, 0.34, -1.16)
	root.add_child(front_rim)

	# Two dar beams spanning the breach that snap & tilt downward during the collapse.
	var beam_a: Node3D = _beam(2.55, 0.08, wood_mat, Vector3(-0.42, -0.02, -0.05), Vector3(0.0, 90.0, 0.0))
	var beam_b: Node3D = _beam(2.55, 0.08, wood_mat, Vector3(0.42, -0.02, -0.05), Vector3(0.0, 90.0, 0.0))
	root.add_child(beam_a)
	root.add_child(beam_b)

	# One-shot ash/dust plume that bursts upward on impact.
	var dust := GPUParticles3D.new()
	dust.name = "CollapseDustBurst"
	dust.amount = 28
	dust.lifetime = 2.6
	dust.one_shot = true
	dust.explosiveness = 0.88
	dust.emitting = false
	dust.local_coords = false
	dust.position = Vector3(0.0, 0.15, 0.0)
	var dproc := ParticleProcessMaterial.new()
	dproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dproc.emission_box_extents = Vector3(1.15, 0.15, 1.05)
	dproc.direction = Vector3(0.1, 1.0, -0.25)
	dproc.spread = 42.0
	dproc.initial_velocity_min = 1.6
	dproc.initial_velocity_max = 3.6
	dproc.gravity = Vector3(0.25, -0.4, -0.15)
	dproc.scale_min = 0.75
	dproc.scale_max = 1.55
	dproc.scale_curve = OrganicFX.billow_curve()
	var dgrad := Gradient.new()
	dgrad.offsets = PackedFloat32Array([0.0, 0.18, 0.65, 1.0])
	dgrad.colors = PackedColorArray([
		Color("#C96B35", 0.0),
		Color("#7A523B", 0.90),
		Color("#3E3735", 0.65),
		Color("#242328", 0.0),
	])
	var dgrad_tex := GradientTexture1D.new()
	dgrad_tex.gradient = dgrad
	dproc.color_ramp = dgrad_tex
	dust.process_material = dproc
	dust.draw_pass_1 = OrganicFX.soft_puff_mesh(1.65)
	root.add_child(dust)

	_tower_roof_parts = {
		"left_hinge": left_hinge,
		"right_hinge": right_hinge,
		"front_rim": front_rim,
		"beam_a": beam_a,
		"beam_b": beam_b,
		"dust": dust,
	}


## Caves in the first burning stone tower's earthen roof as Avîn walks past it
## for the first time, flaring the roof cavity and upper window flames.
func _collapse_tower_roof(animate: bool) -> void:
	if _roof_collapsed or _tower_roof_parts.is_empty():
		return
	_roof_collapsed = true

	var left_hinge: Node3D = _tower_roof_parts["left_hinge"]
	var right_hinge: Node3D = _tower_roof_parts["right_hinge"]
	var front_rim: Node3D = _tower_roof_parts["front_rim"]
	var beam_a: Node3D = _tower_roof_parts["beam_a"]
	var beam_b: Node3D = _tower_roof_parts["beam_b"]
	var dust: GPUParticles3D = _tower_roof_parts["dust"]

	if not animate:
		left_hinge.rotation_degrees.z = -38.0
		left_hinge.position.y = -0.34
		right_hinge.rotation_degrees.z = 36.0
		right_hinge.position.y = -0.38
		front_rim.position = Vector3(0.12, -0.30, -0.92)
		front_rim.rotation_degrees = Vector3(24.0, 8.0, -14.0)
		beam_a.position = Vector3(-0.38, -0.36, -0.18)
		beam_a.rotation_degrees = Vector3(22.0, 84.0, -12.0)
		beam_b.position = Vector3(0.46, -0.28, -0.45)
		beam_b.rotation_degrees = Vector3(-18.0, 98.0, 16.0)
		if _tower_roof_fire != null:
			_tower_roof_fire.base_energy = 9.2
		return

	# Phase 1: timber groan & slight sag before the beams give way
	AudioManager.play_foley("wood")
	var pre := create_tween().set_parallel(true)
	pre.tween_property(left_hinge, "rotation_degrees:z", -5.5, 0.20)
	pre.tween_property(right_hinge, "rotation_degrees:z", 4.5, 0.20)
	pre.tween_property(front_rim, "position:y", 0.28, 0.20)
	await pre.finished

	# Phase 2: roof slabs fold inward into the burning room & beams snap down
	var tw := create_tween().set_parallel(true)
	tw.tween_property(left_hinge, "rotation_degrees:z", -38.0, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(left_hinge, "position:y", -0.34, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(right_hinge, "rotation_degrees:z", 36.0, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(right_hinge, "position:y", -0.38, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(front_rim, "position", Vector3(0.12, -0.30, -0.92), 0.50).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(front_rim, "rotation_degrees", Vector3(24.0, 8.0, -14.0), 0.50)
	tw.tween_property(beam_a, "position", Vector3(-0.38, -0.36, -0.18), 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(beam_a, "rotation_degrees", Vector3(22.0, 84.0, -12.0), 0.46)
	tw.tween_property(beam_b, "position", Vector3(0.46, -0.28, -0.45), 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(beam_b, "rotation_degrees", Vector3(-18.0, 98.0, 16.0), 0.52)
	await tw.finished

	# Phase 3: impact dust cloud, spark shower, window flame surge & camera jolt
	ParticleTwins.restart(dust)
	AudioManager.play_foley("wood")
	AudioManager.play_foley("fire")
	camera_rig.shake(0.15, 0.48)
	if _tower_roof_fire != null:
		_tower_roof_fire.base_energy = 9.2
		_tower_roof_fire.trigger_collapse_flare(2.0)
	for wf in _tower_window_fires:
		if wf != null:
			wf.trigger_collapse_flare(1.5)


## The helicopter is only ever heard: its rotors circle high over the gorge (moved in
## _process), sent through the ValleyEcho bus so they ring off the limestone walls.
func _build_helicopter() -> void:
	_helicopter = Node3D.new()
	_helicopter.name = "HelicopterRotors"
	env_root.add_child(_helicopter)
	var rotor: AudioStreamPlayer3D = AudioManager.make_spatial_loop("rotor", 4.0, 110.0)
	rotor.bus = AudioManager.VALLEY_ECHO_BUS
	rotor.unit_size = 6.0
	_helicopter.add_child(rotor)
	_update_helicopter(0.0)


func _update_helicopter(delta: float) -> void:
	if _helicopter == null:
		return
	_heli_t += delta * HELI_ORBIT_SPEED
	var c := HELI_ORBIT_CENTER
	_helicopter.position = Vector3(
		c.x + cos(_heli_t * TAU) * HELI_ORBIT_RADIUS,
		slope_y(c.z) + c.y + sin(_heli_t * TAU * 2.0) * 2.0,
		c.z + sin(_heli_t * TAU) * HELI_ORBIT_RADIUS * 0.6
	)


## Fires illumination flare `index` (0..FLARE_COUNT-1); each one chains the next. Dapîr
## Gulê stops to catch her breath under the first, if she has not already; the camera
## glances up at each as it opens.
func _fire_flare(index: int) -> void:
	if index >= FLARE_COUNT or _pass_reached or avin == null or camera_rig == null:
		return
	var flare: IlluminationFlare = _flares[index] if index < _flares.size() and is_instance_valid(_flares[index]) else null
	if flare == null:
		flare = _new_flare(index)
		env_root.add_child(flare)
	flare.position = _flare_spot(FLARE_AHEAD[index])
	flare.drift = Vector3(0.3 if index == 0 else -0.3, -0.28, 0.1)
	flare.ignited.connect(func() -> void:
		camera_rig.glance_up(flare.flare_position, FLARE_GLANCE[index])
		if index == 0 and _escort != null and _escort.pause_for_breath():
			_trigger_whisper("gule_breath", 3.5))
	flare.burnt_out.connect(func() -> void:
		_night_dim = 0.6)
	flare.launch()
	if index + 1 < FLARE_COUNT:
		get_tree().create_timer(FLARE_CHAIN_DELAY).timeout.connect(_fire_flare.bind(index + 1))


## Builds the flares ahead (hidden, waiting) so firing one costs nothing; the first is
## shown once, lit, while loading (ChapterBase shader warm-up), so its shaders and those of
## everything its light falls on are compiled before play, not when it bursts open.
func _build_flares() -> void:
	if env_root == null:
		return
	for i in FLARE_COUNT:
		var flare := _new_flare(i)
		env_root.add_child(flare)
		_flares.append(flare)
	_shader_warmup_nodes.append(_flares[0])


func _new_flare(index: int) -> IlluminationFlare:
	var flare := FLARE_SCRIPT.new() as IlluminationFlare
	flare.name = "IlluminationFlare%d" % index
	flare.autostart = false
	# Moves and changes on its own: never merged into or batched with the static set.
	flare.set_meta(&"no_surface_merge", true)
	flare.set_meta(&"no_static_batch", true)
	return flare


## Where a flare's chute opens: FLARE_AHEAD metres from Avîn, between the camera's view
## direction and straight uphill, kept over the gorge, about level with the camera.
func _flare_spot(ahead: float) -> Vector3:
	var cam: Vector3 = camera_rig.camera.global_position
	var view: Vector3 = -camera_rig.camera.global_transform.basis.z
	view.y = 0.0
	var dir: Vector3 = (view.normalized() * 0.55 + Vector3.FORWARD * 0.45).normalized()
	var p: Vector3 = avin.global_position + dir * ahead
	p.x = clampf(p.x, path_x(p.z) - 5.0, path_x(p.z) + 5.0)
	var ground_y: float = _flee_point(p.x, p.z).y
	p.y = maxf(cam.y - 1.5, ground_y + FLARE_MIN_CLEARANCE)
	return p


# Uphill escape line through the alley (x, z): weaves past the bundles, threads the
# gap between the overturned cart (-1.35, -27) and the tanûr (3.4, -29.5), and ends on
# the pass, short of the rocks and the mountain behind it. Villagers fade out over the
# last few metres, as if dropping out of sight beyond the crest, and free themselves.
const FLEE_SKELETON: Array[Vector2] = [
	Vector2(0.6, -8.0), Vector2(0.9, -16.0), Vector2(1.2, -23.0), Vector2(1.1, -27.5),
	Vector2(0.9, -32.0), Vector2(0.4, -40.0), Vector2(0.1, -48.0), Vector2(0.0, -56.0),
	Vector2(0.0, -66.0), Vector2(0.0, -76.0), Vector2(0.2, -86.0), Vector2(1.0, -95.0),
]
const K := VillagerLook.Kind

## Groups of villagers leaving their houses. Each group is released once Avîn climbs
## past `trigger_z`, so it appears ahead of her, in view. `from` is the house's front
## door, just outside the wall (where they fade in), `step` where they reach the lane
## (both in metres off the winding route, z: see path_x);
## the straight line between the two stays clear of the dry-stone walls along the
## alley. The door points follow the houses placed in _build_village_props: move a
## house and its door point here must move with it. Members share the group's pace
## (the slowest member's) and leave one after another.
var _flee_groups: Array[Dictionary] = []


func _build_fleeing_villagers() -> void:
	_flee_groups = [
		# Neighbours' family bursts out of the low hut beside the courtyard as Avîn sets off.
		{"trigger_z": 7.6, "from": Vector2(4.7, 7.3), "step": Vector2(1.5, 7.0), "speed": 3.7, "members": [
			{"kind": K.MAN, "carrying": true}, {"kind": K.GIRL}, {"kind": K.WOMAN}, {"kind": K.BOY}]},
		# A daughter guiding her mother out of the stone tower: slow, careful.
		{"trigger_z": 4.0, "from": Vector2(-4.8, -4.1), "step": Vector2(-2.3, -4.4), "speed": 1.7, "members": [
			{"kind": K.OLD_WOMAN}, {"kind": K.WOMAN}]},
		# A young man running out of the house on the right.
		{"trigger_z": 1.0, "from": Vector2(5.1, -1.85), "step": Vector2(2.5, -2.6), "speed": 4.6, "members": [
			{"kind": K.MAN}]},
		# A mother with her two children from the house with the cement-block room.
		{"trigger_z": -3.0, "from": Vector2(-5.1, -13.1), "step": Vector2(-2.2, -13.0), "speed": 3.3, "members": [
			{"kind": K.WOMAN, "carrying": true}, {"kind": K.BOY}, {"kind": K.GIRL}]},
		# An old man alone with his stick; Avîn will overtake him.
		{"trigger_z": -6.0, "from": Vector2(4.65, -10.8), "step": Vector2(2.4, -11.6), "speed": 1.5, "members": [
			{"kind": K.OLD_MAN}]},
		# Three generations from the burning hut by Dapîr Gulê's wall, held to the grandmother's pace.
		{"trigger_z": -12.0, "from": Vector2(-4.9, -21.3), "step": Vector2(-1.8, -21.0), "speed": 1.9, "members": [
			{"kind": K.OLD_WOMAN}, {"kind": K.MAN, "carrying": true}, {"kind": K.GIRL}, {"kind": K.WOMAN}]},
		# A young couple running out through the orchard gate across the lane.
		{"trigger_z": -14.0, "from": Vector2(4.9, -19.2), "step": Vector2(2.2, -20.2), "speed": 4.1, "members": [
			{"kind": K.WOMAN}, {"kind": K.MAN, "carrying": true}]},
		# Grandfather and grandson from the last hut before the cart.
		{"trigger_z": -21.0, "from": Vector2(-5.0, -30.35), "step": Vector2(-0.8, -31.0), "speed": 2.0, "members": [
			{"kind": K.OLD_MAN}, {"kind": K.BOY}]},
		# Those who had sheltered in the mizgeft, coming down off its porch.
		{"trigger_z": -30.0, "from": Vector2(5.3, -33.4), "step": Vector2(2.0, -36.5), "speed": 3.6, "members": [
			{"kind": K.WOMAN, "carrying": true}, {"kind": K.MAN}, {"kind": K.BOY}]},
	]


## Those who are not running: elders resting against the walls because they cannot
## climb, and people lying in the lane, some tended by family. Kept to the alley's
## edges, clear of the escape line. Lying figures are placed across the slope (head
## toward or away from the wall), where the ground is level.
const SV := StrandedVillager.Pose
const STRANDED: Array[Dictionary] = [
	# An old man by the tower wall, stick laid down beside him; he has stopped here.
	{"kind": K.OLD_MAN, "pose": SV.SIT_WALL, "at": Vector2(-4.25, -5.7), "face": -90.0, "stick": true},
	# A man face down across the lane's right edge, a woman on her knees reaching for him.
	{"kind": K.MAN, "pose": SV.LIE_FRONT, "at": Vector2(4.4, -9.6), "face": 90.0, "breathing": false},
	{"kind": K.WOMAN, "pose": SV.KNEEL_TEND, "at": Vector2(3.3, -8.85), "face": 0.0},
	# (Against the terrace wall at z -15.6 sits Dapîr Gulê with her grandchildren: see
	# _build_grandmother_escort.)
	# An old man against the orchard wall on the right, head down.
	{"kind": K.OLD_MAN, "pose": SV.SIT_WALL, "at": Vector2(4.2, -22.6), "face": 90.0, "lean": -0.12},
	# A boy curled on the ground by the last hut; his mother bends over him.
	{"kind": K.BOY, "pose": SV.LIE_SIDE, "at": Vector2(-2.6, -24.4), "face": 0.0},
	{"kind": K.WOMAN, "pose": SV.KNEEL_TEND, "at": Vector2(-3.25, -23.65), "face": 0.0},
	# A wounded man on his back past the cart, a woman sitting by him with her head bowed.
	{"kind": K.MAN, "pose": SV.LIE_BACK, "at": Vector2(-2.45, -32.6), "face": -90.0},
	{"kind": K.OLD_WOMAN, "pose": SV.SIT_HEELS, "at": Vector2(-3.4, -31.7), "face": 180.0},
	# An old couple who got as far as the rocks below the pass, looking back at the village.
	{"kind": K.OLD_MAN, "pose": SV.SIT_WALL, "at": Vector2(4.4, -41.3), "face": 180.0, "stick": true},
	{"kind": K.OLD_WOMAN, "pose": SV.SIT_WALL, "at": Vector2(3.8, -41.1), "face": 180.0, "lean": -0.28},
	# In the goristan across from the mizgeft, an old woman sitting by the fresh grave at its
	# head, quite still, not leaving it (PrologueSetBuilder._build_goristan).
	{"kind": K.OLD_WOMAN, "pose": SV.SIT_CROSS, "at": Vector2(-9.2, -37.35), "face": 4.0, "lean": 0.08},
]


func _build_stranded_villagers() -> void:
	for i in range(STRANDED.size()):
		var spec: Dictionary = STRANDED[i]
		var at: Vector2 = spec["at"]
		var sv := StrandedVillager.new()
		sv.name = "Stranded%d" % i
		sv.kind = spec["kind"]
		sv.pose = spec["pose"]
		sv.facing_deg = spec["face"]
		sv.head_lean = spec.get("lean", 0.0)
		sv.breathing = spec.get("breathing", true)
		sv.with_stick = spec.get("stick", false)
		sv.look_seed = 4100 + i * 13
		sv.position = _flee_point(at.x + path_x(at.y), at.y)
		villagers_root.add_child(sv)


func _update_fleeing_villagers() -> void:
	if avin == null:
		return
	var z: float = avin.global_position.z
	var i: int = 0
	while i < _flee_groups.size():
		var trigger_z: float = _flee_groups[i]["trigger_z"]
		if z < trigger_z - 12.0:
			# Far behind Avîn (e.g. after loading a save): those neighbours already left.
			_flee_groups.remove_at(i)
		elif z <= trigger_z:
			_spawn_flee_group(_flee_groups[i], i)
			_flee_groups.remove_at(i)
		else:
			i += 1


func _spawn_flee_group(group: Dictionary, group_index: int) -> void:
	var members: Array = group["members"]
	var from: Vector2 = group["from"]
	var step: Vector2 = group["step"]
	for m in range(members.size()):
		var member: Dictionary = members[m]
		# Spread side by side; the first member leads, the rest fall in behind.
		var lane: float = (float(m) - float(members.size() - 1) * 0.5) * 0.55
		var pts := PackedVector3Array()
		pts.append(_flee_point(from.x + path_x(from.y), from.y + lane * 0.2)) # through the doorway, nearly single file
		pts.append(_flee_point(step.x + path_x(step.y) + lane, step.y))
		for sk in FLEE_SKELETON:
			if sk.y < step.y - 1.5:
				# Squeeze into single file through the cart/tanûr gap.
				var squeeze: float = 0.3 if (sk.y < -24.0 and sk.y > -33.0) else 1.0
				pts.append(_flee_point(sk.x + path_x(sk.y) + lane * squeeze, sk.y))
		var v := VILLAGER_SCENE.instantiate() as FleeingVillager
		v.kind = member["kind"]
		v.carrying = member.get("carrying", false)
		v.move_speed = group["speed"]
		v.waypoints = pts
		v.start_delay = float(m) * 0.45
		v.look_seed = 1988 + group_index * 17 + m
		villagers_root.add_child(v)


## Dapîr Gulê, sitting against the terrace wall halfway up the alley with her
## grandchildren Azad and Hêvî. Avîn stops for her and walks her up to the pass.
func _build_grandmother_escort() -> void:
	_escort = GrandmotherEscort.new()
	_escort.name = "GrandmotherEscort"
	_escort.avin = avin
	_escort.ground_at = _flee_point
	_escort.sit_spot = _flee_point(GULE_SIT.x + path_x(GULE_SIT.y), GULE_SIT.y)
	var spots := PackedVector3Array()
	for k in GULE_KIDS:
		spots.append(_flee_point(k.x + path_x(k.y), k.y))
	_escort.kid_spots = spots
	# Her own way up: out from the wall into the lane, then the villagers' line through
	# the cart/tanûr gap and up the defile, ending just short of the pass exit.
	var route := PackedVector3Array()
	var help: Vector3 = _escort.help_spot()
	route.append(_flee_point(help.x + 0.6, help.z - 0.3))
	for sk in FLEE_SKELETON:
		if sk.y < GULE_SIT.y - 0.3 and sk.y > GULE_ROUTE_END:
			route.append(_flee_point(sk.x + path_x(sk.y), sk.y))
	route.append(_flee_point(path_x(GULE_ROUTE_END), GULE_ROUTE_END))
	_escort.route = route
	_escort.called_out.connect(func(index: int) -> void:
		_trigger_whisper("gule_call_%d" % (index + 1), 2.8))
	villagers_root.add_child(_escort)


## Ground height at (x, z), matching the terrain mesh across the village alley, upper pass, and rising spur.
func _flee_point(x: float, z: float) -> Vector3:
	if _ground != null:
		return Vector3(x, _ground.height(x, z), z)
	var gorge_t: float = clampf((-z - 42.0) / 36.0, 0.0, 1.0)
	var corridor_half: float = lerpf(4.8, 3.8, gorge_t)
	var flank_slope: float = lerpf(0.34, 0.62, gorge_t)
	return Vector3(x, slope_y(z) + maxf(0.0, absf(x - path_x(z)) - corridor_half) * flank_slope, z)


func _add_corridor_trigger(trigger_name: String, z_pos: float, width: float, callback: Callable) -> void:
	_add_player_trigger(
		trigger_name,
		Vector3(path_x(z_pos), slope_y(z_pos) + 1.5, z_pos),
		Vector3(width, 4.0, 2.0),
		callback,
		triggers_root
	)


func _build_story_triggers() -> void:
	# As Avîn first walks past the burning stone tower on the left (roof squarely in frame),
	# its earthen roof caves in with sparks, dust and a window flame surge.
	_add_corridor_trigger("RoofCollapseTrigger", -2.8, 11.0, func() -> void:
		_collapse_tower_roof(true)
	)
	# Until the alley fire the doorstep stays open (Avîn may go back for the kelîm or the
	# photograph); there the burning roof comes down behind her and closes it.
	_add_corridor_trigger("AlleyFireTrigger", -11.5, 11.0, func() -> void:
		AudioManager.set_prologue_mix(0.95, 0.55)
		AudioManager.set_prologue_music_swell(-11.5)
		await _close_the_way_back(true)
		_trigger_whisper("alley_fire")
	)
	_add_corridor_trigger("GrandmotherPleaTrigger", -13.8, 11.0, _on_grandmother_plea)
	# The farewell below the crest is not a trigger: it waits for Dapîr Gulê to be there
	# too (see _check_farewell).
	_add_corridor_trigger("CartBottleneckTrigger", -25.0, 11.0, func() -> void:
		AudioManager.set_prologue_mix(0.75, 0.72)
		_trigger_whisper("cart_bottleneck")
	)
	_add_corridor_trigger("FlareTrigger", FLARE_TRIGGER_Z, 11.0, _fire_flare.bind(0))
	_add_corridor_trigger("GorgeRidgeTrigger", -40.0, 11.0, func() -> void:
		AudioManager.set_prologue_mix(0.35, 0.95)
		AudioManager.set_prologue_music_swell(-10.0)
		_trigger_whisper("gorge_ridge")
		if GameState.prologue_escort == "escorting":
			GameState.set_objective("Climb past the berû oaks to the pass. Dapîr Gulê and the children follow at their own pace.")
		else:
			GameState.set_objective("Cross the limestone pass past the berû oaks.")
	)
	_add_corridor_trigger("MountainPassExitTrigger", -74.5, 12.0, func() -> void:
		if _pass_reached:
			return
		_pass_reached = true
		# No gate: Avîn may cross alone. Chapter I reads whether she waited for them.
		GameState.prologue_waited_for_dapir_gule = _crossing_with_gule()
		if GameState.prologue_choice == "":
			GameState.set_prologue_choice("nothing")
		AudioManager.set_prologue_mix(0.10, 0.22)
		AudioManager.set_prologue_music_swell(-8.5)
		dialogue_box.start_dialogue("mountain_pass")
	)


func _process(delta: float) -> void:
	_env_time += delta
	_update_fleeing_villagers()
	_update_foliage_sway(_env_time, 1.45, 0.7, 0.025)
	_update_alley_cutaway()
	_update_helicopter(delta)
	_check_farewell()
	if _drifting_ash != null and avin != null:
		_drifting_ash.position = Vector3(avin.global_position.x, avin.global_position.y + 3.6, avin.global_position.z - 2.0)
		_drifting_ash.emitting = avin.global_position.z > -44.0

	# Smoothly shift night fog & moonlight toward cool pre-dawn alpine mist across the long pass
	if avin != null and world_env != null and world_env.environment != null:
		var pass_t: float = clampf((-avin.global_position.z - 36.0) / 40.0, 0.0, 1.0)
		var env: Environment = world_env.environment
		env.fog_light_color = Color(0.18, 0.17, 0.21).lerp(Color(0.34, 0.42, 0.52), pass_t)
		env.volumetric_fog_albedo = Color(0.26, 0.25, 0.29).lerp(Color(0.46, 0.54, 0.62), pass_t)
		env.volumetric_fog_emission_energy = lerpf(0.22, 0.03, pass_t)
		if moon_light != null:
			_night_dim = move_toward(_night_dim, 1.0, delta * 0.12)
			moon_light.light_energy = lerpf(0.55, 0.85, pass_t) * _night_dim


## Gives a foreground alley house a dithered cutaway shell (keeping its original mesh as
## shadows-only) so roofs and corners never hide Avîn or Dapîr Gulê in the narrow lane.
func _setup_house_cutaway(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var src := mi as MeshInstance3D
		if src.mesh == null:
			continue
		var visible_copy := MeshInstance3D.new()
		visible_copy.name = src.name + "_Cutaway"
		visible_copy.mesh = src.mesh
		visible_copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in src.mesh.get_surface_count():
			var orig: Material = src.get_active_material(i)
			var mat := ShaderMaterial.new()
			mat.shader = CUTAWAY_SHADER
			var det_tex: Texture2D = WorldStyle.EARTH_TEX
			var texel_m: float = 0.08
			if orig is BaseMaterial3D:
				var bm := orig as BaseMaterial3D
				mat.set_shader_parameter("albedo", bm.albedo_color)
				mat.set_shader_parameter("roughness", bm.roughness)
				match WorldStyle.classify(bm.resource_name):
					WorldStyle.Kind.STONE:
						det_tex = WorldStyle.ROCK_TEX
						texel_m = 0.09
					WorldStyle.Kind.WOOD:
						det_tex = WorldStyle.WOOD_TEX
						texel_m = 0.05
					WorldStyle.Kind.CLOTH:
						det_tex = WorldStyle.CLOTH_TEX
						texel_m = 0.035
					_:
						det_tex = WorldStyle.EARTH_TEX
						texel_m = 0.08
			mat.set_shader_parameter("detail_tex", det_tex)
			mat.set_shader_parameter("texel_m", texel_m)
			mat.set_shader_parameter("cut_strength", 1.0)
			mat.set_shader_parameter("cut_radius", 2.0)
			mat.set_shader_parameter("cut_softness", 0.9)
			mat.set_shader_parameter("cut_roofs", true)
			visible_copy.set_surface_override_material(i, mat)
			_alley_cutaway_mats.append(mat)
		src.add_child(visible_copy)
		src.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _update_alley_cutaway() -> void:
	if _alley_cutaway_mats.is_empty() or avin == null or camera_rig == null:
		return
	var cam_pos: Vector3 = camera_rig.camera.global_position
	var target_pos: Vector3 = avin.global_position + Vector3(0.0, 1.0, 0.0)
	for mat in _alley_cutaway_mats:
		mat.set_shader_parameter("cut_camera_pos", cam_pos)
		mat.set_shader_parameter("cut_target_pos", target_pos)


## At the pass exit: did Avîn wait for Dapîr Gulê and the children? Yes if they parted
## below the crest, or if the three are close behind her now.
func _crossing_with_gule() -> bool:
	if _farewell_done:
		return true
	return _escort != null and _escort.group_distance_to(avin.global_position) <= WAIT_RANGE


## Below the crest, once Avîn is past FAREWELL_Z and before the exit, with Dapîr Gulê
## close by: they stop and part (the "grandmother_farewell" dialogue).
func _check_farewell() -> void:
	if _farewell_done or _pass_reached or _escort == null or avin == null:
		return
	if GameState.prologue_escort != "escorting" or not GameState.can_player_move():
		return
	if avin.global_position.z > FAREWELL_Z or not _escort.is_climbing():
		return
	if _escort.group_distance_to(avin.global_position) > FAREWELL_RANGE:
		return
	_farewell_done = true
	_escort.relax_for_farewell()
	dialogue_box.start_dialogue("grandmother_farewell")


func _trigger_whisper(node_id: String, duration: float = 5.5) -> void:
	var line: Dictionary = dialogue_box.get_first_line(node_id)
	if line.is_empty():
		return
	hud.show_whisper(
		String(line.get("speaker", "")),
		String(line.get("accent", "#C98D38")),
		String(line.get("text", "")),
		duration
	)


func _on_opening_card_finished() -> void:
	dialogue_box.start_dialogue("opening")


## Mam Rostem's burning hut beside the alley partially caves in and sheds its roof beams
## and masonry across the lane behind Avîn. Whatever she did not take from the doorstep
## stays behind. Built already fallen when a save is restored.
func _close_the_way_back(animate: bool) -> void:
	if _way_back_closed:
		return
	_way_back_closed = true
	if GameState.prologue_choice == "":
		GameState.set_prologue_choice("nothing")
	if _doorstep_zone != null:
		_doorstep_zone.available = false
	var z: float = COLLAPSE_Z
	# The lane bends here: everything below is laid out across it, cx metres east of x = 0.
	var cx: float = path_x(z)
	var root := Node3D.new()
	root.name = "AlleyCollapse"
	env_root.add_child(root)

	var wood := StandardMaterial3D.new()
	wood.resource_name = "Mat_BeamCharredWood"
	wood.albedo_color = Color("#3A2A21")
	wood.emission_enabled = true
	wood.emission = Color("#8A2E0A")
	wood.emission_energy_multiplier = 0.55

	# Origin on the collapsing roofline of the burning hut right beside the alley.
	var hut: Node3D = _burning_houses.get("mid_hut") as Node3D
	var roof_origin: Vector3 = Vector3(4.8 + cx, slope_y(-9.6) + 3.1, -9.4)
	if hut != null:
		roof_origin = hut.global_position + Vector3(-1.8, 2.75, 1.4)

	# Three charred roof beams that fall from the hut's roofline across the lane.
	var beam_specs: Array[Dictionary] = [
		{
			"len": 5.8, "rad": 0.16,
			"start_pos": roof_origin + Vector3(0.2, 0.35, -0.3),
			"start_rot": Vector3(8.0, 26.0, 32.0),
			"end_pos": _flee_point(-1.4 + cx, z - 0.15) + Vector3(0.0, 0.20, 0.0),
			"end_rot": Vector3(0.0, 9.0, 3.0),
			"delay": 0.06, "dur": 0.56,
		},
		{
			"len": 4.2, "rad": 0.13,
			"start_pos": roof_origin + Vector3(0.5, 0.15, 0.4),
			"start_rot": Vector3(-12.0, -34.0, 22.0),
			"end_pos": _flee_point(2.4 + cx, z + 0.35) + Vector3(0.0, 0.20, 0.0),
			"end_rot": Vector3(0.0, -12.0, 4.0),
			"delay": 0.14, "dur": 0.50,
		},
		{
			"len": 2.4, "rad": 0.11,
			"start_pos": roof_origin + Vector3(-0.1, 0.45, 0.1),
			"start_rot": Vector3(16.0, 58.0, -24.0),
			"end_pos": _flee_point(-1.6 + cx, z + 0.75) + Vector3(0.0, 0.12, 0.0),
			"end_rot": Vector3(0.0, 38.0, 2.0),
			"delay": 0.22, "dur": 0.54,
		},
	]
	var falling_beams: Array[Dictionary] = []
	for spec in beam_specs:
		var b: Node3D = _beam(float(spec["len"]), float(spec["rad"]), wood, Vector3.ZERO, Vector3.ZERO)
		b.position = spec["end_pos"] as Vector3
		b.rotation_degrees = spec["end_rot"] as Vector3
		root.add_child(b)
		var entry: Dictionary = spec.duplicate()
		entry["node"] = b
		falling_beams.append(entry)

	# Masonry rubble that rains down with the beams.
	var rubble_mat := StandardMaterial3D.new()
	rubble_mat.vertex_color_use_as_albedo = true
	rubble_mat.roughness = 0.95
	OrganicFX.apply_ground_detail(rubble_mat, 0.05)
	var tones: Array[Color] = [Color("#6B5546"), Color("#4A3B32"), Color("#2E2622")]
	var rubble_mats: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 880811
	var falling_chips: Array[Dictionary] = []
	for _i in range(22):
		var rx: float = cx + rng.randf_range(-4.4, 4.2)
		var rz: float = z + rng.randf_range(-0.6, 0.9)
		var chip := MeshInstance3D.new()
		var sz: float = rng.randf_range(0.16, 0.42)
		chip.mesh = OrganicFX.flagstone_mesh(rng, Vector2(sz, sz * rng.randf_range(0.7, 1.1)), sz * rng.randf_range(0.45, 0.8))
		chip.material_override = PrologueSetBuilder.tinted_rubble(rubble_mats, rubble_mat, tones[rng.randi() % tones.size()])
		var end_pos: Vector3 = _flee_point(rx, rz) + Vector3(0.0, sz * 0.18, 0.0)
		var end_rot := Vector3(rng.randf_range(-24.0, 24.0), rng.randf_range(0.0, 360.0), rng.randf_range(-24.0, 24.0))
		chip.position = end_pos
		chip.rotation_degrees = end_rot
		root.add_child(chip)
		falling_chips.append({
			"node": chip,
			"start_pos": roof_origin + Vector3(rng.randf_range(-0.8, 0.9), rng.randf_range(-0.2, 0.6), rng.randf_range(-0.9, 0.8)),
			"end_pos": end_pos,
			"end_rot": end_rot,
			"delay": rng.randf_range(0.02, 0.28),
			"dur": rng.randf_range(0.42, 0.62),
		})

	var fires: Array[FireEmitter] = []
	for fx: float in [-2.7, 0.3, 3.0]:
		var f := FIRE_SCENE.instantiate() as FireEmitter
		f.position = _flee_point(fx + cx, z + 0.2) + Vector3(0.0, 0.15, 0.0)
		f.base_energy = 3.2
		f.light_range = 8.0
		f.fire_scale = 0.55
		root.add_child(f)
		fires.append(f)

	# Across the whole lane, wall to wall.
	var sb := StaticBody3D.new()
	sb.collision_layer = CollisionLayers.OBSTACLE
	sb.collision_mask = CollisionLayers.NONE
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12.5, 2.4, 1.6)
	cs.shape = box
	cs.position = Vector3(cx, slope_y(z) + 1.2, z + 0.1)
	cs.rotation_degrees.y = path_heading_deg(z)
	sb.add_child(cs)
	root.add_child(sb)
	WorldStyle.stylize(root)

	# Anyone still below the beam turns off between the houses instead.
	for v in villagers_root.get_children():
		if v is FleeingVillager and (v as Node3D).global_position.z > z - 0.8:
			var at: Vector3 = (v as Node3D).global_position
			var side: float = -1.0 if at.x < cx else 1.0
			(v as FleeingVillager).waypoints = PackedVector3Array([_flee_point(cx + side * 5.4, at.z + 1.2)])
			v.set("_wp_index", 0)

	if not animate:
		if hut != null:
			hut.position.y -= 0.30
			hut.rotation_degrees.z += 7.0
			hut.rotation_degrees.x += 2.5
		return

	# Dust burst on roof collapse & alley impact.
	var dust := GPUParticles3D.new()
	dust.name = "AlleyCollapseDust"
	dust.amount = 34
	dust.lifetime = 2.8
	dust.one_shot = true
	dust.explosiveness = 0.88
	dust.emitting = false
	dust.position = Vector3(0.8 + cx, slope_y(z) + 0.5, z)
	var dproc := ParticleProcessMaterial.new()
	dproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dproc.emission_box_extents = Vector3(3.6, 0.35, 0.9)
	dproc.direction = Vector3(-0.35, 1.0, 0.15).normalized()
	dproc.spread = 52.0
	dproc.initial_velocity_min = 1.4
	dproc.initial_velocity_max = 3.2
	dproc.gravity = Vector3(-0.2, -0.45, 0.1)
	dproc.scale_min = 0.8
	dproc.scale_max = 1.8
	dproc.scale_curve = OrganicFX.billow_curve()
	var dgrad := Gradient.new()
	dgrad.offsets = PackedFloat32Array([0.0, 0.25, 0.72, 1.0])
	dgrad.colors = PackedColorArray([
		Color(0.58, 0.50, 0.42, 0.0),
		Color(0.55, 0.46, 0.38, 0.65),
		Color(0.32, 0.28, 0.25, 0.35),
		Color(0.22, 0.20, 0.19, 0.0),
	])
	var dgtex := GradientTexture1D.new()
	dgtex.gradient = dgrad
	dproc.color_ramp = dgtex
	dust.process_material = dproc
	dust.draw_pass_1 = OrganicFX.soft_puff_mesh(1.5)
	root.add_child(dust)

	# Hide fires until impact and stage beams/rubble up on the collapsing hut roofline.
	for f in fires:
		f.visible = false
		f.scale = Vector3.ONE * 0.05
	for entry in falling_beams:
		var bn: Node3D = entry["node"]
		bn.position = entry["start_pos"] as Vector3
		bn.rotation_degrees = entry["start_rot"] as Vector3
	for c in falling_chips:
		var cn: Node3D = c["node"]
		cn.position = c["start_pos"] as Vector3
		cn.visible = false

	# Phase 1: Hut shudders & partially collapses toward the lane, shedding beams & stone.
	AudioManager.play_foley("wood")
	var tw := create_tween().set_parallel(true)
	if hut != null:
		tw.tween_property(hut, "position:y", hut.position.y - 0.30, 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(hut, "rotation_degrees:z", hut.rotation_degrees.z + 7.0, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(hut, "rotation_degrees:x", hut.rotation_degrees.x + 2.5, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	for entry in falling_beams:
		var bn: Node3D = entry["node"]
		var end_p: Vector3 = entry["end_pos"] as Vector3
		var end_r: Vector3 = entry["end_rot"] as Vector3
		var dly: float = float(entry["delay"])
		var dur: float = float(entry["dur"])
		tw.tween_property(bn, "position:x", end_p.x, dur).set_delay(dly).set_trans(Tween.TRANS_LINEAR)
		tw.tween_property(bn, "position:z", end_p.z, dur).set_delay(dly).set_trans(Tween.TRANS_LINEAR)
		tw.tween_property(bn, "position:y", end_p.y, dur).set_delay(dly).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(bn, "rotation_degrees", end_r, dur).set_delay(dly).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	for c in falling_chips:
		var cn: Node3D = c["node"]
		var end_p: Vector3 = c["end_pos"] as Vector3
		var end_r: Vector3 = c["end_rot"] as Vector3
		var dly: float = float(c["delay"])
		var dur: float = float(c["dur"])
		tw.tween_callback(func() -> void: cn.visible = true).set_delay(dly)
		tw.tween_property(cn, "position:x", end_p.x, dur).set_delay(dly).set_trans(Tween.TRANS_LINEAR)
		tw.tween_property(cn, "position:z", end_p.z, dur).set_delay(dly).set_trans(Tween.TRANS_LINEAR)
		tw.tween_property(cn, "position:y", end_p.y, dur).set_delay(dly).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(cn, "rotation_degrees", end_r, dur).set_delay(dly)

	await tw.finished

	# Phase 2: Impact — dust cloud, camera jolt, and embers flaring up across the fallen timber.
	dust.emitting = true
	AudioManager.play_foley("wood")
	AudioManager.play_foley("fire")
	camera_rig.shake(0.22, 0.60)
	var ftw := create_tween().set_parallel(true)
	for f in fires:
		f.visible = true
		ftw.tween_property(f, "scale", Vector3.ONE, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not await _wait_sec(0.55):
		return


## A charred roof beam: `length` along its local X, centred at `pos`.
func _beam(length: float, radius: float, mat: Material, pos: Vector3, rot_deg: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = rot_deg
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.08
	cyl.height = length
	cyl.radial_segments = 7
	cyl.rings = 1
	mi.mesh = cyl
	mi.material_override = null
	mi.set_surface_override_material(0, mat)
	mi.rotation_degrees.z = 90.0
	holder.add_child(mi)
	return holder


func _on_doorstep_interacted() -> void:
	hud.hide_interact_prompt()
	avin.play_interaction("inspect_low", Vector3(-3.2, slope_y(4.4), 4.4), true, false)
	dialogue_box.start_dialogue("doorstep_choice")


func _on_dialogue_choice_selected(choice_id: String) -> void:
	GameState.set_prologue_choice(choice_id)
	if choice_id == "kelim":
		_doorstep_zone.available = false
		# Keep kelim visible on doorstep until Avin's hands reach down at midpoint of pickup_heavy
		avin.set_carrying_kelim(false)
		avin.play_interaction(
			"pickup_heavy",
			Vector3(-3.2, slope_y(4.9), 4.9),
			false,
			false,
			func() -> void:
				if _doorstep_kelim_node != null:
					_doorstep_kelim_node.visible = false
				avin.set_carrying_kelim(true)
				AudioManager.play_foley("cloth")
		)
	elif choice_id == "photograph":
		_doorstep_zone.available = false
		avin.play_interaction(
			"pickup_gentle",
			Vector3(-3.15, slope_y(3.85), 3.85),
			false,
			false,
			func() -> void:
				if _doorstep_photo_node != null:
					_doorstep_photo_node.visible = false
				AudioManager.play_foley("cloth")
		)
	else:
		# If choice_id == "nothing", rise back up and keep _doorstep_zone available!
		avin.release_interaction_hold()
	if _doorstep_light != null and choice_id != "nothing":
		var tw := create_tween()
		tw.tween_property(_doorstep_light, "light_energy", 0.7, 0.8)
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)


func _on_dialogue_finished(node_id: String) -> void:
	avin.release_interaction_hold()
	match node_id:
		"opening":
			GameState.set_objective("Pause at the family doorstep — or flee uphill.")
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		"choice_kelim", "choice_photograph", "choice_nothing":
			GameState.set_objective("Flee uphill through the burning village toward the mountain pass.")
			GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)
		"mountain_pass":
			_begin_cinematic_pass_exit()
		"grandmother_plea":
			_begin_help_up()
		"grandmother_farewell":
			_part_from_grandmother()


func _on_grandmother_plea() -> void:
	if GameState.prologue_escort != "" or _escort == null:
		return
	hud.hide_interact_prompt()
	_escort.watch_avin()
	avin.play_interaction("greet_talk", _escort.sit_spot)
	dialogue_box.start_dialogue("grandmother_plea")


## Avîn walks over to Dapîr, crouches at her side and helps her up; from the lowest
## point of the crouch, Dapîr rises with her, arm across her shoulders.
func _begin_help_up() -> void:
	GameState.is_transitioning = true
	hud.hide_interact_prompt()
	GameState.set_objective("Help Dapîr Gulê to her feet.")
	var spot: Vector3 = _escort.help_spot()
	avin.start_cinematic_walk(spot, 1.6)
	var waited: float = 0.0
	while waited < 4.0:
		var flat := Vector2(avin.global_position.x - spot.x, avin.global_position.z - spot.z)
		if flat.length() < 0.32:
			break
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
	avin.stop_cinematic_walk()
	avin.play_interaction(
		"help_up",
		avin.global_position + Vector3(0.0, 0.0, -3.0),
		false,
		true,
		func() -> void:
			_escort.stand_up_beside_avin(),
		_start_escort_walk
	)


func _start_escort_walk() -> void:
	GameState.is_transitioning = false
	GameState.prologue_escort = "escorting"
	if _doorstep_zone != null:
		_doorstep_zone.available = false
	GameState.set_objective("Climb to the mountain pass. Dapîr Gulê and her grandchildren follow at their own pace.")
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)


## Below the crest Dapîr and the children go on alone; Avîn watches them go.
func _part_from_grandmother() -> void:
	GameState.is_transitioning = true
	_farewell_done = true
	var crest: Array[Vector2] = []
	for c in GULE_CREST:
		crest.append(Vector2(c.x + path_x(c.y), c.y))
	_escort.release(crest)
	GameState.prologue_escort = "done"
	GameState.set_movement_weight(0.76 if GameState.prologue_choice == "kelim" else 1.0)
	if _doorstep_zone != null:
		_doorstep_zone.available = GameState.prologue_choice == "" or GameState.prologue_choice == "nothing"
	avin.play_interaction("greet_talk", avin.global_position + Vector3(0.0, 0.0, -4.0))
	if not await _wait_sec(2.4):
		return
	GameState.is_transitioning = false
	GameState.set_objective("Cross the limestone pass past the berû oaks.")
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)


func _begin_cinematic_pass_exit() -> void:
	GameState.is_transitioning = true
	hud.hide_interact_prompt()
	# Avin steps out of the limestone pass toward the climbing rocky spur while the camera glides up
	# to frame the higher Chapter I plateau perched above on the mountainside (refuge fire, tarp,
	# berû grove, eastern valley drop-off, and towering Zagros ridges behind).
	var pass_y: float = slope_y(-84.0)
	var high_plat_y: float = pass_y + PrologueSetBuilder.PLATEAU_HEIGHT_ABOVE_PASS
	var target_z: float = -86.5
	var target_y: float = _ground.height(-0.4, target_z) if _ground != null else pass_y
	avin.start_cinematic_walk(Vector3(-0.4, target_y, target_z), 2.05)
	# Framed a little higher and further west than the plateau's centre, so the waterfall
	# spilling into its basin below the plateau's south-west rim is in the shot as well.
	camera_rig.begin_custom_cinematic_pan(
		Vector3(10.5, pass_y + 11.5, -68.5),
		Vector3(PrologueSetBuilder.PLATEAU_X_OFFSET - 5.5, high_plat_y - 1.2, PrologueSetBuilder.PLATEAU_Z_OFFSET + 8.0),
		0.82
	)
	if not await _wait_sec(3.2):
		return
	chapter_transition.play_prologue_ending(GameState.prologue_choice)


func _on_continue_to_chapter1() -> void:
	SceneFader.change_scene("res://scenes/chapter1/Chapter1.tscn", SceneFader.DEFAULT_COLOR, 0.05)

