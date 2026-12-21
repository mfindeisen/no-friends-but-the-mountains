extends SceneTree

## A/B screenshots for render optimisations: at each station the same frame is captured
## once per variant, back to back (tree paused, camera settled), so differences come from
## the variant and not from the camera still moving between runs. Writes
## <out>/<chapter>_<station>_<variant>.png (variants: _set_variant below).
##   godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 \
##         --script res://tools/capture_compare.gd -- --out=/abs/dir [--only=prologue] \
##         [--variants=base,legacy] [--stations=4] [--size=1920x1080]
## Variants: base (as built), base2 (a second base shot: the noise floor, shaders keep
## animating while paused), legacy (3D at window size, before CozyStyleOverlay's world
## view), pcf_low / pcf_hard (sun shadow filter), atlas1k / atlas2k / atlas4k (sun
## shadow atlas), unmerged (SurfaceMerger, StaticBatcher and CharacterBatcher undone;
## characters then draw their original parts), unbatched (StaticBatcher undone), noproxy (ShadowProxies undone), charfull (figures without CharacterBatcher's base LOD), notwins (GPU particles instead of ParticleTwins' CPU twins),
## unskinned (CharacterBatcher undone), art1x (world view at one sample per art pixel, the automatic
## render scale's fast step), ortho (one shadow cascade), noshadow, perpixel (style shader
## on every window pixel, not once per art pixel), msaa (project MSAA on the supersampled view), style0 / style0pp / style7 (PS1 Calm look,
## the same per window pixel, Soft Miniature HD look).
## Compare the PNGs with any image diff; differences at the base2 level are noise.
## Do not reference project class_name symbols here (see capture_screenshots.gd).

const CHAPTERS: Array = [
	["prologue", "res://scenes/prologue/Prologue.tscn"],
	["chapter1", "res://scenes/chapter1/Chapter1.tscn"],
	["chapter2", "res://scenes/chapter2/Chapter2.tscn"],
	["chapter3", "res://scenes/chapter3/Chapter3.tscn"],
]
const ROUTE_Z: Dictionary = {
	"prologue": [1.5, -12.0, -33.0, -63.5],
}

var _out_dir: String = "user://compare"
var _only: String = ""
var _variants: PackedStringArray = PackedStringArray(["base"])
var _size: Vector2i = Vector2i(1280, 720)
var _max_stations: int = 4


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7)
		elif arg.begins_with("--variants="):
			_variants = arg.substr(11).split(",")
		elif arg.begins_with("--stations="):
			_max_stations = int(arg.substr(11))
		elif arg.begins_with("--size="):
			var wh: PackedStringArray = arg.substr(7).split("x")
			if wh.size() == 2:
				_size = Vector2i(int(wh[0]), int(wh[1]))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(_size)
	Engine.set_meta(&"fixed_render_scale", 2)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	_run.call_deferred()


## Applies (on=true) or undoes (on=false) a variant. Add new variants here.
func _set_variant(variant: String, on: bool, scene: Node) -> void:
	match variant:
		"base":
			pass
		"legacy":
			# Before the overlay's world view: 3D at window size, shader samples the screen.
			var ov: Node = scene.get_node_or_null("CozyStyleOverlay")
			if ov != null:
				ov.set("world_view_enabled", not on)
		"pcf_low", "pcf_hard":
			var q: int = RenderingServer.SHADOW_QUALITY_SOFT_LOW if variant == "pcf_low" else RenderingServer.SHADOW_QUALITY_HARD
			var cur: int = int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality", 2))
			RenderingServer.directional_soft_shadow_filter_set_quality(q if on else cur)
		"atlas2k", "atlas1k":
			var sz: int = 2048 if variant == "atlas2k" else 1024
			RenderingServer.directional_shadow_atlas_set_size(sz if on else int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 4096)), true)
		"atlas4k":
			RenderingServer.directional_shadow_atlas_set_size(4096 if on else int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 4096)), true)
		"unmerged":
			var sb = scene.get("_static_batcher")
			if sb != null and is_instance_valid(sb):
				sb.call("set_batched", not on)
			var cb = scene.get("_character_batcher")
			if cb != null and is_instance_valid(cb):
				cb.call("set_batched", not on)
			load("res://scripts/environment/surface_merger.gd").call("set_merged", scene, not on)
		"unbatched":
			var sb = scene.get("_static_batcher")
			if sb != null and is_instance_valid(sb):
				sb.call("set_batched", not on)
		"notwins":
			var tw = scene.get("_particle_twins")
			if tw != null and is_instance_valid(tw):
				tw.call("set_twinned", not on)
		"charfull":
			var cb = scene.get("_character_batcher")
			if cb != null and is_instance_valid(cb):
				cb.call("set_full_detail", on)
		"noproxy":
			var sp = scene.get("_shadow_proxies")
			if sp != null and is_instance_valid(sp):
				sp.call("set_batched", not on)
		"unskinned":
			var cb = scene.get("_character_batcher")
			if cb != null and is_instance_valid(cb):
				cb.call("set_batched", not on)
		"art1x":
			Engine.set_meta(&"fixed_render_scale", 1 if on else 2)
			var ov: Node = scene.get_node_or_null("CozyStyleOverlay")
			if ov != null:
				ov.set("supersample", 1 if on else 2)
		"msaa":
			# The project's MSAA (desktop 2x) on top of the 2 x 2 supersampled world view.
			var ov: Node = scene.get_node_or_null("CozyStyleOverlay")
			if ov != null:
				ov.set("msaa_with_supersampling", on)
		"perpixel":
			# Style shader on every window pixel instead of once per art pixel (art view).
			var ov: Node = scene.get_node_or_null("CozyStyleOverlay")
			if ov != null:
				ov.set("art_view_enabled", not on)
		"style0", "style0pp", "style7":
			# Another look (0 = PS1 Calm, 7 = Soft Miniature HD); "pp": per window pixel.
			var ov: Node = scene.get_node_or_null("CozyStyleOverlay")
			var gs: Node = root.get_node_or_null("GameState")
			if ov != null and gs != null:
				if on:
					ov.set_meta(&"_cmp_mode", gs.get("pixel_style_mode"))
				var mode: int = int(variant.substr(5, 1)) if on else int(ov.get_meta(&"_cmp_mode", 2))
				gs.set("pixel_style_mode", mode)
				ov.call("_apply_mode", mode)
				ov.set("art_view_enabled", not (on and variant.ends_with("pp")))
		"ortho":
			for l in scene.find_children("*", "DirectionalLight3D", true, false):
				(l as DirectionalLight3D).directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if on else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		"noshadow":
			for l in scene.find_children("*", "DirectionalLight3D", true, false):
				if on:
					l.set_meta(&"_cmp_sh", (l as Light3D).shadow_enabled)
					(l as Light3D).shadow_enabled = false
				else:
					(l as Light3D).shadow_enabled = l.get_meta(&"_cmp_sh", (l as Light3D).shadow_enabled)
		_:
			# Generic hook: the scene or an autoload may implement it while a feature is new.
			if scene.has_method("_compare_variant"):
				scene.call("_compare_variant", variant, on)


