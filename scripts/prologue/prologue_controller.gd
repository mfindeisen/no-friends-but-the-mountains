extends ChapterBase
class_name PrologueController

## Act 0 — Prologue: The Village (1988)
## Authentic stepped Hawraman / Zagros mountain village escape corridor using
## 4 distinct Kurdish house types, towering Zagros mountain ranges, burning roofs,
## sweeping searchlight, fleeing villagers, and the Doorstep Choice.

const HOUSE_EYWAN: PackedScene = preload("res://assets/models/kurdish_house.glb")
const CUTAWAY_SHADER: Shader = preload("res://assets/shaders/occlusion_cutaway.gdshader")
const HOUSE_TOWER: PackedScene = preload("res://assets/models/kurdish_house_stone_tower.glb")
const HOUSE_TOWER_BURNED: PackedScene = preload("res://assets/models/kurdish_house_stone_tower_burned.glb")
const HOUSE_HUT: PackedScene = preload("res://assets/models/kurdish_house_low_hut.glb")
const HOUSE_HUT_BURNED: PackedScene = preload("res://assets/models/kurdish_house_low_hut_burned.glb")
const HOUSE_TERRACE: PackedScene = preload("res://assets/models/kurdish_house_terrace.glb")
const MTN_PEAK: PackedScene = preload("res://assets/models/zagros_mountain_peak.glb")
const CLIFF_WALL: PackedScene = preload("res://assets/models/zagros_cliff_wall.glb")

const WALL_SCENE: PackedScene = preload("res://assets/models/dry_stone_wall.glb")
const TANUR_SCENE: PackedScene = preload("res://assets/models/tanur_oven.glb")
const CART_SCENE: PackedScene = preload("res://assets/models/wooden_cart.glb")
const OAK_SCENE: PackedScene = preload("res://assets/models/beru_oak.glb")
const ROCK_SCENE: PackedScene = preload("res://assets/models/limestone_rock.glb")
const KELIM_SCENE: PackedScene = preload("res://assets/models/kelim_rolled.glb")
const PHOTO_SCENE: PackedScene = preload("res://assets/models/family_photo.glb")
const TUFT_SCENE: PackedScene = preload("res://assets/models/cozy_foliage_tuft.glb")
const FLOWER_SCENE: PackedScene = preload("res://assets/models/mountain_flowers.glb")
const TORCH_MESALE_SCENE: PackedScene = preload("res://assets/models/kurdish_torch_mesale.glb")
const HANGING_KELIM_SCENE: PackedScene = preload("res://assets/models/hanging_kelim_rug.glb")
const CIRA_LAMP_SCENE: PackedScene = preload("res://assets/models/kurdish_cira_lamp.glb")
const TEMBUR_SCENE: PackedScene = preload("res://assets/models/kurdish_tembur.glb")
const KUZE_JUGS_SCENE: PackedScene = preload("res://assets/models/copper_kuze_jugs.glb")
const STONE_KANI_SCENE: PackedScene = preload("res://assets/models/stone_kani_fountain.glb")
const WOODEN_LADDER_SCENE: PackedScene = preload("res://assets/models/kurdish_wooden_ladder.glb")
const DRIED_POM_SCENE: PackedScene = preload("res://assets/models/dried_pomegranates_peppers.glb")
const FLEEING_BUNDLES_SCENE: PackedScene = preload("res://assets/models/fleeing_bundles_suitcase.glb")
const POM_TREE_SCENE: PackedScene = preload("res://assets/models/zagros_pomegranate_tree.glb")
const POPLAR_SCENE: PackedScene = preload("res://assets/models/zagros_poplar_spindar.glb")
const WALNUT_SCENE: PackedScene = preload("res://assets/models/zagros_orchard_walnut.glb")
const GNARLED_OAK_SCENE: PackedScene = preload("res://assets/models/zagros_oak_gnarled.glb")
const PISTACHIO_SCENE: PackedScene = preload("res://assets/models/zagros_pistachio_scrub.glb")
const JUNIPER_SCENE: PackedScene = preload("res://assets/models/zagros_juniper_ledge.glb")
const DEADWOOD_SCENE: PackedScene = preload("res://assets/models/zagros_deadwood_branches.glb")
const SHRUB_THYME_SCENE: PackedScene = preload("res://assets/models/zagros_shrub_thyme.glb")
const STONE_RUIN_SCENE: PackedScene = preload("res://assets/models/stone_ruin_arch.glb")

const FIRE_SCENE: PackedScene = preload("res://scenes/prologue/FireEmitter.tscn")
const VILLAGER_SCENE: PackedScene = preload("res://scenes/characters/FleeingVillager.tscn")
const SEARCHLIGHT_SCRIPT: Script = preload("res://scripts/prologue/searchlight_sweep.gd")

## Avîn's pace while she supports Dapîr Gulê (a share of her walking speed).
const ESCORT_SPEED: float = 0.55
## Where Mam Rostem's burning roof comes down across the lane once Avîn has passed
## (AlleyFireTrigger): from then on the doorstep is out of reach.
const COLLAPSE_Z: float = -7.4
## Where Dapîr Gulê sits against the terrace wall, halfway up the alley (x, z), and
## where her grandchildren stand by her (Hêvî at her shoulder, Azad at her feet).
const GULE_SIT := Vector2(-4.25, -15.6)
const GULE_KIDS: Array[Vector2] = [Vector2(-3.95, -14.75), Vector2(-2.55, -16.35)]
## Below the crest the three go on alone along these points (x, z) and fade out.
const GULE_CREST: Array[Vector2] = [Vector2(0.1, -48.0), Vector2(0.0, -53.0), Vector2(0.0, -58.0)]

@onready var moon_light: DirectionalLight3D = $MoonLight
@onready var fires_root: Node3D = $FiresRoot
@onready var villagers_root: Node3D = $VillagersRoot
@onready var triggers_root: Node3D = $TriggersRoot

var _doorstep_kelim_node: Node3D = null
var _doorstep_photo_node: Node3D = null
var _doorstep_light: OmniLight3D = null
var _doorstep_zone: InteractableZone = null
var _dialogue_data: Dictionary = {}
var _rubble_mats: Dictionary = {}
var _pass_reached: bool = false
var _escort: GrandmotherEscort = null
## Caught in the searchlight below the pass: Avîn crouches until the beam moves on.
var _searchlight: SearchlightSweep = null
var _hiding_from_beam: bool = false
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


func _ready() -> void:
	var is_loading: bool = GameState.has_pending_load()
	if not is_loading:
		GameState.reset_prologue()

	_load_dialogue_cache()
	_build_terrain()
	_build_corridor_boundaries()
	_build_village_props()
	_drifting_ash = OrganicFX.make_drifting_ash()
	_drifting_ash.position = Vector3(0.0, slope_y(0.0) + 3.6, 0.0)
	env_root.add_child(_drifting_ash)
	_build_cozy_village_details()
	_build_cobblestone_path()
	_build_wall_rubble()
	_build_global_embers()
	_build_zagros_backdrop_mountains()
	_build_fires()
	_build_searchlight()
	_build_fleeing_villagers()
	_build_stranded_villagers()
	_build_grandmother_escort()
	_build_story_triggers()
	WorldStyle.stylize(self)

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
		chapter_transition.play_opening_card()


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
			avin.set_supporting_left(true)
			GameState.set_movement_weight(ESCORT_SPEED)
			if _doorstep_zone != null:
				_doorstep_zone.available = false
		"done":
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


