extends SceneTree

## Captures reference screenshots across the main menu and all three chapters.
## IMPORTANT: Do not reference project class_name symbols by name in this script
## (use dynamic get_node / call / get / set), otherwise Godot's --script loader
## can fail to bind scene scripts and render black frames.
##
## Run with:
##   Godot_v4.7.2-stable_win64_console.exe --path . --script res://tools/capture_screenshots.gd -- --no-save
## Optional output folder:
##   ... -- --no-save --out=screenshots

var _out_dir: String = "user://screenshots"


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	_run.call_deferred()


func _run() -> void:
	await _wait_frames(4)
	var gs: Node = root.get_node_or_null("GameState")

	# 1. Main menu
	change_scene_to_file("res://scenes/ui/MainMenu.tscn")
	await _wait_frames(10)
	await _snap("01_main_menu.png")

	# 2. Prologue: courtyard & mid-alley
	await _load_chapter_scene("res://scenes/prologue/Prologue.tscn", gs)
	var p: Node = current_scene
	await _skip_intro_and_dialogue(p, gs)
	await _wait_frames(8)
	await _snap("02_prologue_courtyard.png")

	_move_avin(p, Vector3(-1.8, float(p.call("slope_y", -14.0)) + 0.15, -14.0))
	await _wait_frames(12)
	await _snap("03_prologue_alley.png")

	# 3. Chapter I: overcast morning camp & mountain river
	if gs != null:
		gs.set("prologue_choice", "kelim")
	await _load_chapter_scene("res://scenes/chapter1/Chapter1.tscn", gs)
	var c1: Node = current_scene
	await _skip_intro_and_dialogue(c1, gs)
	await _wait_frames(8)
	await _snap("04_chapter1_camp.png")

	_move_avin(c1, Vector3(-10.5, float(c1.call("ridge_y", -10.5, 1.5)) + 0.15, 1.5))
	await _wait_frames(12)
	await _snap("05_chapter1_river.png")

	# 4. Chapter II: goat trail & lit şikeft cave
	await _load_chapter_scene("res://scenes/chapter2/Chapter2.tscn", gs)
	var c2: Node = current_scene
	await _skip_intro_and_dialogue(c2, gs)
	await _wait_frames(8)
	await _snap("06_chapter2_trail.png")

	if gs != null:
		gs.set("cave_fire_lit", true)
		gs.set("daye_in_cave", true)
	c2.call("_seat_daye_in_cave")
	c2.call("_activate_cave_sanctuary_visuals", true)
	_move_avin(c2, Vector3(0.0, float(c2.call("trail_y", -56.5)) + 0.15, -56.5))
	await _wait_frames(18)
	await _snap("07_chapter2_cave.png")

	print("Screenshots saved to: ", ProjectSettings.globalize_path(_out_dir))
	quit(0)


func _load_chapter_scene(path: String, gs: Node) -> void:
	if gs != null:
		gs.set("is_transitioning", false)
		gs.set("is_dialogue_active", false)
	change_scene_to_file(path)
	await _wait_frames(6)


func _skip_intro_and_dialogue(scene: Node, gs: Node) -> void:
	if scene == null:
		return
	var ct: Node = scene.get_node_or_null("ChapterTransition")
	if ct != null:
		var veil: CanvasItem = ct.get_node_or_null("Veil") as CanvasItem
		if veil != null:
			veil.visible = false
		var center: CanvasItem = ct.get_node_or_null("Center") as CanvasItem
		if center != null:
			center.visible = false
	var dlg: Node = scene.get_node_or_null("DialogueBox")
	if dlg != null:
		dlg.call("_close_dialogue")
	if gs != null:
		gs.set("is_transitioning", false)
		gs.set("is_dialogue_active", false)
	await _wait_frames(4)


func _move_avin(scene: Node, pos: Vector3) -> void:
	if scene == null:
		return
	var avin: Node3D = scene.get_node_or_null("Avin") as Node3D
	if avin != null:
		avin.global_position = pos
	var rig: Node3D = scene.get_node_or_null("CameraRig") as Node3D
	if rig != null and avin != null:
		rig.global_position = avin.global_position


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		push_warning("Could not capture image for " + filename)
		return
	var target: String = ProjectSettings.globalize_path(_out_dir).path_join(filename)
	img.save_png(target)
	print("Captured ", target)
