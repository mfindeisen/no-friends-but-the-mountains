extends CanvasLayer
class_name InventoryOverlay

## Atmospheric Keepsakes & Supplies inventory with live rotatable 3D model inspection.

@onready var _backdrop: ColorRect = $Backdrop
@onready var _panel: PanelContainer = $Center/Panel
@onready var _items_list: VBoxContainer = $Center/Panel/VBox/BodySplit/LeftCol/Scroll/ItemsList
@onready var _empty_label: Label = $Center/Panel/VBox/BodySplit/LeftCol/EmptyLabel
@onready var _preview_container: SubViewportContainer = $Center/Panel/VBox/BodySplit/RightCol/PreviewFrame/PreviewViewportContainer
@onready var _preview_camera: Camera3D = $Center/Panel/VBox/BodySplit/RightCol/PreviewFrame/PreviewViewportContainer/PreviewViewport/Stage/PreviewCamera
@onready var _model_pivot: Node3D = $Center/Panel/VBox/BodySplit/RightCol/PreviewFrame/PreviewViewportContainer/PreviewViewport/Stage/ModelPivot
@onready var _item_title: Label = $Center/Panel/VBox/BodySplit/RightCol/InfoBox/ItemTitle
@onready var _item_kurdish: Label = $Center/Panel/VBox/BodySplit/RightCol/InfoBox/ItemKurdish
@onready var _item_desc: Label = $Center/Panel/VBox/BodySplit/RightCol/InfoBox/ItemDesc
@onready var _item_note: Label = $Center/Panel/VBox/BodySplit/RightCol/InfoBox/ItemNote
@onready var _close_btn: Button = $Center/Panel/VBox/HeaderRow/CloseButton

var _selected_id: String = ""
var _dragging: bool = false
var _last_mouse_pos: Vector2 = Vector2.ZERO
var _auto_rotate: bool = true
var _pitch_angle: float = 0.22
var _sway_time: float = 0.0


func _ready() -> void:
	_set_overlay_visible(false)
	_close_btn.pressed.connect(close_inventory)
	_preview_container.gui_input.connect(_on_preview_gui_input)
	GameState.inventory_changed.connect(_on_inventory_changed)
	GameState.inventory_toggled.connect(_on_inventory_toggled)


func open_inventory() -> void:
	if GameState.is_dialogue_active or GameState.is_transitioning:
		return
	GameState.set_inventory_open(true)


func close_inventory() -> void:
	GameState.set_inventory_open(false)


func toggle_inventory() -> void:
	if GameState.is_inventory_open:
		close_inventory()
	else:
		open_inventory()


func _on_inventory_toggled(open: bool) -> void:
	_set_overlay_visible(open)
	if open:
		_rebuild_list()


func _set_overlay_visible(vis: bool) -> void:
	_backdrop.visible = vis
	_panel.visible = vis


func _on_inventory_changed(_items: Array[String]) -> void:
	if GameState.is_inventory_open:
		_rebuild_list()


func _input(event: InputEvent) -> void:
	if GameState.is_dialogue_active or GameState.is_transitioning:
		return
	if event.is_action_pressed("inventory"):
		toggle_inventory()
		get_viewport().set_input_as_handled()
		return
	if GameState.is_inventory_open and event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.physical_keycode == KEY_ESCAPE:
			close_inventory()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not GameState.is_inventory_open:
		return
	if _auto_rotate and not _dragging:
		if _selected_id == "photograph":
			_sway_time += delta
			_model_pivot.rotation.y = sin(_sway_time * 0.75) * 0.28
		else:
			_model_pivot.rotation.y += delta * 0.55


func _on_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_last_mouse_pos = mb.position
			if mb.pressed:
				_auto_rotate = false
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var diff: Vector2 = mm.position - _last_mouse_pos
		_last_mouse_pos = mm.position
		_model_pivot.rotation.y += diff.x * 0.012
		_pitch_angle = clampf(_pitch_angle + diff.y * 0.009, -0.75, 0.85)
		_model_pivot.rotation.x = _pitch_angle