static func slope_y(z: float) -> float:
	if z >= 2.0:
		return 0.0
	if z <= -54.0:
		return (2.0 - (-54.0)) * 0.175
	return (2.0 - z) * 0.175


func _load_dialogue_cache() -> void:
	var path: String = "res://dialogue/prologue.json"
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			_dialogue_data = parsed


func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var x_min: float = -34.0
	var x_max: float = 34.0
	var z_min: float = -78.0
	var z_max: float = 20.0
	var cols: int = 32
	var rows: int = 48

	var verts: Array[Vector3] = []
	var colors: Array[Color] = []

	for r in range(rows + 1):
		var vz: float = lerpf(z_max, z_min, float(r) / float(rows))
		var base_y: float = slope_y(vz)
		for c in range(cols + 1):
			var vx: float = lerpf(x_min, x_max, float(c) / float(cols))
			var dist_from_road: float = absf(vx)
			# Steeper amphitheater Zagros hillside rising on both flanks
			var edge_rise: float = maxf(0.0, dist_from_road - 4.8) * 0.34
			var rocky_noise: float = sin(vx * 0.55 + vz * 0.4) * 0.14 * clampf((dist_from_road - 3.5) / 6.0, 0.0, 1.0)
			var vy: float = base_y + edge_rise + rocky_noise
			verts.append(Vector3(vx, vy, vz))

			var pass_t: float = clampf((-vz - 36.0) / 22.0, 0.0, 1.0)
			# Sun-baked dry limestone & dusty earth: retains chalky-warm undertone even at night.
			var road_col: Color = Color("#5A4F44").lerp(Color("#8E8375"), pass_t)
			var verge_col: Color = Color("#4B443C").lerp(Color("#7A7063"), pass_t)
			var col_mix: float = clampf((dist_from_road - 2.6) / 4.0, 0.0, 1.0)
			var col: Color = road_col.lerp(verge_col, col_mix)
			col.a = col_mix # wildness for GroundKit: trodden alley 0, verges 1
			colors.append(col)

	var stride: int = cols + 1
	for r in range(rows):
		for c in range(cols):
			var i0: int = r * stride + c
			var i1: int = i0 + 1
			var i2: int = i0 + stride
			var i3: int = i2 + 1
			st.set_color(colors[i0]); st.add_vertex(verts[i0])
			st.set_color(colors[i2]); st.add_vertex(verts[i2])
			st.set_color(colors[i1]); st.add_vertex(verts[i1])

			st.set_color(colors[i1]); st.add_vertex(verts[i1])
			st.set_color(colors[i2]); st.add_vertex(verts[i2])
			st.set_color(colors[i3]); st.add_vertex(verts[i3])

	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	# Burnt-out village alley: dry late-summer earth, chalky limestone dust, sparse dry grass.
	mesh.surface_set_material(0, GroundKit.terrain_material({
		"grass_color": Color("#59543D"),
		"grass_amount": 0.38,
		"dark_mul": Vector3(0.80, 0.78, 0.75),
		"light_mul": Vector3(1.12, 1.09, 1.02),
	}))
	_ground = GroundKit.Grid.new(x_min, x_max, z_min, z_max, cols, rows, verts, colors)
	_scatter_ground_life()

	var ground_inst := MeshInstance3D.new()
	ground_inst.name = "ZagrosTerrain"
	ground_inst.mesh = mesh
	env_root.add_child(ground_inst)

	var body := StaticBody3D.new()
	body.name = "TerrainCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	var col_shape := CollisionShape3D.new()
	var tri_shape: ConcavePolygonShape3D = mesh.create_trimesh_shape()
	tri_shape.backface_collision = true
	col_shape.shape = tri_shape
	body.add_child(col_shape)
	ground_inst.add_child(body)


## Dry grass and thorn cushions on the verges, pebbles and fallen wall stones
## everywhere along the alley.
func _scatter_ground_life() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1988
	var near_alley := func(x: float, z: float) -> float:
		return clampf(1.0 - (absf(x) - 9.0) / 8.0, 0.0, 1.0)
	GroundKit.scatter_tufts(env_root, _ground, rng, 2200, [
		[GroundKit.Tuft.DRY_GRASS, 6.0, Color("#A4946E")],
		[GroundKit.Tuft.GRASS, 1.8, Color("#6C6B4B")],
		[GroundKit.Tuft.THORN, 2.0, Color("#817A5C")],
	], func(x: float, z: float) -> float: return _ground.wild_at(x, z) * near_alley.call(x, z))
	GroundKit.scatter_pebbles(env_root, _ground, rng, 1000, [Color("#9E9282"), Color("#897E70"), Color("#B0A28C"), Color("#786E62")],
		func(x: float, z: float) -> float: return (0.35 + 0.65 * _ground.wild_at(x, z)) * near_alley.call(x, z))


func _build_corridor_boundaries() -> void:
	var walls: Array[Dictionary] = [
		{"pos": Vector3(-5.2, 5.5, -24.0), "size": Vector3(1.0, 14.0, 86.0)},
		{"pos": Vector3(5.2, 5.5, -24.0),  "size": Vector3(1.0, 14.0, 86.0)},
		{"pos": Vector3(0.0, 2.0, 11.2),   "size": Vector3(14.0, 6.0, 1.0)},
		{"pos": Vector3(0.0, 12.0, -64.5), "size": Vector3(14.0, 8.0, 1.0)},
	]
	for w in walls:
		var sb := StaticBody3D.new()
		sb.collision_layer = 4
		sb.collision_mask = 0
		sb.position = w["pos"]
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = w["size"]
		cs.shape = box
		sb.add_child(cs)
		env_root.add_child(sb)


