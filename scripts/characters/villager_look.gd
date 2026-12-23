extends RefCounted
class_name VillagerLook

## Builds a recoloured villager model for any age and sex, shared by the fleeing crowd
## (FleeingVillager) and the people left at the edges of the alley (StrandedVillager).
##
## Adults use villager.glb (a man in şal û şapik) and avin.glb (a woman in kiras û
## fîstan). Children have their own rigs, child_boy.glb and child_girl.glb: about
## 1.25 m tall at scale 1 with a child's proportions (big head, short limbs, narrow
## shoulders); the boy is bareheaded and the girl wears two braids instead of the
## gold-coin hat and serpoş. All four rigs share pivot and material names, so the
## HumanoidAnimator and the recolouring below work on each of them.

const MAN_MODEL: PackedScene = preload("res://assets/models/villager.glb")
const WOMAN_MODEL: PackedScene = preload("res://assets/models/avin.glb")
const BOY_MODEL: PackedScene = preload("res://assets/models/child_boy.glb")
const GIRL_MODEL: PackedScene = preload("res://assets/models/child_girl.glb")

enum Kind { MAN, WOMAN, BOY, GIRL, OLD_MAN, OLD_WOMAN }

## Pelvis height of the adult rigs at scale 1; child rigs stand lower.
const ADULT_PELVIS_Y: float = 0.78

# Clothing palettes (sRGB). Avîn's own deep teal is left out so she stays distinct.
const SAPIK: Array[Color] = [Color("#767C65"), Color("#6E6253"), Color("#5E6470"), Color("#7A6A55"), Color("#4F4A48")]
const SAPIK_BOY: Array[Color] = [Color("#6F7A86"), Color("#7C6A58"), Color("#5F6E5A"), Color("#8A7A62")]
const CEMEDANI: Array[Color] = [Color("#FFFFFF"), Color("#E3B5A8"), Color("#D9D2C3")]
const SHIRT: Array[Color] = [Color("#F0EADE"), Color("#E4DCCB"), Color("#D8D4CC")]
const KIRAS: Array[Color] = [Color("#7D4E6B"), Color("#6E8A62"), Color("#4E6487"), Color("#8A3F45"), Color("#A07D50"), Color("#B06A78")]
const KIRAS_GIRL: Array[Color] = [Color("#C0566A"), Color("#D08A3C"), Color("#6E9A58"), Color("#7B68A8")]
const KIRAS_OLD: Array[Color] = [Color("#3A3438"), Color("#4A3F4A"), Color("#3F4048"), Color("#4B3A36")]
const ELEK: Array[Color] = [Color("#3B2A2E"), Color("#6B2F3A"), Color("#3F5A45"), Color("#8C6A2E"), Color("#2F3550")]
const SERPOS: Array[Color] = [Color("#F3EDE2"), Color("#FFFFFF"), Color("#E8C9C4"), Color("#D8CFA8")]
const SERPOS_OLD: Array[Color] = [Color("#F3EDE2"), Color("#FFFFFF"), Color("#2E2A2C")]
const RIBBON: Array[Color] = [Color("#B0303A"), Color("#2F6A8A"), Color("#C9A13A"), Color("#5A8A3A")]
const HAIR_SILVER := Color("#DAD8DD")

## Must match SLOT_NAMES in tools/gen_characters.py exactly.
const ATLAS_PALETTE_SIZE: int = 32
const ATLAS_SLOTS: Dictionary = {
	"Mat_TealKiras": 0, "Mat_TealDeep": 1, "Mat_BurgundyElek": 2, "Mat_CreamSerpos": 3,
	"Mat_CreamShade": 4, "Mat_CrimsonRib": 5, "Mat_HairDark": 6, "Mat_Skin_Avin": 7,
	"Mat_OliveSapik": 8, "Mat_OliveDark": 9, "Mat_OliveLapel": 10, "Mat_ShirtCream": 11,
	"Mat_Cemedani": 12, "Mat_Skin_Villager": 13, "Mat_PlumKiras": 14, "Mat_PlumVest": 15,
	"Mat_PlumHevri": 16, "Mat_Skin_Daye": 17, "Mat_MossKiras": 18, "Mat_SaffronElek": 19,
	"Mat_ApronLinen": 20, "Mat_GreenHevri": 21, "Mat_Skin_Sirin": 22, "Mat_GoldTrim": 23,
	"Mat_GoldCoin": 24, "Mat_KelimSash": 25, "Mat_HairSaltPep": 26, "Mat_HairSilver": 27,
	"Mat_HairChestnut": 28, "Mat_Skin_Rostem": 29, "Mat_HesenBeard": 30,
}