func _rebuild_list() -> void:
	for child in _items_list.get_children():
		child.queue_free()

	var items: Array[String] = GameState.inventory
	if items.is_empty():
		_empty_label.visible = true
		_clear_preview()
		_item_title.text = "Nothing Carried"
		_item_kurdish.text = ""
		_item_desc.text = "Your hands are empty. Keepsakes and supplies you gather on the mountain will appear here for closer inspection."
		_item_note.text = ""
		return

	_empty_label.visible = false
	if not items.has(_selected_id):
		_selected_id = items[items.size() - 1]

	for item_id in items:
		var info: Dictionary = GameState.get_item_info(item_id)
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = String(info.get("name", item_id))
		btn.add_theme_font_size_override("font_size", 16)
		var is_sel: bool = (item_id == _selected_id)
		btn.add_theme_color_override("font_color", Color("#F2A93B") if is_sel else Color("#E5E0D6"))
		btn.add_theme_color_override("font_hover_color", Color("#F2A93B"))

		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.22, 0.19, 0.17, 0.92) if is_sel else Color(0.11, 0.14, 0.19, 0.85)
		style.border_color = Color("#F2A93B") if is_sel else Color(0.62, 0.67, 0.71, 0.25)
		style.set_border_width_all(1)
		style.set_corner_radius_all(4)
		style.content_margin_left = 14
		style.content_margin_right = 14
		style.content_margin_top = 10
		style.content_margin_bottom = 10
		btn.add_theme_stylebox_override("normal", style)
		var hover := style.duplicate() as StyleBoxFlat
		hover.bg_color = Color(0.20, 0.18, 0.18, 0.95)
		hover.border_color = Color("#F2A93B")
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("focus", hover)

		var cid: String = item_id
		btn.pressed.connect(func() -> void:
			_selected_id = cid
			_rebuild_list()
		)
		_items_list.add_child(btn)

	_show_item(_selected_id)


func _clear_preview() -> void:
	for child in _model_pivot.get_children():
		child.queue_free()


func _show_item(item_id: String) -> void:
	var info: Dictionary = GameState.get_item_info(item_id)
	_item_title.text = String(info.get("name", item_id))
	_item_kurdish.text = String(info.get("kurdish", ""))
	_item_desc.text = String(info.get("description", ""))
	_item_note.text = String(info.get("story_note", ""))

	_clear_preview()
	_auto_rotate = true
	_sway_time = 0.0
	if item_id == "photograph":
		_pitch_angle = 0.04
		_model_pivot.rotation = Vector3(_pitch_angle, 0.0, 0.0)
	else:
		_pitch_angle = 0.22
		_model_pivot.rotation = Vector3(_pitch_angle, 0.55, 0.0)

	var model_path: String = String(info.get("model", ""))
	if model_path != "" and ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			_model_pivot.add_child(inst)
			# Auto-center mesh vertically based on visual AABB
			var aabb: AABB = _compute_aabb(inst)
			if aabb.size.length() > 0.001:
				var center: Vector3 = aabb.position + aabb.size * 0.5
				inst.position = -center
				var max_dim: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
				var fit_scale: float = 0.85 / maxf(max_dim, 0.1)
				inst.scale = Vector3.ONE * fit_scale
				inst.position = -center * fit_scale

	var cam_dist: float = float(info.get("cam_dist", 1.25))
	_preview_camera.position = Vector3(0.0, 0.25, cam_dist)
	_preview_camera.look_at(Vector3.ZERO, Vector3.UP)


func _compute_aabb(node: Node) -> AABB:
	var result := AABB()
	var has_any: bool = false
	if node is VisualInstance3D:
		result = (node as VisualInstance3D).get_aabb()
		has_any = true
	for child in node.get_children():
		var child_aabb: AABB = _compute_aabb(child)
		if child_aabb.size.length() > 0.0001:
			if child is Node3D:
				child_aabb = (child as Node3D).transform * child_aabb
			result = result.merge(child_aabb) if has_any else child_aabb
			has_any = true
	return result