func _build_village_props() -> void:
	# --- Beat 1: Family Courtyard (z = 10 to 2) ---
	# Main 2-story Family House with timber eywan veranda & kelim on left
	_place_prop(HOUSE_EYWAN, Vector3(-6.8, slope_y(4.5), 4.5), -90.0, Vector3.ONE, Vector3(6.0, 4.4, 4.8))
	# Low single-story dry-stone kox hut across courtyard right (already burning & half-collapsed)
	var courtyard_hut: Node3D = _place_prop(HOUSE_HUT_BURNED, Vector3(6.6, slope_y(6.4), 6.4), 102.0, Vector3(1.05, 1.05, 1.05), Vector3(4.6, 3.0, 3.6))
	_burning_houses["courtyard_hut"] = courtyard_hut
	_setup_house_cutaway(courtyard_hut)
	# Clay tanur bread oven beside the low hut
	_place_prop(TANUR_SCENE, Vector3(3.5, slope_y(5.8), 5.8), -25.0, Vector3.ONE, Vector3(1.2, 1.0, 1.2))
	# Dry-stone courtyard walls
	_place_prop(WALL_SCENE, Vector3(4.2, slope_y(9.2), 9.2), 18.0)
	_place_prop(WALL_SCENE, Vector3(-3.8, slope_y(9.6), 9.6), -12.0)
	_place_prop(WALL_SCENE, Vector3(4.5, slope_y(2.4), 2.4), 88.0)

	# Doorstep Choice objects on the family stone threshold
	_doorstep_kelim_node = _place_prop(KELIM_SCENE, Vector3(-3.2, slope_y(4.9), 4.9), 22.0)
	_doorstep_photo_node = _place_prop(PHOTO_SCENE, Vector3(-3.15, slope_y(3.85) + 0.06, 3.85), 80.0, Vector3(1.5, 1.5, 1.5))
	_doorstep_photo_node.rotation_degrees = Vector3(-76.0, 75.0, 0.0)

	_doorstep_light = OmniLight3D.new()
	_doorstep_light.name = "DoorstepGlow"
	_doorstep_light.light_color = Color("#F2A93B")
	_doorstep_light.light_energy = 2.6
	_doorstep_light.omni_range = 6.5
	_doorstep_light.position = Vector3(-2.9, slope_y(4.3) + 1.4, 4.3)
	env_root.add_child(_doorstep_light)

	# Keep available if player walks past and returns, or chooses nothing and changes mind!
	_doorstep_zone = _add_interact_zone(
		"DoorstepChoiceZone",
		Vector3(-2.6, slope_y(4.3) + 0.9, 4.3),
		2.65,
		"Pause at the family doorstep",
		false,
		_on_doorstep_interacted,
		triggers_root
	)

	# --- Beat 2: Varied Hawraman Stepped Amphitheater Alley (4 distinct house types!) ---
	var house_placements: Array[Dictionary] = [
		# Front corridor terraces (burning houses use half-collapsed variants or roof damage)
		{"key": "alley_tower", "scene": HOUSE_TOWER_BURNED, "pos": Vector3(-7.0, slope_y(-3.8) + 0.4, -3.8), "rot": -82.0, "sc": Vector3(1.0, 1.0, 1.0), "blk": Vector3(4.3, 5.4, 4.0)},
		{"scene": HOUSE_TERRACE, "pos": Vector3(7.6, slope_y(-2.8) + 0.5, -2.8), "rot": 94.0, "sc": Vector3(0.98, 1.0, 0.98), "blk": Vector3(6.4, 4.8, 4.8)},
		{"scene": HOUSE_TERRACE, "pos": Vector3(-7.8, slope_y(-12.5) + 0.6, -12.5), "rot": -94.0, "sc": Vector3(1.02, 1.05, 1.0), "blk": Vector3(6.4, 4.8, 4.8)},
		{"key": "mid_hut", "scene": HOUSE_HUT_BURNED, "pos": Vector3(6.8, slope_y(-11.0) + 0.4, -11.0), "rot": 82.0, "sc": Vector3(1.08, 1.05, 1.0), "blk": Vector3(4.8, 3.0, 3.8)},
		{"key": "upper_eywan", "scene": HOUSE_EYWAN, "pos": Vector3(-7.6, slope_y(-21.5) + 0.5, -21.5), "rot": -86.0, "sc": Vector3(0.95, 1.02, 0.95), "blk": Vector3(6.0, 4.4, 4.8)},
		{"scene": HOUSE_TOWER, "pos": Vector3(7.2, slope_y(-19.5) + 0.5, -19.5), "rot": 98.0, "sc": Vector3(1.04, 1.08, 1.04), "blk": Vector3(4.4, 5.6, 4.2)},
		{"scene": HOUSE_HUT, "pos": Vector3(-6.8, slope_y(-29.5) + 0.4, -29.5), "rot": -78.0, "sc": Vector3(1.0, 1.0, 1.0), "blk": Vector3(4.6, 3.0, 3.6)},

		# Second & third stacked Hawraman hillside amphitheater tiers (roof of lower = terrace of upper!)
		{"scene": HOUSE_EYWAN, "pos": Vector3(-13.8, slope_y(-1.0) + 3.6, -1.0), "rot": -85.0, "sc": Vector3(1.0, 1.05, 1.0), "blk": Vector3.ZERO},
		{"key": "hill_tower", "scene": HOUSE_TOWER_BURNED, "pos": Vector3(-14.2, slope_y(-10.0) + 4.0, -10.0), "rot": -92.0, "sc": Vector3(1.05, 1.1, 1.05), "blk": Vector3.ZERO},
		{"scene": HOUSE_HUT, "pos": Vector3(-13.5, slope_y(-18.5) + 3.8, -18.5), "rot": -80.0, "sc": Vector3(1.1, 1.05, 1.1), "blk": Vector3.ZERO},
		{"scene": HOUSE_TERRACE, "pos": Vector3(14.0, slope_y(-7.5) + 3.7, -7.5), "rot": 96.0, "sc": Vector3(1.05, 1.05, 1.05), "blk": Vector3.ZERO},
		{"scene": HOUSE_EYWAN, "pos": Vector3(14.5, slope_y(-17.0) + 4.1, -17.0), "rot": 88.0, "sc": Vector3(1.0, 1.0, 1.0), "blk": Vector3.ZERO},
		{"scene": HOUSE_TOWER, "pos": Vector3(-20.5, slope_y(-13.0) + 7.2, -13.0), "rot": -84.0, "sc": Vector3(1.1, 1.15, 1.1), "blk": Vector3.ZERO},
		{"scene": HOUSE_TERRACE, "pos": Vector3(20.5, slope_y(-12.5) + 7.0, -12.5), "rot": 92.0, "sc": Vector3(1.08, 1.1, 1.08), "blk": Vector3.ZERO},
	]
	for hp in house_placements:
		var inst: Node3D = _place_prop(hp["scene"], hp["pos"], hp["rot"], hp["sc"], hp["blk"])
		if hp.has("key"):
			_burning_houses[String(hp["key"])] = inst
		# Camera sits at +X, +Z: foreground houses on the right side of the lane can pass
		# between the lens and Avîn, so give them the same dithered cutaway as the cave.
		var hpos: Vector3 = hp["pos"] as Vector3
		if hpos.x > 0.0 and hpos.x < 10.0:
			_setup_house_cutaway(inst)

	for z_wall in [-0.5, -8.5, -17.5, -25.0, -33.0]:
		_place_prop(WALL_SCENE, Vector3(-4.5, slope_y(z_wall), z_wall), 90.0)
		_place_prop(WALL_SCENE, Vector3(4.5, slope_y(z_wall + 1.4), z_wall + 1.4), 90.0)

	# --- Beat 3: Overturned Cart Bottleneck (z = -27) ---
	_place_prop(CART_SCENE, Vector3(-1.35, slope_y(-27.0), -27.0), 28.0, Vector3.ONE, Vector3(2.2, 1.6, 2.8))
	_place_prop(TANUR_SCENE, Vector3(3.4, slope_y(-29.5), -29.5), 40.0, Vector3.ONE, Vector3(1.2, 1.0, 1.2))

	# --- Beat 4 & 5: Searchlight Ridge & Rocky Limestone Pass ---
	var rock_placements: Array[Dictionary] = [
		{"pos": Vector3(-5.8, slope_y(-37.0), -37.0), "rot": 15.0,  "sc": Vector3(1.3, 1.2, 1.3)},
		{"pos": Vector3(5.6, slope_y(-39.5), -39.5),  "rot": -35.0, "sc": Vector3(1.4, 1.3, 1.2)},
		{"pos": Vector3(-6.2, slope_y(-47.0), -47.0), "rot": 60.0,  "sc": Vector3(1.7, 1.6, 1.5)},
		{"pos": Vector3(6.0, slope_y(-49.0), -49.0),  "rot": -20.0, "sc": Vector3(1.6, 1.8, 1.5)},
		{"pos": Vector3(-5.2, slope_y(-56.5), -56.5), "rot": 40.0,  "sc": Vector3(2.0, 2.2, 1.8)},
		{"pos": Vector3(5.4, slope_y(-57.5), -57.5),  "rot": -55.0, "sc": Vector3(2.1, 2.3, 1.9)},
		{"pos": Vector3(-1.8, slope_y(-63.0), -63.0), "rot": 10.0,  "sc": Vector3(2.4, 1.6, 2.0)},
		{"pos": Vector3(2.6, slope_y(-63.5), -63.5),  "rot": -30.0, "sc": Vector3(2.2, 1.8, 2.0)},
	]
	for rp in rock_placements:
		_place_prop(ROCK_SCENE, rp["pos"], rp["rot"], rp["sc"])

	var oak_placements: Array[Dictionary] = [
		{"pos": Vector3(-5.6, slope_y(-42.5), -42.5), "rot": 20.0,  "sc": Vector3(1.05, 1.05, 1.05)},
		{"pos": Vector3(5.8, slope_y(-45.5), -45.5),  "rot": -45.0, "sc": Vector3(1.15, 1.1, 1.15)},
		{"pos": Vector3(-4.4, slope_y(-53.5), -53.5), "rot": 85.0,  "sc": Vector3(1.2, 1.2, 1.2)},
		{"pos": Vector3(4.8, slope_y(-55.0), -55.0),  "rot": -15.0, "sc": Vector3(1.0, 1.0, 1.0)},
	]
	for op in oak_placements:
		var oak_inst: Node3D = _place_prop(OAK_SCENE, op["pos"], op["rot"], op["sc"])
		_sway_nodes.append(oak_inst)

	var pass_light := OmniLight3D.new()
	pass_light.name = "MountainPassGlow"
	pass_light.light_color = Color("#9EAAB5")
	pass_light.light_energy = 3.2
	pass_light.omni_range = 14.0
	pass_light.position = Vector3(0.0, slope_y(-58.0) + 3.2, -58.0)
	env_root.add_child(pass_light)


