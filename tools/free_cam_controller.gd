extends Camera3D

## Free-fly camera for tools/free_cam.gd (dev only, not part of the game).
##  Right mouse held / Tab ... look around (Tab toggles mouse capture)
##  WASD / arrows ........... fly          E / Space ... up      Q / Ctrl ... down
##  Shift ................... 4x faster    Alt ......... 4x slower
##  Mouse wheel ............. base speed   R ........... back to Avîn
##  F12 / K ................. screenshot   H ........... hide/show the help text
##  O ....................... pixel overlay on/off (when not --clean)
##  Esc ..................... quit

var out_dir: String = ""
var scene_tag: String = "scene"
var home: Transform3D = Transform3D.IDENTITY
var overlay: CanvasItem = null

var speed: float = 8.0
var _yaw: float = 0.0
var _pitch: float = 0.0
var _looking: bool = false
var _captured: bool = false
var _help: Label = null
var _toast: Label = null
var _toast_t: float = 0.0


func _ready() -> void:
	far = 3000.0
	_set_from(home)
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	_help = Label.new()
	_help.position = Vector2(14, 10)
	_help.add_theme_font_size_override("font_size", 15)
	_help.add_theme_color_override("font_outline_color", Color.BLACK)
	_help.add_theme_constant_override("outline_size", 5)
	layer.add_child(_help)
	_toast = Label.new()
	_toast.position = Vector2(14, 200)
	_toast.add_theme_font_size_override("font_size", 16)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 5)
	layer.add_child(_toast)
	_refresh_help()


func _set_from(t: Transform3D) -> void:
	global_position = t.origin
	var fwd: Vector3 = -t.basis.z
	_yaw = atan2(-fwd.x, -fwd.z)
	_pitch = asin(clampf(fwd.y, -1.0, 1.0))
	_apply_rotation()


func _apply_rotation() -> void:
	rotation = Vector3(_pitch, _yaw, 0.0)


func _refresh_help() -> void:
	_help.text = "FREE CAM  %s   speed %.1f m/s   pos (%.1f, %.1f, %.1f)\nRMB/Tab look · WASD fly · E/Space up · Q/Ctrl down · Shift fast · Alt slow · wheel speed\nF12/K screenshot · R back to Avîn · O pixel overlay · H hide help · Esc quit" % [
		scene_tag, speed, global_position.x, global_position.y, global_position.z]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_looking = mb.pressed
			_update_mouse_mode()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			speed = minf(speed * 1.25, 200.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			speed = maxf(speed / 1.25, 0.25)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and (_looking or _captured):
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.0035
		_pitch = clampf(_pitch - mm.relative.y * 0.0035, -1.55, 1.55)
		_apply_rotation()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		match k:
			KEY_ESCAPE:
				get_tree().quit()
			KEY_TAB:
				_captured = not _captured
				_update_mouse_mode()
			KEY_F12, KEY_K:
				_screenshot.call_deferred()
			KEY_R:
				_set_from(home)
			KEY_H:
				_help.visible = not _help.visible
			KEY_O:
				if overlay != null:
					overlay.visible = not overlay.visible
					_show_toast("Pixel overlay " + ("on" if overlay.visible else "off"))
		get_viewport().set_input_as_handled()


func _update_mouse_mode() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if (_looking or _captured) else Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	var dir := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		dir -= basis.z
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		dir += basis.z
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir -= basis.x
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir += basis.x
	if Input.is_physical_key_pressed(KEY_E) or Input.is_physical_key_pressed(KEY_SPACE):
		dir += Vector3.UP
	if Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_CTRL):
		dir -= Vector3.UP
	var mul: float = 1.0
	if Input.is_physical_key_pressed(KEY_SHIFT):
		mul *= 4.0
	if Input.is_physical_key_pressed(KEY_ALT):
		mul *= 0.25
	if dir.length_squared() > 0.0:
		global_position += dir.normalized() * speed * mul * delta
	if _help.visible:
		_refresh_help()
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast.visible = _toast_t > 0.0


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_t = 2.5


func _screenshot() -> void:
	var help_was: bool = _help.visible
	_help.visible = false
	_toast.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	_help.visible = help_was
	if img == null:
		_show_toast("Screenshot failed")
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path: String = out_dir.path_join("%s_%s.png" % [scene_tag, stamp])
	var n: int = 2
	while FileAccess.file_exists(path):
		path = out_dir.path_join("%s_%s_%d.png" % [scene_tag, stamp, n])
		n += 1
	img.save_png(path)
	print("Screenshot: ", path)
	_show_toast("Saved " + path.get_file())
