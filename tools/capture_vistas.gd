extends SceneTree

## Mountain/backdrop check shots for a chapter: fixed vista cameras plus the gameplay camera
## at a few route stations, with the game's own look (shaders and overlay on).
## Do not reference project class_name symbols here (see capture_screenshots.gd).
##
## Run with:
##   godot --path . --script res://tools/capture_vistas.gd -- --no-save --out=/abs/dir [--only=prologue]

const CHAPTERS: Dictionary = {
	"prologue": "res://scenes/prologue/Prologue.tscn",
	"chapter1": "res://scenes/chapter1/Chapter1.tscn",
	"chapter2": "res://scenes/chapter2/Chapter2.tscn",
	"chapter3": "res://scenes/chapter3/Chapter3.tscn",
}
## Per chapter: [label, camera position, look-at target, fov, fog on].
const VISTAS: Dictionary = {
	"prologue": [
		["valley_from_south", Vector3(-6.0, 34.0, 46.0), Vector3(2.0, 12.0, -70.0), 55.0, true],
		["valley_from_south_nofog", Vector3(-6.0, 34.0, 46.0), Vector3(2.0, 12.0, -70.0), 55.0, false],
		["back_from_plateau", Vector3(-6.0, 32.0, -128.0), Vector3(4.0, 4.0, 0.0), 55.0, false],
		["east_gap", Vector3(-10.0, 30.0, -110.0), Vector3(120.0, 10.0, -150.0), 55.0, false],
		["gorge_eye", Vector3(0.0, 16.0, -40.0), Vector3(0.0, 18.0, -120.0), 60.0, false],
	],
	"chapter1": [
		["north_from_south", Vector3(0.0, 28.0, 46.0), Vector3(0.0, 8.0, -60.0), 55.0, false],
		["east_valley", Vector3(-10.0, 20.0, 10.0), Vector3(120.0, -10.0, -30.0), 55.0, false],
		["camp_eye", Vector3(6.0, 6.0, 14.0), Vector3(-10.0, 12.0, -40.0), 60.0, true],
	],
	"chapter2": [
		["north_from_south", Vector3(0.0, 28.0, 40.0), Vector3(0.0, 10.0, -90.0), 55.0, false],
		["east_gorge", Vector3(-6.0, 22.0, -10.0), Vector3(90.0, -20.0, -50.0), 55.0, false],
	],
	"chapter3": [
		["north_from_south", Vector3(0.0, 30.0, 40.0), Vector3(0.0, 0.0, -150.0), 55.0, false],
		["west", Vector3(0.0, 22.0, -30.0), Vector3(-90.0, 0.0, -10.0), 55.0, false],
		["crest_eye", Vector3(0.0, 11.0, -50.0), Vector3(0.0, 5.0, -200.0), 60.0, true],
	],
}
const STATIONS: Dictionary = {
	"prologue": [7.0, -16.0, -40.0, -72.0],
}

var _out_dir: String = "user://vistas"
var _only: String = ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	_run.call_deferred()


func _run() -> void:
	await _wait_frames(4)
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.set("prologue_choice", "kelim")
	for tag in CHAPTERS:
		if _only != "" and _only != tag:
			continue
		await _capture(tag, CHAPTERS[tag], gs)
	quit(0)


func _capture(tag: String, path: String, gs: Node) -> void:
	if gs != null:
		gs.set("is_transitioning", false)
		gs.set("is_dialogue_active", false)
	change_scene_to_file(path)
	await _wait_frames(6)
	var scene: Node = current_scene
	await _skip_intro(scene, gs)
	_hide_ui(scene)
	await _wait_frames(30)
	var env: Environment = null
	var we: Node = scene.find_child("WorldEnvironment", true, false)
	if we != null:
		env = we.get("environment")
	for v in VISTAS.get(tag, []):
		var cam := Camera3D.new()
		cam.far = 3000.0
		cam.fov = v[3]
		scene.add_child(cam)
		cam.global_position = v[1]
		cam.look_at(v[2], Vector3.UP)
		cam.make_current()
		var fog_was: bool = env.fog_enabled if env else false
		var vfog_was: bool = env.volumetric_fog_enabled if env else false
		if env != null and not v[4]:
			env.fog_enabled = false
			env.volumetric_fog_enabled = false
		await _wait_frames(8)
		await _snap("%s_vista_%s.png" % [tag, v[0]])
		if env != null:
			env.fog_enabled = fog_was
			env.volumetric_fog_enabled = vfog_was
		cam.queue_free()
		await _wait_frames(2)
	var rig_cam: Camera3D = scene.get_node_or_null("CameraRig/Camera3D") as Camera3D
	if rig_cam != null:
		rig_cam.make_current()
	for area in scene.find_children("*", "Area3D", true, false):
		(area as Area3D).set_deferred("monitoring", false)
	for z in STATIONS.get(tag, []):
		var x: float = float(scene.call("path_x", z)) if scene.has_method("path_x") else 0.0
		var y: float = float(scene.call("slope_y", z)) if scene.has_method("slope_y") else 0.0
		var ground = scene.get("_ground")
		if ground != null:
			y = float(ground.call("height", x, z))
		var avin: Node3D = scene.get_node_or_null("Avin") as Node3D
		if avin != null:
			avin.global_position = Vector3(x, y + 0.2, z)
		var rig: Node3D = scene.get_node_or_null("CameraRig") as Node3D
		if rig != null and avin != null:
			rig.global_position = avin.global_position
		await _wait_frames(40)
		await _snap("%s_game_z%d.png" % [tag, int(z)])


func _skip_intro(scene: Node, gs: Node) -> void:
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


func _hide_ui(scene: Node) -> void:
	for n in ["HUD", "DialogueBox", "InventoryOverlay", "SettingsPauseMenu", "ChapterTransition"]:
		var c: Node = scene.get_node_or_null(n)
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
	var fader: Node = root.get_node_or_null("SceneFader")
	if fader is CanvasLayer:
		(fader as CanvasLayer).visible = false


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var target: String = ProjectSettings.globalize_path(_out_dir).path_join(filename)
	img.save_png(target)
	print("Captured ", target)