func _build_cozy_village_details() -> void:
	# --- Authentic Kurdish Village Life ("Zerbrechliche Wärme": deeply lived-in home interrupted in 1988) ---
	# 1. Family Courtyard: glowing çira oil lamp beside doorstep keepsakes, leaning tembûr, hanging kelîm, dried pomegranates & courtyard pomegranate tree
	_place_prop(CIRA_LAMP_SCENE, Vector3(-3.45, slope_y(4.35), 4.35), 25.0, Vector3(1.15, 1.15, 1.15))
	_place_prop(TEMBUR_SCENE, Vector3(-4.15, slope_y(5.55), 5.55), 78.0, Vector3(1.05, 1.05, 1.05))
	_place_prop(KUZE_JUGS_SCENE, Vector3(2.95, slope_y(6.75), 6.75), -35.0, Vector3(1.05, 1.05, 1.05))
	_place_prop(DRIED_POM_SCENE, Vector3(-3.85, slope_y(3.35) + 0.65, 3.35), 90.0, Vector3(0.95, 0.95, 0.95))
	_place_prop(DRIED_POM_SCENE, Vector3(4.35, slope_y(6.15) + 0.45, 6.15), -82.0, Vector3(0.95, 0.95, 0.95))
	var pom_courtyard: Node3D = _place_prop(POM_TREE_SCENE, Vector3(4.2, slope_y(8.0), 8.0), 32.0, Vector3(1.05, 1.05, 1.05))
	_sway_nodes.append(pom_courtyard)

	# 2. Hanging woven Kurdish kelîm rugs draped over village balconies & walls
	_place_prop(HANGING_KELIM_SCENE, Vector3(-4.52, slope_y(4.5) + 1.48, 3.65), 90.0, Vector3(1.0, 1.0, 1.0))
	_place_prop(HANGING_KELIM_SCENE, Vector3(5.35, slope_y(-2.8) + 1.48, -2.10), -86.0, Vector3(1.0, 1.0, 1.0))
	_place_prop(HANGING_KELIM_SCENE, Vector3(-5.55, slope_y(-12.5) + 1.50, -11.75), 86.0, Vector3(1.0, 1.0, 1.0))

	# 3. Arched carved limestone village spring (kanî) with copper jugs, soft oil lamp & tall spîndar poplars
	_place_prop(STONE_KANI_SCENE, Vector3(4.35, slope_y(0.25), 0.25), -84.0, Vector3(1.0, 1.0, 1.0), Vector3(1.4, 1.6, 1.8))
	_place_prop(KUZE_JUGS_SCENE, Vector3(3.65, slope_y(1.15), 1.15), 40.0, Vector3(0.95, 0.95, 0.95))
	_place_prop(CIRA_LAMP_SCENE, Vector3(3.95, slope_y(0.25) + 0.50, 0.25), -40.0, Vector3(1.05, 1.05, 1.05))
	# Slender spîndar poplars and terraced baxçe orchard trees along the village spring & lower terraces
	var village_trees: Array[Dictionary] = [
		{"scene": POPLAR_SCENE, "pos": Vector3(6.4, slope_y(1.8), 1.8),     "rot": 15.0,  "sc": Vector3(0.95, 1.02, 0.95)},
		{"scene": POPLAR_SCENE, "pos": Vector3(7.2, slope_y(-1.2), -1.2),   "rot": -42.0, "sc": Vector3(0.88, 0.92, 0.88)},
		{"scene": POPLAR_SCENE, "pos": Vector3(-7.4, slope_y(6.2), 6.2),    "rot": 65.0,  "sc": Vector3(0.92, 0.96, 0.92)},
		{"scene": WALNUT_SCENE, "pos": Vector3(8.4, slope_y(6.5), 6.5),     "rot": -28.0, "sc": Vector3(0.92, 0.90, 0.92)},
		{"scene": WALNUT_SCENE, "pos": Vector3(-8.2, slope_y(-5.5), -5.5),  "rot": 48.0,  "sc": Vector3(0.88, 0.86, 0.88)},
	]
	for vt in village_trees:
		var vt_inst: Node3D = _place_prop(vt["scene"], vt["pos"], vt["rot"], vt["sc"])
		_sway_nodes.append(vt_inst)
	var kani_lt := OmniLight3D.new()
	kani_lt.light_color = Color("#FFAE48")
	kani_lt.light_energy = 1.65
	kani_lt.omni_range = 6.2
	kani_lt.position = Vector3(3.75, slope_y(0.25) + 0.95, 0.25)
	env_root.add_child(kani_lt)

	# 4. Hand-hewn Hawraman wooden roof ladders leaning against terraced mudbrick houses
	_place_prop(WOODEN_LADDER_SCENE, Vector3(-4.65, slope_y(-3.2), -3.2), 92.0, Vector3(1.0, 1.05, 1.0))
	_place_prop(WOODEN_LADDER_SCENE, Vector3(4.55, slope_y(-10.4), -10.4), -92.0, Vector3(0.98, 1.0, 0.98))
	_place_prop(WOODEN_LADDER_SCENE, Vector3(-4.55, slope_y(-20.8), -20.8), 88.0, Vector3(1.02, 1.08, 1.02))

	# 5. Heartbreaking 1988 evacuation storytelling: hurriedly dropped suitcases & tied bohçe bundles along the alley
	_place_prop(FLEEING_BUNDLES_SCENE, Vector3(2.85, slope_y(-6.8), -6.8), -42.0, Vector3(1.05, 1.05, 1.05))
	_place_prop(FLEEING_BUNDLES_SCENE, Vector3(-2.95, slope_y(-17.8), -17.8), 55.0, Vector3(1.0, 1.0, 1.0))
	_place_prop(FLEEING_BUNDLES_SCENE, Vector3(2.75, slope_y(-30.5), -30.5), -110.0, Vector3(0.98, 0.98, 0.98))
	var pom_alley: Node3D = _place_prop(POM_TREE_SCENE, Vector3(-4.7, slope_y(-8.0), -8.0), -45.0, Vector3(0.95, 0.95, 0.95))
	_sway_nodes.append(pom_alley)

	# 6. Weathered shepherd stone ruins & windswept gnarled berû oaks framing the stark rocky mountain pass
	_place_prop(STONE_RUIN_SCENE, Vector3(-4.8, slope_y(-37.5), -37.5), 18.0, Vector3(1.05, 1.05, 1.05))
	_place_prop(STONE_RUIN_SCENE, Vector3(5.0, slope_y(-47.5), -47.5), -158.0, Vector3(1.15, 1.1, 1.15))
	var pass_oak_l: Node3D = _place_prop(GNARLED_OAK_SCENE, Vector3(-5.8, slope_y(-43.5), -43.5), 24.0, Vector3(1.15, 1.15, 1.15))
	var pass_oak_r: Node3D = _place_prop(GNARLED_OAK_SCENE, Vector3(6.2, slope_y(-53.0), -53.0), -135.0, Vector3(1.25, 1.2, 1.25))
	_sway_nodes.append(pass_oak_l)
	_sway_nodes.append(pass_oak_r)
	# Secondary Zagros forest-steppe flora on the rocky pass: wild pistachio scrub, ledge juniper & fallen oak deadwood
	var pass_scrub: Array[Dictionary] = [
		{"scene": PISTACHIO_SCENE, "pos": Vector3(5.6, slope_y(-38.2), -38.2),  "rot": 35.0,  "sc": Vector3(0.95, 0.95, 0.95)},
		{"scene": PISTACHIO_SCENE, "pos": Vector3(-6.4, slope_y(-49.8), -49.8), "rot": -75.0, "sc": Vector3(1.05, 1.0, 1.05)},
		{"scene": JUNIPER_SCENE,   "pos": Vector3(-4.9, slope_y(-40.5), -40.5), "rot": 18.0,  "sc": Vector3(0.95, 0.95, 0.95)},
		{"scene": JUNIPER_SCENE,   "pos": Vector3(5.1, slope_y(-50.2), -50.2),  "rot": -120.0,"sc": Vector3(1.0, 1.0, 1.0)},
		{"scene": DEADWOOD_SCENE,  "pos": Vector3(-5.1, slope_y(-44.6), -44.6), "rot": 42.0,  "sc": Vector3(0.95, 0.95, 0.95)},
		{"scene": DEADWOOD_SCENE,  "pos": Vector3(5.3, slope_y(-54.2), -54.2),  "rot": -60.0, "sc": Vector3(1.0, 1.0, 1.0)},
	]
	for ps in pass_scrub:
		var ps_inst: Node3D = _place_prop(ps["scene"], ps["pos"], ps["rot"], ps["sc"])
		if ps["scene"] != DEADWOOD_SCENE:
			_sway_nodes.append(ps_inst)

	# Authentic 1988 Kurdish night lighting: traditional brass çira oil lamps on dry-stone walls
	# and a hand-wrapped oak torch (meşale) by the upper alley — zero fairytale street-lamp posts,
	# and the rocky pass (z < -36) remains exposed & dark beneath the helicopter searchlight!
	var cira_wall_spots: Array[Dictionary] = [
		{"pos": Vector3(-4.15, slope_y(-8.5) + 0.72, -8.5),   "rot": 20.0,  "energy": 1.35},
		{"pos": Vector3(4.15, slope_y(-16.1) + 0.72, -16.1),  "rot": -35.0, "energy": 1.30},
	]
	for cs in cira_wall_spots:
		_place_prop(CIRA_LAMP_SCENE, cs["pos"], cs["rot"], Vector3(1.1, 1.1, 1.1))
		var lt := OmniLight3D.new()
		lt.light_color = Color("#FFA43E")
		lt.light_energy = cs["energy"]
		lt.omni_range = 5.4
		lt.position = cs["pos"] + Vector3(0.0, 0.48, 0.0)
		env_root.add_child(lt)

	# Burning Kurdish pine/oak torch (meşale) in stacked stones near the alley bottleneck
	var torch_pos := Vector3(3.45, slope_y(-25.6), -25.6)
	_place_prop(TORCH_MESALE_SCENE, torch_pos, -18.0, Vector3(1.0, 1.0, 1.0))
	var torch_fire := FIRE_SCENE.instantiate() as FireEmitter
	torch_fire.position = torch_pos + Vector3(0.0, 1.48, 0.0)
	torch_fire.base_energy = 2.4
	torch_fire.light_range = 7.0
	torch_fire.fire_scale = 0.20
	torch_fire.cast_shadows = false
	fires_root.add_child(torch_fire)

	# Grounded muted Zagros highland thyme shrubs & sparse wild grass tufts beside dry-stone walls & pass
	var shrub_coords: Array[Vector2] = [
		Vector2(-3.6, 8.8), Vector2(3.8, 3.8), Vector2(-4.1, -1.8),
		Vector2(4.0, -14.5), Vector2(-4.2, -34.5), Vector2(4.3, -41.0),
		Vector2(-4.5, -49.0), Vector2(4.2, -52.5), Vector2(-3.8, -55.5),
	]
	for i in range(shrub_coords.size()):
		var c: Vector2 = shrub_coords[i]
		var sc: float = 0.85 + float(i % 3) * 0.22
		var sh_scene: PackedScene = SHRUB_THYME_SCENE if (i % 2 == 0) else TUFT_SCENE
		var t_inst: Node3D = _place_prop(sh_scene, Vector3(c.x, slope_y(c.y), c.y), float(i * 47), Vector3(sc, sc, sc))
		_sway_nodes.append(t_inst)

	# Sparse dry mountain thistles & dusty-lavender steppe herbs at courtyard wall & pass rocks
	var flower_coords: Array[Vector2] = [
		Vector2(-3.4, 7.6), Vector2(3.4, 4.6), Vector2(-3.9, -51.5), Vector2(3.8, -54.5),
	]
	for i in range(flower_coords.size()):
		var c: Vector2 = flower_coords[i]
		var f_inst: Node3D = _place_prop(FLOWER_SCENE, Vector3(c.x, slope_y(c.y), c.y), float(i * 63), Vector3(0.95, 0.95, 0.95))
		_sway_nodes.append(f_inst)