static func is_child(kind: Kind) -> bool:
	return kind == Kind.BOY or kind == Kind.GIRL


static func is_elder(kind: Kind) -> bool:
	return kind == Kind.OLD_MAN or kind == Kind.OLD_WOMAN


static func is_female(kind: Kind) -> bool:
	return kind in [Kind.WOMAN, Kind.GIRL, Kind.OLD_WOMAN]


## Instances, scales and recolours the model for `kind`. The returned node's scale
## is the body scale; children range from about 1.0 m (four or five years old) to
## 1.3 m (nine or ten).
static func build(kind: Kind, rng: RandomNumberGenerator) -> Node3D:
	var packed: PackedScene
	match kind:
		Kind.BOY: packed = BOY_MODEL
		Kind.GIRL: packed = GIRL_MODEL
		Kind.WOMAN, Kind.OLD_WOMAN: packed = WOMAN_MODEL
		_: packed = MAN_MODEL
	var model := packed.instantiate() as Node3D

	var body_scale: float = 1.0
	if is_child(kind):
		body_scale = rng.randf_range(0.8, 1.05)
	elif is_elder(kind):
		body_scale = rng.randf_range(0.93, 0.97)
	else:
		body_scale = rng.randf_range(0.96, 1.04)
	model.scale = Vector3.ONE * body_scale
	_apply_palette(model, kind, rng)
	return model


## A walking rig dressed as one particular character (Dayê, Mam Rostem): the named
## characters' own models are posed seated or standing and have no leg pivots, so
## whoever has to walk uses one of the rigs here with that character's colours.
## `colors` maps material names (Mat_TealKiras, Mat_HairDark, ...) to colours.
static func build_fixed(kind: Kind, colors: Dictionary, body_scale: float = 1.0) -> Node3D:
	var packed: PackedScene = WOMAN_MODEL if is_female(kind) and not is_child(kind) else MAN_MODEL
	if kind == Kind.BOY:
		packed = BOY_MODEL
	elif kind == Kind.GIRL:
		packed = GIRL_MODEL
	var model := packed.instantiate() as Node3D
	model.scale = Vector3.ONE * body_scale
	_recolor(model, colors, {})
	return model


## Leg length relative to an adult's, including body scale: scales gait speeds and
## the sitting/kneeling pelvis heights.
static func leg_ratio(model: Node3D) -> float:
	var base: float = ADULT_PELVIS_Y
	var skel := find_skeleton(model)
	if skel != null:
		var bi: int = skel.find_bone("Pelvis")
		if bi >= 0:
			base = skel.get_bone_rest(bi).origin.y
	else:
		var pelvis := find_by_prefix(model, "Pelvis")
		if pelvis != null:
			base = pelvis.position.y
	return base / ADULT_PELVIS_Y * model.scale.y


static func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := find_skeleton(c)
		if found != null:
			return found
	return null


