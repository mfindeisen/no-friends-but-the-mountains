extends RefCounted
class_name WorldStyle

## One pass that pulls every chapter's 3D set into the game's pixel-art look.
##
## The Blender models come with flat single-colour materials, which read as smooth
## plastic next to the pixel UI and the pixel flames. After a chapter has built its
## set, `stylize(root)` walks the scene and gives each material a hand-drawn surface
## by its name:
##   foliage (canopies, shrubs, grass, moss)  -> stylized_foliage.gdshader: leaf
##                                              clumps, three light steps, wind
##   stone (limestone, cliffs, walls, cairns) -> pixel rock cracks and strata
##   wood (timber, bark, beams, poles)        -> pixel wood grain
##   earth (mud plaster, earthen roofs, clay) -> the ground's clay/ash detail
##   cloth (tarps, blankets, wool, burlap)    -> pixel weave
## Materials that already carry a texture (kelîm, photographs) are left alone.
## The detail textures are near-white, so each material keeps its own colour.
##
## `stylize_character(model)` is applied by HumanoidAnimator.bind_to_model: a soft
## rim light so the small figures stand out against the ground at night.

const FOLIAGE_SHADER: Shader = preload("res://assets/shaders/stylized_foliage.gdshader")
const SURFACE_SHADER: Shader = preload("res://assets/shaders/stylized_surface.gdshader")
const CHAR_ATLAS_SHADER: Shader = preload("res://assets/shaders/character_atlas.gdshader")
const CHAR_ATLAS_TEX: Texture2D = preload("res://assets/textures/characters/cast_detail_atlas.png")
const LEAF_TEX: Texture2D = preload("res://assets/textures/style/foliage_leaves.png")
const ROCK_TEX: Texture2D = preload("res://assets/textures/style/rock_detail.png")
const WOOD_TEX: Texture2D = preload("res://assets/textures/style/wood_grain.png")
const CLOTH_TEX: Texture2D = preload("res://assets/textures/style/cloth_weave.png")
const EARTH_TEX: Texture2D = preload("res://assets/textures/ground_detail.png")

enum Kind { NONE, FOLIAGE, STONE, WOOD, EARTH, CLOTH }

## Lower-case name fragments per kind, checked in this order (first match wins).
const KIND_KEYS: Array = [
	[Kind.FOLIAGE, ["foliage", "grass", "leaf", "moss", "shrub", "sage", "thyme"]],
	[Kind.CLOTH, ["tarp", "blanket", "wool", "burlap", "goathair", "linen", "felt", "bohce"]],
	[Kind.STONE, ["limestone", "stone", "rock", "strata", "slate", "cave", "cairn", "soot", "hearth", "marl", "scree", "talus", "dolomite", "crevice", "lichen"]],
	[Kind.WOOD, ["wood", "bark", "timber", "oak", "pole", "post", "firewood", "plank", "shutter"]],
	[Kind.EARTH, ["plaster", "earth", "roof", "clay", "mud", "ash", "terracotta"]],
]
## Names that look like a kind but are not (bloom inside "thyme" bundles, glowing
## embers, water, metal fittings on wooden objects...).
const EXCLUDE_KEYS: Array[String] = ["bloom", "ember", "glow", "flame", "water", "glass", "iron", "brass", "bronze", "copper", "skin", "hair", "eye"]

## Original material instance_id -> stylized copy, kept per chapter and cleared on exit
## so freed chapters' materials are never retained across scene changes.
static var _surface_cache: Dictionary = {}
static var _character_cache: Dictionary = {}
static var _char_atlas_mat: ShaderMaterial = null


static func get_character_atlas_material() -> ShaderMaterial:
	if _char_atlas_mat == null:
		_char_atlas_mat = ShaderMaterial.new()
		_char_atlas_mat.shader = CHAR_ATLAS_SHADER
		_char_atlas_mat.set_shader_parameter("detail_atlas", CHAR_ATLAS_TEX)
		_char_atlas_mat.set_shader_parameter("use_palette", false)
	return _char_atlas_mat


static func clear_cache() -> void:
	_surface_cache.clear()
	_character_cache.clear()


