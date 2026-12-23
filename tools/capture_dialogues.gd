extends SceneTree

## Conversation-shot check: loads a chapter per case, puts Avîn where the conversation
## happens, starts the dialogue node and captures the camera once it has settled.
## Do not reference project class_name symbols here (see capture_screenshots.gd).
##
## Run with:
##   godot --path . --script res://tools/capture_dialogues.gd -- --no-save --out=/abs/dir [--only=chapter1]

const SCENES: Dictionary = {
	"prologue": "res://scenes/prologue/Prologue.tscn",
	"chapter1": "res://scenes/chapter1/Chapter1.tscn",
	"chapter2": "res://scenes/chapter2/Chapter2.tscn",
	"chapter3": "res://scenes/chapter3/Chapter3.tscn",
}
## [chapter, dialogue node, how to place Avîn]: "zone:<Name>" stands her at that
## interactable, "start" leaves her where the chapter starts, "plea" / "cave:<Zone>" /
## "trigger:<Zone>" run the matching setup below.
const CASES: Array = [
	["prologue", "doorstep_choice", "doorstep"],
	["prologue", "grandmother_plea", "plea"],
	["chapter1", "ridge_opening", "start"],
	["chapter1", "daye_first_kelim", "zone:DayeZone"],
	["chapter1", "sirin_need_wood", "zone:SirinZone"],
	["chapter1", "mam_rostem_first", "zone:RostemZone"],
	["chapter1", "bapir_hesen_first", "zone:HesenZone"],
	["chapter1", "gule_ridge_first", "zone:GuleZone"],
	["chapter1", "stream_kneel", "zone:StreamZone"],
	["chapter2", "trail_opening", "start"],
	["chapter2", "cairn_memory", "zone:CairnZone"],
	["chapter2", "sirin_cave", "cave:SirinCaveZone"],
	["chapter2", "gule_cave", "cave:GuleCaveZone"],
	["chapter2", "sikeft_council", "cave:CaveCouncilZone"],
	["chapter3", "pass_opening_cloud", "start"],
	["chapter3", "shelter1_regroup", "stage1:Shelter1Zone"],
	["chapter3", "shelter2_regroup", "stage2:Shelter2Zone"],
	["chapter3", "hevi_scarf_moment", "stage2:HeviScarfZone"],
	["chapter1", "mam_rostem_dusk_warning", "call:RostemZone:_on_interact_rostem:ridge_dusk_alert=true"],
	["chapter3", "pass_crest_farewell", "call:CrestZone:_on_reach_crest:chapter2_choice=wait_neighbors,pass_stage=2,hevi_scarf_answer=hope,found_red_scarf=true"],
	["chapter3", "pass_crest_farewell", "call:CrestZone:_on_reach_crest:chapter2_choice=border_pass,pass_stage=2,hevi_scarf_answer=truth,found_red_scarf=true"],
]

var _out_dir: String = "user://dialogue_shots"
var _only: String = ""
## --hide=A,B: hide nodes whose name contains one of these before each shot (diagnostics).
var _hide: PackedStringArray = PackedStringArray()
## --case=N: only the case with this number.
var _case: int = 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7)
		elif arg.begins_with("--hide="):
			_hide = arg.substr(7).split(",")
		elif arg.begins_with("--case="):
			_case = int(arg.substr(7))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	_run.call_deferred()


func _run() -> void:
	await _wait_frames(4)
	var gs: Node = root.get_node_or_null("GameState")
	var idx: int = 0
	for case in CASES:
		idx += 1
		var tag: String = case[0]
		if _only != "" and _only != tag:
			continue
		if _case > 0 and _case != idx:
			continue
		if gs != null:
			gs.set("prologue_choice", "kelim")
			gs.set("is_transitioning", false)
			gs.set("is_dialogue_active", false)
		change_scene_to_file(SCENES[tag])
		await _wait_frames(8)
		var scene: Node = current_scene
		await _skip_card(scene, gs)
		var ok: bool = await _place(scene, gs, String(case[2]))
		if not ok:
			print("SKIP ", case)
			continue
		var dlg: Node = scene.get_node_or_null("DialogueBox")
		var how_s: String = String(case[2])
		if not how_s.begins_with("trigger:") and not how_s.begins_with("call:") and how_s != "plea":
			dlg.call("start_dialogue", String(case[1]))
		await _wait_frames(150)
		for n in scene.find_children("*", "Node3D", true, false):
			for h in _hide:
				if String(n.name).contains(h):
					(n as Node3D).visible = false
		await _wait_frames(3)
		await _snap("%02d_%s_%s.png" % [idx, tag, case[1]])
	print("Dialogue shots saved to: ", ProjectSettings.globalize_path(_out_dir))
	quit(0)