func _build_cobblestone_path() -> void:
	# Handcrafted weathered Zagros limestone stepping slabs guiding the eye uphill
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color("#9A9082")
	stone_mat.roughness = 0.96
	OrganicFX.apply_ground_detail(stone_mat, 0.06)
	stone_mat.vertex_color_use_as_albedo = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 1988
	var shape_rng := RandomNumberGenerator.new()
	shape_rng.seed = 19880
	var z: float = 9.2
	while z > -57.0:
		var count: int = 2 if z > -32.0 else 1
		for _k in range(count):
			var sx: float = rng.randf_range(-2.2, 2.2)
			var sz: float = z + rng.randf_range(-0.55, 0.55)
			var slab := MeshInstance3D.new()
			var footprint := Vector2(rng.randf_range(0.65, 1.25), rng.randf_range(0.55, 1.05)) * shape_rng.randf_range(0.85, 1.15)
			slab.mesh = OrganicFX.flagstone_mesh(shape_rng, footprint, 0.08)
			slab.material_override = stone_mat
			slab.position = Vector3(sx, slope_y(sz) + 0.015, sz)
			slab.rotation_degrees = Vector3(rng.randf_range(-2.0, 2.0) - (9.8 if sz < 2.0 and sz > -54.0 else 0.0), rng.randf_range(-22.0, 22.0), rng.randf_range(-2.0, 2.0))
			env_root.add_child(slab)
		z -= rng.randf_range(1.65, 2.35)


