extends "res://tools/capture_clean.gd"

## Free-fly camera through a chapter set, with screenshots (dev tool, not part of the game).
## The story is frozen: intro and dialogue skipped, triggers off, Avîn parked, HUD hidden;
## fires, smoke and villagers keep moving. Controls: see tools/free_cam_controller.gd
## (help text on screen).
##
## Run from the project folder:
##   godot --path . --script res://tools/free_cam.gd -- --no-save
## Options (after --):
##   --chapter=prologue|chapter1|chapter2|chapter3   (default prologue)
##   --clean          without any shader (same look as tools/capture_clean.gd)
##   --out=/abs/dir   where screenshots go (default <project>/screenshots/freecam)
##   --auto-shot      take one screenshot from the start view and quit (for testing)

const FREE_CAM_SCRIPT: Script = preload("res://tools/free_cam_controller.gd")

var _chapter: String = "prologue"
var _clean: bool = false
var _auto_shot: bool = false


func _initialize() -> void:
	_out_dir = ProjectSettings.globalize_path("res://").path_join("screenshots/freecam")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--chapter="):
			_chapter = arg.substr(10)
		elif arg == "--auto-shot":
			_auto_shot = true
		elif arg == "--clean":
			_clean = true
		elif arg.begins_with("--out="):
			_out_dir = arg.substr(6)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	_start.call_deferred()


func _start() -> void:
	await _wait_frames(4)
	var path: String = ""
	for entry in CHAPTERS:
		if entry[0] == _chapter:
			path = entry[1]
	if path == "":
		push_error("Unknown --chapter=%s" % _chapter)
		quit(1)
		return
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.set("prologue_choice", "kelim")
		gs.set("is_transitioning", false)
		gs.set("is_dialogue_active", false)
	change_scene_to_file(path)
	await _wait_frames(6)
	var scene: Node = current_scene
	# Wait for staged set builds (the Prologue builds over several frames).
	for _i in range(900):
		if scene.get_node_or_null("Avin") != null and (not scene.has_method("path_x") or scene.find_child("GlobalVillageEmbers", true, false) != null):
			break
		await process_frame
	await _wait_frames(20)
	await _skip_intro_and_dialogue(scene, gs)

	# Freeze the story where it stands.
	for area in scene.find_children("*", "Area3D", true, false):
		(area as Area3D).set_deferred("monitoring", false)
	var avin: Node3D = scene.get_node_or_null("Avin") as Node3D
	if avin != null:
		avin.process_mode = Node.PROCESS_MODE_DISABLED
	for n in ["SettingsPauseMenu", "HUD", "DialogueBox", "InventoryOverlay", "ChapterTransition"]:
		var c: Node = scene.get_node_or_null(n)
		if c != null:
			c.process_mode = Node.PROCESS_MODE_DISABLED
	var overlay: CanvasItem = null
	var overlay_layer: Node = scene.get_node_or_null("CozyStyleOverlay")
	for layer in scene.find_children("*", "CanvasLayer", true, false):
		if layer != overlay_layer or _clean:
			(layer as CanvasLayer).visible = false
	var fader: Node = root.get_node_or_null("SceneFader")
	if fader is CanvasLayer:
		(fader as CanvasLayer).visible = false
	if overlay_layer != null and not _clean:
		overlay = overlay_layer.get_node_or_null("StyleRect") as CanvasItem

	if _clean:
		_strip_shaders(scene)
		await _wait_frames(10)
		_strip_shaders(scene)
		for g in _cutaway_meshes:
			g.visible = true

	var rig_cam: Camera3D = scene.get_node_or_null("CameraRig/Camera3D") as Camera3D
	var cam := Camera3D.new()
	cam.set_script(FREE_CAM_SCRIPT)
	cam.set("out_dir", _out_dir)
	cam.set("scene_tag", _chapter + ("_clean" if _clean else ""))
	cam.set("overlay", overlay)
	if rig_cam != null:
		cam.set("home", rig_cam.global_transform)
		cam.fov = rig_cam.fov
	elif avin != null:
		cam.set("home", Transform3D(Basis(), avin.global_position + Vector3(0, 8, 10)).looking_at(avin.global_position))
	scene.add_child(cam)
	cam.make_current()
	print("Free cam ready in ", _chapter, ". Screenshots go to ", _out_dir)
	if _auto_shot:
		await _wait_frames(10)
		cam.global_position += Vector3(0.0, 6.0, 4.0)
		await cam.call("_screenshot")
		quit(0)
		return
	if _clean:
		# Lazily created effects get stripped too.
		while is_instance_valid(scene):
			await create_timer(2.0).timeout
			if is_instance_valid(scene):
				_strip_shaders(scene)