func _place(scene: Node, gs: Node, how: String) -> bool:
	var avin: Node3D = scene.get_node_or_null("Avin") as Node3D
	if how == "start":
		return true
	if how == "doorstep":
		var z: float = 4.6
		_move_avin(scene, Vector3(-2.4, float(scene.call("slope_y", z)) + 0.15, z))
		await _wait_frames(10)
		return true
	if how == "plea":
		var z: float = -13.8
		_move_avin(scene, Vector3(float(scene.call("path_x", z)), float(scene.call("slope_y", z)) + 0.15, z))
		await _wait_frames(10)
		scene.call("_on_grandmother_plea")
		return true
	if how.begins_with("call:"):
		# call:<Zone>:<method>:<flag=value,...>: set the flags, stand at the zone, call the
		# chapter's own handler (it starts the dialogue and any camera work itself).
		var parts: PackedStringArray = how.split(":")
		if gs != null and parts.size() > 3:
			for kv in parts[3].split(","):
				var pair: PackedStringArray = kv.split("=")
				var v: Variant = pair[1]
				if pair[1] == "true":
					v = true
				elif pair[1].is_valid_int():
					v = int(pair[1])
				gs.set(pair[0], v)
		if scene.has_method("_place_group_at_stage") and gs != null:
			scene.call("_place_group_at_stage", int(gs.get("pass_stage")))
		var cz: Node3D = scene.find_child(parts[1], true, false) as Node3D
		if cz == null:
			return false
		var cp: Vector3 = cz.global_position
		_move_avin(scene, Vector3(cp.x, cp.y - 0.6, cp.z + 0.3))
		await _wait_frames(12)
		scene.call(parts[2])
		for _i in 900:
			if gs != null and bool(gs.get("is_dialogue_active")):
				break
			await process_frame
		return true
	if how.begins_with("stage"):
		var stage: int = int(how.substr(5, 1))
		if gs != null:
			gs.set("pass_stage", stage)
		scene.call("_place_group_at_stage", stage)
		how = "zone:" + how.substr(how.find(":") + 1)
	if how.begins_with("cave:"):
		if gs != null:
			gs.set("cave_fire_lit", true)
			gs.set("daye_in_cave", true)
		scene.call("_seat_daye_in_cave")
		scene.call("_activate_cave_sanctuary_visuals", true)
		how = "zone:" + how.substr(5)
	var trigger: bool = how.begins_with("trigger:")
	var zone_name: String = how.substr(how.find(":") + 1)
	var zone: Node3D = scene.find_child(zone_name, true, false) as Node3D
	if zone == null or avin == null:
		return false
	var p: Vector3 = zone.global_position
	var gy: float = p.y - 0.8
	_move_avin(scene, Vector3(p.x, gy + 0.2, p.z + 0.3))
	await _wait_frames(12)
	if trigger:
		zone.set("available", true)
		zone.call("trigger_interact")
		for _i in 900:
			if gs != null and bool(gs.get("is_dialogue_active")):
				break
			await process_frame
	return true


func _skip_card(scene: Node, gs: Node) -> void:
	var ct: Node = scene.get_node_or_null("ChapterTransition")
	if ct != null:
		for n in ["Veil", "Center"]:
			var c: CanvasItem = ct.get_node_or_null(n) as CanvasItem
			if c != null:
				c.visible = false
	var dlg: Node = scene.get_node_or_null("DialogueBox")
	if dlg != null and bool(dlg.call("is_open")):
		dlg.call("_close_dialogue")
	if gs != null:
		gs.set("is_transitioning", false)
		gs.set("is_dialogue_active", false)
	await _wait_frames(30)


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


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		return
	var target: String = ProjectSettings.globalize_path(_out_dir).path_join(filename)
	img.save_png(target)
	print("Captured ", target)