func _build_wall_rubble() -> void:
	# Fallen mudbrick and limestone chips heaped against the alley house fronts, with
	# the odd grass tuft pushing through, so walls meet the ground instead of floating
	# on it. The family house (-x, z 4.5) is left clear for the doorstep choice props.
	var fronts: Array[Vector2] = [
		Vector2(1.0, 6.4), Vector2(-1.0, -3.8), Vector2(1.0, -2.8), Vector2(-1.0, -12.5),
		Vector2(1.0, -11.0), Vector2(-1.0, -21.5), Vector2(1.0, -19.5), Vector2(-1.0, -29.5),
	]
	var tones: Array[Color] = [Color("#6B5546"), Color("#5A5652"), Color("#4A3B32"), Color("#7A6A5C")]
	var rubble_mat := StandardMaterial3D.new()
	rubble_mat.vertex_color_use_as_albedo = true
	rubble_mat.roughness = 0.95
	OrganicFX.apply_ground_detail(rubble_mat, 0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = 880316
	for front in fronts:
		var side: float = front.x
		for _cluster in range(rng.randi_range(2, 3)):
			var cz: float = front.y + rng.randf_range(-2.3, 2.3)
			var cx: float = side * rng.randf_range(4.35, 4.85)
			for _r in range(rng.randi_range(3, 6)):
				var rz: float = cz + rng.randf_range(-0.45, 0.45)
				var rx: float = cx + side * rng.randf_range(-0.15, 0.3)
				var chip := MeshInstance3D.new()
				var s: float = rng.randf_range(0.14, 0.38)
				chip.mesh = OrganicFX.flagstone_mesh(rng, Vector2(s, s * rng.randf_range(0.7, 1.1)), s * rng.randf_range(0.45, 0.8))
				chip.material_override = _tinted_rubble(rubble_mat, tones[rng.randi() % tones.size()])
				chip.position = Vector3(rx, slope_y(rz) + s * 0.18, rz)
				chip.rotation_degrees = Vector3(rng.randf_range(-24.0, 24.0), rng.randf_range(0.0, 360.0), rng.randf_range(-24.0, 24.0))
				env_root.add_child(chip)
			if rng.randf() < 0.55:
				var tz: float = cz + rng.randf_range(-0.6, 0.6)
				var ts: float = rng.randf_range(0.5, 0.75)
				var tuft: Node3D = _place_prop(TUFT_SCENE, Vector3(side * rng.randf_range(4.3, 4.7), slope_y(tz), tz), rng.randf_range(0.0, 360.0), Vector3(ts, ts, ts))
				_sway_nodes.append(tuft)


func _tinted_rubble(base: StandardMaterial3D, tone: Color) -> StandardMaterial3D:
	if not _rubble_mats.has(tone):
		var m := base.duplicate() as StandardMaterial3D
		m.albedo_color = tone.lightened(0.35)
		_rubble_mats[tone] = m
	return _rubble_mats[tone]


func _build_global_embers() -> void:
	# Drifting warm embers & fine ash floating gently across the entire village night air
	var embers := GPUParticles3D.new()
	embers.name = "GlobalVillageEmbers"
	embers.position = Vector3(0.0, 6.0, -18.0)
	embers.amount = 90
	embers.lifetime = 6.0
	embers.preprocess = 4.0
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(14.0, 5.0, 32.0)
	proc.direction = Vector3(0.45, 0.65, -0.35)
	proc.spread = 35.0
	proc.initial_velocity_min = 0.65
	proc.initial_velocity_max = 1.65
	proc.gravity = Vector3(0.25, 0.15, -0.15)
	proc.scale_min = 0.04
	proc.scale_max = 0.10
	proc.color = Color("#FFAE42")
	embers.process_material = proc
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.45, 0.45, 0.45)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#FFC15E")
	mat.emission_enabled = true
	mat.emission = Color("#E85D22")
	mat.emission_energy_multiplier = 2.4
	mesh.material = mat
	embers.draw_pass_1 = mesh
	env_root.add_child(embers)


