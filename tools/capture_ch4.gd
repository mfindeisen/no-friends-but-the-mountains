extends SceneTree

## Captures diagnostic screenshots of Chapter IV: start/gate, checkpoint close-up,
## camp yard, Nazdar's fence, stove drum/Şîrîn, Gulê/children, Hesen, north wire/amnesty,
## and ending views. Avoids referencing project class_name symbols directly.

var _out_dir: String = "user://ch4_shots"


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	_run.call_deferred()


func _run() -> void:
	await _wait_frames(4)
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.set("prologue_choice", "kelim")
		gs.set("gave_kelim", true)
		gs.set("gave_tizbi", true)
		gs.set("father_answer", "hope")
		gs.set("hevi_scarf_answer", "truth")
		gs.set("chapter2_choice", "border_pass")

	change_scene_to_file("res://scenes/chapter4/Chapter4.tscn")
	await _wait_frames(10)
	var c4: Node = current_scene
	if c4 == null:
		push_error("Chapter4 failed to load")
		quit(1)
		return

	_print_tree_diag(c4)
	await _wait_frames(18)
	await _skip_intro_and_dialogue(c4, gs)
	await _wait_frames(12)
	await _snap("01_start_gate_view.png")

	# Walk up to checkpoint rope
	_move_avin(c4, Vector3(0.0, 0.15, 2.15))
	await _wait_frames(16)
	await _snap("02_checkpoint_rope.png")

	# Trigger checkpoint dialogue (frames Guard + Sentry + Avîn)
	var dlg: Node = c4.get_node_or_null("DialogueBox")
	if dlg != null:
		c4.call("_on_talk_checkpoint")
		await _wait_frames(28)
		await _snap("03_checkpoint_dialogue.png")
		dlg.call("_close_dialogue")
		await _wait_frames(4)

	# Simulate gate cleared & group placed inside camp yard
	if gs != null:
		gs.set("border_cleared", true)
	c4.call("_set_gate_open", true, true)
	c4.call("_place_group_in_camp")
	c4.call("_refresh_zone_availability")

	_move_avin(c4, Vector3(-5.8, 0.15, -7.2))
	await _wait_frames(16)
	await _snap("04_name_list_board.png")

	_move_avin(c4, Vector3(-1.0, 0.15, -18.2))
	await _wait_frames(16)
	await _snap("05_camp_stove_sirin.png")

	# Trigger border opening wait first so opening card won't reopen mid-script
	await _wait_frames(4)
	_move_avin(c4, Vector3(-4.2, 0.15, -23.4))
	await _wait_frames(16)
	await _snap("06_gule_children_tarp.png")

	_move_avin(c4, Vector3(13.5, 0.15, -17.5))
	await _wait_frames(16)
	await _snap("07_nazdar_east_wire.png")

	_move_avin(c4, Vector3(5.0, 0.15, -26.4))
	await _wait_frames(16)
	await _snap("08_hesen_camp.png")

	_move_avin(c4, Vector3(0.0, 0.15, -33.2))
	await _wait_frames(16)
	await _snap("09_rostem_daye_north_wire.png")

	# Dialogue close-up with Rostem & Dayê
	if gs != null:
		gs.set("checked_name_list", true)
	c4.call("_refresh_zone_availability")
	c4.call("_on_talk_amnesty")
	await _wait_frames(18)
	await _snap("10_amnesty_dialogue.png")
	if dlg != null:
		dlg.call("_close_dialogue")

	print("Ch4 shots saved to: ", ProjectSettings.globalize_path(_out_dir))
	quit(0)


func _print_tree_diag(c4: Node) -> void:
	var avin: Node3D = c4.get_node_or_null("Avin") as Node3D
	print("DIAG Avin: ", avin, " pos=", avin.global_position if avin else "null", " vis=", avin.visible if avin else "null")
	var npcs: Node = c4.get_node_or_null("NPCsRoot")
	if npcs != null:
		print("DIAG NPCsRoot count: ", npcs.get_child_count())
		for ch in npcs.get_children():
			var n3 := ch as Node3D
			var vis_children: int = 0
			var meshes := ch.find_children("*", "MeshInstance3D", true, false)
			for m in meshes:
				if (m as GeometryInstance3D).is_visible_in_tree():
					vis_children += 1
			print("  NPC ", ch.name, " pos=", n3.global_position if n3 else "?", " vis=", n3.visible if n3 else "?", " meshes=", meshes.size(), " vis_meshes=", vis_children)
	var rig: Node3D = c4.get_node_or_null("CameraRig") as Node3D
	var cam: Camera3D = rig.get_node_or_null("Camera3D") as Camera3D if rig else null
	print("DIAG Cam: rig=", rig.global_position if rig else "null", " current=", cam.current if cam else "null")


func _skip_intro_and_dialogue(scene: Node, gs: Node) -> void:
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
	var avin: Node3D = scene.get_node_or_null("Avin") as Node3D
	if avin != null:
		avin.global_position = pos
	var rig: Node3D = scene.get_node_or_null("CameraRig") as Node3D
	if rig != null and avin != null:
		var off: Vector3 = rig.get("follow_offset")
		rig.global_position = avin.global_position + off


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