static func _apply_palette(model: Node3D, kind: Kind, rng: RandomNumberGenerator) -> void:
	var colors: Dictionary = {}
	match kind:
		Kind.MAN, Kind.BOY, Kind.OLD_MAN:
			var pool: Array[Color] = SAPIK_BOY if kind == Kind.BOY else SAPIK
			var sapik: Color = pool[rng.randi() % pool.size()]
			colors["Mat_OliveSapik"] = sapik
			colors["Mat_OliveDark"] = sapik.darkened(0.18)
			colors["Mat_ShirtCream"] = SHIRT[rng.randi() % SHIRT.size()]
			colors["Mat_Cemedani"] = CEMEDANI[rng.randi() % CEMEDANI.size()]
			if kind == Kind.OLD_MAN:
				colors["Mat_HairDark"] = HAIR_SILVER
		Kind.WOMAN, Kind.GIRL, Kind.OLD_WOMAN:
			var pool: Array[Color] = KIRAS
			if kind == Kind.GIRL:
				pool = KIRAS_GIRL
			elif kind == Kind.OLD_WOMAN:
				pool = KIRAS_OLD
			var kiras: Color = pool[rng.randi() % pool.size()]
			colors["Mat_TealKiras"] = kiras
			colors["Mat_TealDeep"] = kiras.darkened(0.22)
			colors["Mat_BurgundyElek"] = ELEK[rng.randi() % ELEK.size()]
			var serpos_pool: Array[Color] = SERPOS_OLD if kind == Kind.OLD_WOMAN else SERPOS
			var serpos: Color = serpos_pool[rng.randi() % serpos_pool.size()]
			colors["Mat_CreamSerpos"] = serpos
			colors["Mat_CreamShade"] = serpos.darkened(0.08)
			if kind == Kind.GIRL:
				colors["Mat_CrimsonRib"] = RIBBON[rng.randi() % RIBBON.size()] # braid ties
			if kind == Kind.OLD_WOMAN:
				colors["Mat_HairDark"] = HAIR_SILVER
	_recolor(model, colors, {})


static func _recolor(node: Node, colors: Dictionary, cache: Dictionary) -> void:
	var mi := node as MeshInstance3D
	if mi != null and mi.mesh != null:
		for i in mi.mesh.get_surface_count():
			var base_mat := mi.mesh.surface_get_material(i)
			if base_mat != null and base_mat.resource_name == "Mat_CastAtlas":
				mi.set_surface_override_material(i, _make_atlas_palette_material(colors, cache))
				continue
			var mat := base_mat as StandardMaterial3D
			if mat == null or not colors.has(mat.resource_name):
				continue
			if not cache.has(mat.resource_name):
				var dup := mat.duplicate() as StandardMaterial3D
				dup.albedo_color = colors[mat.resource_name]
				cache[mat.resource_name] = dup
			mi.set_surface_override_material(i, cache[mat.resource_name])
	for c in node.get_children():
		_recolor(c, colors, cache)


static func _make_atlas_palette_material(colors: Dictionary, cache: Dictionary) -> ShaderMaterial:
	if colors.is_empty():
		return WorldStyle.get_character_atlas_material()
	if cache.has("__atlas_mat"):
		return cache["__atlas_mat"]
	var img := Image.create_empty(ATLAS_PALETTE_SIZE, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var any_set: bool = false
	for k in colors:
		if ATLAS_SLOTS.has(k):
			var c: Color = colors[k]
			img.set_pixel(int(ATLAS_SLOTS[k]), 0, Color(c.r, c.g, c.b, 1.0))
			any_set = true
	if not any_set:
		return WorldStyle.get_character_atlas_material()
	var tex := ImageTexture.create_from_image(img)
	var sm := WorldStyle.get_character_atlas_material().duplicate() as ShaderMaterial
	sm.set_shader_parameter("palette_tex", tex)
	sm.set_shader_parameter("use_palette", true)
	cache["__atlas_mat"] = sm
	return sm


## A plain oak walking stick, `length` long, centred on its own origin.
static func make_stick(length: float) -> MeshInstance3D:
	var stick := MeshInstance3D.new()
	stick.name = "WalkingStick"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.022
	cyl.bottom_radius = 0.028
	cyl.height = length
	cyl.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#6B4E36")
	mat.roughness = 0.9
	cyl.material = mat
	stick.mesh = cyl
	return stick


static func find_by_prefix(node: Node, prefix: String) -> Node3D:
	if node is Node3D and String(node.name).begins_with(prefix):
		return node as Node3D
	for c in node.get_children():
		var found := find_by_prefix(c, prefix)
		if found != null:
			return found
	return null