func _build_zagros_backdrop_mountains() -> void:
	# Continuous folded Zagros limestone escarpments & broad flat-topped anticlinal ridges
	# framing the open mountain valley above the burning village & pass.
	var peaks: Array[Dictionary] = [
		{"scene": CLIFF_WALL, "pos": Vector3(-42.0, 3.0, -34.0),  "rot": 78.0,   "sc": Vector3(1.9, 1.5, 1.5)},
		{"scene": CLIFF_WALL, "pos": Vector3(44.0, 2.0, -40.0),   "rot": -82.0,  "sc": Vector3(2.0, 1.6, 1.5)},
		{"scene": MTN_PEAK,   "pos": Vector3(-56.0, 2.0, -104.0), "rot": 18.0,   "sc": Vector3(2.2, 1.9, 1.8)},
		{"scene": MTN_PEAK,   "pos": Vector3(8.0, 3.0, -132.0),   "rot": -8.0,   "sc": Vector3(2.6, 2.2, 2.0)},
		{"scene": MTN_PEAK,   "pos": Vector3(72.0, 0.0, -108.0),  "rot": -22.0,  "sc": Vector3(2.3, 1.9, 1.9)},
		{"scene": MTN_PEAK,   "pos": Vector3(-76.0, 4.0, -68.0),  "rot": 52.0,   "sc": Vector3(1.9, 1.7, 1.7)},
		{"scene": MTN_PEAK,   "pos": Vector3(78.0, 3.0, -64.0),   "rot": -48.0,  "sc": Vector3(2.0, 1.7, 1.7)},
	]
	for p in peaks:
		_place_prop(p["scene"], p["pos"], p["rot"], p["sc"])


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

	# 4. Upper-alley left eywan house (upper & lower window flames + charred roof debris on upper roof)
	if _burning_houses.has("upper_eywan"):
		var eywan: Node3D = _burning_houses["upper_eywan"]
		_attach_roof_fire(eywan, Vector3(-0.35, 4.78, -0.12), 8.0, 20.0, 1.22, false)
		_attach_window_fire(eywan, Vector3(-1.55, 3.66, -1.14), Vector3(0.0, 0.0, -1.0), Vector2(0.62, 0.74), 3.6, 10.5, 0.74)
		_attach_window_fire(eywan, Vector3(0.75, 3.66, -1.14), Vector3(0.0, 0.0, -1.0), Vector2(0.62, 0.74), 3.4, 10.0, 0.70)
		_attach_window_fire(eywan, Vector3(1.35, 1.80, -2.04), Vector3(0.0, 0.0, -1.0), Vector2(0.64, 0.74), 3.2, 9.5, 0.68)
		_build_charred_roof_debris(eywan, Vector3(-0.35, 4.78, -0.12))

	# 5. Upper hillside stone tower (half-collapsed roof + glowing upper windows)
	if _burning_houses.has("hill_tower"):
		var htower: Node3D = _burning_houses["hill_tower"]
		_attach_roof_fire(htower, Vector3(0.05, 4.65, -0.12), 9.5, 24.0, 1.45, false, true)
		_attach_window_fire(htower, Vector3(-0.85, 3.82, -1.72), Vector3(0.0, 0.0, -1.0), Vector2(0.60, 0.74), 3.8, 12.0, 0.78)
		_attach_window_fire(htower, Vector3(0.88, 3.82, -1.72), Vector3(0.0, 0.0, -1.0), Vector2(0.60, 0.74), 3.5, 11.5, 0.72)

	# Ground-level fires: courtyard tanûr & burning rubble beside the overturned cart
	var ground_fires: Array[Dictionary] = [
		{"pos": Vector3(3.5, slope_y(5.8) + 1.0, 5.8),      "energy": 2.4, "range": 7.5,  "scale": 0.4,  "shadow": false},
		{"pos": Vector3(-2.6, slope_y(-28.0) + 0.5, -28.0), "energy": 4.2, "range": 12.0, "scale": 0.65, "shadow": false},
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
	dust.restart()
	AudioManager.play_foley("wood")
	AudioManager.play_foley("fire")
	camera_rig.shake(0.15, 0.48)
	if _tower_roof_fire != null:
		_tower_roof_fire.base_energy = 9.2
		_tower_roof_fire.trigger_collapse_flare(2.0)
	for wf in _tower_window_fires:
		if wf != null:
			wf.trigger_collapse_flare(1.5)


func _build_searchlight() -> void:
	var sl := SEARCHLIGHT_SCRIPT.new() as SearchlightSweep
	sl.name = "HelicopterSearchlight"
	sl.position = Vector3(-16.0, slope_y(-45.0) + 18.0, -40.0)
	sl.sweep_center = Vector3(0.0, slope_y(-46.0), -46.0)
	sl.sweep_span_x = 8.5
	sl.sweep_span_z = 6.0
	sl.target = avin
	sl.is_target_exposed = func() -> bool:
		return not _hiding_from_beam and GameState.can_player_move()
	sl.target_spotted.connect(_on_searchlight_spotted)
	env_root.add_child(sl)
	_searchlight = sl


# Uphill escape line through the alley (x, z): weaves past the bundles, threads the
# gap between the overturned cart (-1.35, -27) and the tanûr (3.4, -29.5), and ends on
# the pass, short of the rocks and the mountain behind it. Villagers fade out over the
# last few metres, as if dropping out of sight beyond the crest, and free themselves.
const FLEE_SKELETON: Array[Vector2] = [
	Vector2(0.6, -8.0), Vector2(0.9, -16.0), Vector2(1.2, -23.0), Vector2(1.1, -27.5),
	Vector2(0.9, -32.0), Vector2(0.4, -40.0), Vector2(0.1, -48.0), Vector2(0.0, -55.0),
	Vector2(0.0, -60.5),
]
const K := VillagerLook.Kind

## Groups of villagers leaving their houses. Each group is released once Avîn climbs
## past `trigger_z`, so it appears ahead of her, in view. `from` is the house's front
## door, just outside the wall (where they fade in), `step` where they reach the alley;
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
		# A young man running out of the terraced house on the right.
		{"trigger_z": 1.0, "from": Vector2(5.1, -1.85), "step": Vector2(2.5, -2.6), "speed": 4.6, "members": [
			{"kind": K.MAN}]},
		# A mother with her two children from the terraced house.
		{"trigger_z": -3.0, "from": Vector2(-5.1, -13.1), "step": Vector2(-2.2, -13.0), "speed": 3.3, "members": [
			{"kind": K.WOMAN, "carrying": true}, {"kind": K.BOY}, {"kind": K.GIRL}]},
		# An old man alone with his stick; Avîn will overtake him.
		{"trigger_z": -6.0, "from": Vector2(4.65, -10.8), "step": Vector2(2.4, -11.6), "speed": 1.5, "members": [
			{"kind": K.OLD_MAN}]},
		# Three generations from the eywan house, held to the grandmother's pace.
		{"trigger_z": -12.0, "from": Vector2(-4.9, -21.3), "step": Vector2(-1.8, -21.0), "speed": 1.9, "members": [
			{"kind": K.OLD_WOMAN}, {"kind": K.MAN, "carrying": true}, {"kind": K.GIRL}, {"kind": K.WOMAN}]},
		# A young couple running out of the tower across the alley.
		{"trigger_z": -14.0, "from": Vector2(4.9, -19.2), "step": Vector2(2.2, -20.2), "speed": 4.1, "members": [
			{"kind": K.WOMAN}, {"kind": K.MAN, "carrying": true}]},
		# Grandfather and grandson from the last hut before the cart.
		{"trigger_z": -21.0, "from": Vector2(-5.0, -30.35), "step": Vector2(-0.8, -31.0), "speed": 2.0, "members": [
			{"kind": K.OLD_MAN}, {"kind": K.BOY}]},
		# Stragglers stepping out of the dark scrub below the rocks on the right.
		{"trigger_z": -30.0, "from": Vector2(4.3, -36.2), "step": Vector2(2.0, -39.0), "speed": 3.6, "members": [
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
	# An old man under the tower on the right, head down.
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
		sv.position = _flee_point(at.x, at.y)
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
		pts.append(_flee_point(from.x, from.y + lane * 0.2)) # through the doorway, nearly single file
		pts.append(_flee_point(step.x + lane, step.y))
		for sk in FLEE_SKELETON:
			if sk.y < step.y - 1.5:
				# Squeeze into single file through the cart/tanûr gap.
				var squeeze: float = 0.3 if (sk.y < -24.0 and sk.y > -33.0) else 1.0
				pts.append(_flee_point(sk.x + lane * squeeze, sk.y))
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
	_escort.sit_spot = _flee_point(GULE_SIT.x, GULE_SIT.y)
	var spots := PackedVector3Array()
	for k in GULE_KIDS:
		spots.append(_flee_point(k.x, k.y))
	_escort.kid_spots = spots
	villagers_root.add_child(_escort)


## Ground height at (x, z), matching the terrain's raised flanks beyond the alley.
func _flee_point(x: float, z: float) -> Vector3:
	return Vector3(x, slope_y(z) + maxf(0.0, absf(x) - 4.8) * 0.34, z)


func _add_corridor_trigger(trigger_name: String, z_pos: float, width: float, callback: Callable) -> void:
	var area := Area3D.new()
	area.name = trigger_name
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = Vector3(0.0, slope_y(z_pos) + 1.5, z_pos)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, 4.0, 2.0)
	cs.shape = box
	area.add_child(cs)
	var triggered: Array[bool] = [false]
	area.body_entered.connect(func(body: Node3D) -> void:
		if body == avin and not triggered[0]:
			triggered[0] = true
			callback.call()
	)
	triggers_root.add_child(area)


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
	_add_corridor_trigger("GrandmotherFarewellTrigger", -49.5, 12.0, func() -> void:
		if GameState.prologue_escort == "escorting" and _escort != null:
			dialogue_box.start_dialogue("grandmother_farewell")
	)
	_add_corridor_trigger("CartBottleneckTrigger", -25.0, 11.0, func() -> void:
		AudioManager.set_prologue_mix(0.75, 0.72)
		_trigger_whisper("cart_bottleneck")
	)
	_add_corridor_trigger("SearchlightRidgeTrigger", -40.0, 11.0, func() -> void:
		AudioManager.set_prologue_mix(0.35, 0.95)
		AudioManager.set_prologue_music_swell(-10.0)
		_trigger_whisper("searchlight_ridge")
		if GameState.prologue_escort == "escorting":
			GameState.set_objective("Lead Dapîr Gulê and the children past the berû oaks to the pass.")
		else:
			GameState.set_objective("Cross the limestone pass past the berû oaks.")
	)
	_add_corridor_trigger("MountainPassExitTrigger", -56.0, 12.0, func() -> void:
		if _pass_reached:
			return
		_pass_reached = true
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
	if _drifting_ash != null and avin != null:
		_drifting_ash.position = Vector3(avin.global_position.x, avin.global_position.y + 3.6, avin.global_position.z - 2.0)
		_drifting_ash.emitting = avin.global_position.z > -44.0

	# Smoothly shift night fog & moonlight toward cool pre-dawn alpine mist near the pass
	if avin != null and world_env != null and world_env.environment != null:
		var pass_t: float = clampf((-avin.global_position.z - 34.0) / 24.0, 0.0, 1.0)
		var env: Environment = world_env.environment
		env.fog_light_color = Color(0.18, 0.17, 0.21).lerp(Color(0.34, 0.42, 0.52), pass_t)
		env.volumetric_fog_albedo = Color(0.26, 0.25, 0.29).lerp(Color(0.46, 0.54, 0.62), pass_t)
		env.volumetric_fog_emission_energy = lerpf(0.22, 0.03, pass_t)
		if moon_light != null:
			moon_light.light_energy = lerpf(0.55, 0.85, pass_t)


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


func _trigger_whisper(node_id: String) -> void:
	if not _dialogue_data.has(node_id):
		return
	var entry: Dictionary = _dialogue_data[node_id]
	var lines: Array = entry.get("lines", [])
	if lines.is_empty():
		return
	var line: Dictionary = lines[0]
	hud.show_whisper(
		String(line.get("speaker", "")),
		String(line.get("accent", "#C98D38")),
		String(line.get("text", "")),
		5.5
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
	var roof_origin: Vector3 = Vector3(4.8, slope_y(-9.6) + 3.1, -9.4)
	if hut != null:
		roof_origin = hut.global_position + Vector3(-1.8, 2.75, 1.4)

	# Three charred roof beams that fall from the hut's roofline across the lane.
	var beam_specs: Array[Dictionary] = [
		{
			"len": 5.8, "rad": 0.16,
			"start_pos": roof_origin + Vector3(0.2, 0.35, -0.3),
			"start_rot": Vector3(8.0, 26.0, 32.0),
			"end_pos": _flee_point(-1.4, z - 0.15) + Vector3(0.0, 0.20, 0.0),
			"end_rot": Vector3(0.0, 9.0, 3.0),
			"delay": 0.06, "dur": 0.56,
		},
		{
			"len": 4.2, "rad": 0.13,
			"start_pos": roof_origin + Vector3(0.5, 0.15, 0.4),
			"start_rot": Vector3(-12.0, -34.0, 22.0),
			"end_pos": Vector3(2.4, slope_y(z) + 0.20, z + 0.35),
			"end_rot": Vector3(0.0, -12.0, 4.0),
			"delay": 0.14, "dur": 0.50,
		},
		{
			"len": 2.4, "rad": 0.11,
			"start_pos": roof_origin + Vector3(-0.1, 0.45, 0.1),
			"start_rot": Vector3(16.0, 58.0, -24.0),
			"end_pos": Vector3(-1.6, slope_y(z) + 0.12, z + 0.75),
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
	var rng := RandomNumberGenerator.new()
	rng.seed = 880811
	var falling_chips: Array[Dictionary] = []
	for _i in range(22):
		var rx: float = rng.randf_range(-4.4, 4.2)
		var rz: float = z + rng.randf_range(-0.6, 0.9)
		var chip := MeshInstance3D.new()
		var sz: float = rng.randf_range(0.16, 0.42)
		chip.mesh = OrganicFX.flagstone_mesh(rng, Vector2(sz, sz * rng.randf_range(0.7, 1.1)), sz * rng.randf_range(0.45, 0.8))
		chip.material_override = _tinted_rubble(rubble_mat, tones[rng.randi() % tones.size()])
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
		f.position = _flee_point(fx, z + 0.2) + Vector3(0.0, 0.15, 0.0)
		f.base_energy = 3.2
		f.light_range = 8.0
		f.fire_scale = 0.55
		root.add_child(f)
		fires.append(f)

	# Across the whole lane, wall to wall.
	var sb := StaticBody3D.new()
	sb.collision_layer = 4
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(11.0, 2.4, 1.6)
	cs.shape = box
	cs.position = Vector3(0.0, slope_y(z) + 1.2, z + 0.1)
	sb.add_child(cs)
	root.add_child(sb)
	WorldStyle.stylize(root)

	# Anyone still below the beam turns off between the houses instead.
	for v in villagers_root.get_children():
		if v is FleeingVillager and (v as Node3D).global_position.z > z - 0.8:
			var at: Vector3 = (v as Node3D).global_position
			var side: float = -1.0 if at.x < 0.0 else 1.0
			(v as FleeingVillager).waypoints = PackedVector3Array([_flee_point(side * 5.4, at.z + 1.2)])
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
	dust.position = Vector3(0.8, slope_y(z) + 0.5, z)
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
	await get_tree().create_timer(0.55).timeout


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
			_escort.stand_up_beside_avin()
			avin.set_supporting_left(true),
		_start_escort_walk
	)


func _start_escort_walk() -> void:
	GameState.is_transitioning = false
	GameState.prologue_escort = "escorting"
	GameState.set_movement_weight(ESCORT_SPEED)
	if _doorstep_zone != null:
		_doorstep_zone.available = false
	GameState.set_objective("Walk Dapîr Gulê and her grandchildren up to the mountain pass.")
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)


## Below the crest Dapîr and the children go on alone; Avîn watches them go.
func _part_from_grandmother() -> void:
	GameState.is_transitioning = true
	avin.set_supporting_left(false)
	_escort.release(GULE_CREST)
	GameState.prologue_escort = "done"
	GameState.set_movement_weight(0.76 if GameState.prologue_choice == "kelim" else 1.0)
	if _doorstep_zone != null:
		_doorstep_zone.available = GameState.prologue_choice == "" or GameState.prologue_choice == "nothing"
	avin.play_interaction("greet_talk", avin.global_position + Vector3(0.0, 0.0, -4.0))
	await get_tree().create_timer(2.4).timeout
	GameState.is_transitioning = false
	GameState.set_objective("Cross the limestone pass past the berû oaks.")
	GameState.save_game(avin.global_position, avin.visual_root.rotation.y, true)


## Whoever stands in the beam stops; Mam Rostem calls her down, she drops low where she
## is and waits until the light moves on. No game over.
func _on_searchlight_spotted() -> void:
	if _hiding_from_beam or GameState.is_dialogue_active or GameState.is_transitioning:
		return
	_hiding_from_beam = true
	GameState.is_transitioning = true
	hud.hide_interact_prompt()
	avin.stop_cinematic_walk()
	hud.show_whisper("Mam Rostem", "#8E9683", "Avîn! Down—out of the light!", 4.0)
	await get_tree().create_timer(0.35).timeout
	# With Dapîr Gulê on her arm she can only stand still and wait.
	if not avin.is_supporting():
		avin.play_interaction("duck_low", avin.global_position + Vector3(0.0, 0.0, -2.0), true, true)
	if _searchlight != null and _searchlight.is_holding():
		await _searchlight.target_lost
	await get_tree().create_timer(1.6).timeout
	avin.release_interaction_hold()
	GameState.is_transitioning = false
	await get_tree().create_timer(2.0).timeout
	_hiding_from_beam = false


func _begin_cinematic_pass_exit() -> void:
	GameState.is_transitioning = true
	hud.hide_interact_prompt()
	# Avin walks calmly forward into the alpine mist while camera rises toward the Zagros peaks
	avin.start_cinematic_walk(Vector3(0.0, slope_y(-63.0), -63.0), 2.15)
	camera_rig.begin_pass_cinematic_pan()
	await get_tree().create_timer(2.0).timeout
	chapter_transition.play_prologue_ending(GameState.prologue_choice)


func _on_continue_to_chapter1() -> void:
	SceneFader.change_scene("res://scenes/chapter1/Chapter1.tscn")