static func classify(mat_name: String) -> Kind:
	var n: String = mat_name.to_lower()
	for ex in EXCLUDE_KEYS:
		if n.contains(ex):
			return Kind.NONE
	for entry in KIND_KEYS:
		for key in entry[1]:
			if n.contains(key):
				return entry[0]
	return Kind.NONE


## Restyles every mesh below `root` (characters are skipped: they get
## stylize_character from their animator).
static func stylize(root: Node) -> void:
	_walk(root)


static func _walk(node: Node) -> void:
	if node is CharacterBody3D or node.is_in_group("characters"):
		return
	if node is MeshInstance3D:
		_stylize_mesh(node as MeshInstance3D)
	for c in node.get_children():
		_walk(c)


static func _stylize_mesh(mi: MeshInstance3D) -> void:
	if mi.mesh == null or mi.material_override != null:
		return
	for i in mi.mesh.get_surface_count():
		var mat := mi.get_active_material(i) as StandardMaterial3D
		if mat == null or mat.albedo_texture != null or mat.vertex_color_use_as_albedo:
			continue
		var styled: Material = _styled_for(mat)
		if styled != null:
			mi.set_surface_override_material(i, styled)


static func _styled_for(mat: StandardMaterial3D) -> Material:
	var key: int = mat.get_instance_id()
	if _surface_cache.has(key):
		return _surface_cache[key]
	var styled: Material = null
	match classify(mat.resource_name):
		Kind.FOLIAGE:
			styled = foliage_material(mat.albedo_color)
		Kind.STONE:
			styled = _textured(mat, ROCK_TEX, 0.09)
		Kind.WOOD:
			styled = _textured(mat, WOOD_TEX, 0.05)
		Kind.EARTH:
			styled = _textured(mat, EARTH_TEX, 0.08)
		Kind.CLOTH:
			styled = _textured(mat, CLOTH_TEX, 0.035)
	_surface_cache[key] = styled
	return styled


## Leaf-clump canopy material in the given colour (also used for procedural bushes).
static func foliage_material(color: Color) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = FOLIAGE_SHADER
	sm.set_shader_parameter("albedo", color)
	sm.set_shader_parameter("leaf_tex", LEAF_TEX)
	return sm


## Stylized surface (assets/shaders/stylized_surface.gdshader) in the source
## material's colour: pixel detail texture, three hard light steps, no gloss.
## Transparent materials keep their StandardMaterial3D (the shader is opaque).
static func _textured(src: StandardMaterial3D, tex: Texture2D, texel_m: float) -> Material:
	if src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return null
	var m := ShaderMaterial.new()
	m.shader = SURFACE_SHADER
	m.set_shader_parameter("albedo", src.albedo_color)
	m.set_shader_parameter("detail_tex", tex)
	m.set_shader_parameter("texel_m", texel_m)
	if src.emission_enabled:
		m.set_shader_parameter("emission_color", src.emission * src.emission_energy_multiplier)
	return m


## Soft rim light on a character's materials, so figures separate from the ground.
## Single-draw atlas rigs (`Mat_CastAtlas`) receive the shared character_atlas shader
## (keeping any per-character palette override applied by VillagerLook).
static func stylize_character(model: Node) -> void:
	if model is MeshInstance3D:
		var mi := model as MeshInstance3D
		if mi.mesh != null:
			for i in mi.mesh.get_surface_count():
				var ov := mi.get_surface_override_material(i)
				if ov is ShaderMaterial and (ov as ShaderMaterial).shader == CHAR_ATLAS_SHADER:
					continue
				var base_mat := mi.mesh.surface_get_material(i)
				if base_mat != null and base_mat.resource_name == "Mat_CastAtlas":
					mi.set_surface_override_material(i, get_character_atlas_material())
					continue
				var mat := mi.get_active_material(i) as StandardMaterial3D
				if mat == null or mat.rim_enabled:
					continue
				var key: int = mat.get_instance_id()
				if not _character_cache.has(key):
					var m := mat.duplicate() as StandardMaterial3D
					m.rim_enabled = true
					m.rim = 0.55
					m.rim_tint = 0.35
					_character_cache[key] = m
				mi.set_surface_override_material(i, _character_cache[key])
	for c in model.get_children():
		stylize_character(c)