func _run() -> void:
	await _wait_frames(4)
	print("window ", root.size, " renderer ", RenderingServer.get_current_rendering_method())
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.set("prologue_choice", "kelim")
	for entry in CHAPTERS:
		if _only != "" and _only != entry[0]:
			continue
		await _chapter(entry[0], entry[1], gs)
	quit(0)


func _chapter(tag: String, path: String, gs: Node) -> void:
	if gs != null:
		gs.set("is_transitioning", false)
		gs.set("is_dialogue_active", false)
	change_scene_to_file(path)
	await _wait_frames(6)
	var scene: Node = current_scene
	await _skip_intro_and_dialogue(scene, gs)
	_hide_ui(scene)
	await _wait_frames(30)
	var stations: Array = [["start", null]]
	if ROUTE_Z.has(tag) and scene.has_method("path_x"):
		var ground = scene.get("_ground")
		for rz in ROUTE_Z[tag]:
			var rx: float = float(scene.call("path_x", rz))
			var ry: float = float(ground.call("height", rx, rz)) if ground != null else 0.0
			stations.append(["z%.0f" % rz, Vector3(rx, ry + 0.2, rz)])
	else:
		for z in get_nodes_in_group("interactable"):
			if z is Node3D and scene.is_ancestor_of(z):
				stations.append([String(z.name), (z as Node3D).global_position + Vector3(0.0, 0.2, 1.2)])
	stations = stations.slice(0, _max_stations)
	for st in stations:
		if st[1] != null:
			_move_avin(scene, st[1])
		paused = false
		await _wait_frames(150)
		paused = true
		for v in _variants:
			_set_variant(v, true, scene)
			await _wait_frames(4)
			await RenderingServer.frame_post_draw
			var img: Image = root.get_texture().get_image()
			var file: String = ProjectSettings.globalize_path(_out_dir).path_join("%s_%s_%s.png" % [tag, st[0], v])
			img.save_png(file)
			print("Captured ", file)
			_set_variant(v, false, scene)
		paused = false


func _hide_ui(scene: Node) -> void:
	for n in scene.find_children("*", "CanvasLayer", true, false):
		if n.name != "CozyStyleOverlay":
			(n as CanvasLayer).visible = false
	var fader: Node = root.get_node_or_null("SceneFader")
	if fader is CanvasLayer:
		(fader as CanvasLayer).visible = false


func _skip_intro_and_dialogue(scene: Node, gs: Node) -> void:
	if scene == null:
		return
	var ct: Node = scene.get_node_or_null("ChapterTransition")
	if ct != null:
		for n in ["Veil", "Center"]:
			var c: CanvasItem = ct.get_node_or_null(n) as CanvasItem
			if c != null:
				c.visible = false
	var dlg: Node = scene.get_node_or_null("DialogueBox")
	if dlg != null:
		dlg.call("_close_dialogue")
	if gs != null:
		gs.set("is_transitioning", false)
		gs.set("is_dialogue_active", false)
	await _wait_frames(4)


func _move_avin(scene: Node, pos: Vector3) -> void:
	var avin: Node3D = scene.get_node_or_null("Avin") as Node3D
	if avin != null:
		avin.global_position = pos
	var rig: Node3D = scene.get_node_or_null("CameraRig") as Node3D
	if rig != null and avin != null:
		rig.global_position = avin.global_position


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await process_frame
