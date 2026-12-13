extends Node

## Central narrative, inventory, and game-flow state for "no friends but the mountains".

signal prologue_choice_made(choice: String)
signal objective_changed(text: String)
signal dialogue_state_changed(active: bool)
signal movement_weight_changed(speed_multiplier: float)
signal inventory_changed(items: Array[String])
signal item_collected(item_id: String)
signal inventory_toggled(open: bool)
signal pixel_style_changed(mode: int)

const ITEM_CATALOG: Dictionary = {
	"kelim": {
		"name": "Rolled kelîm",
		"kurdish": "kelîm — Hand-woven wool rug",
		"model": "res://assets/models/kelim_rolled.glb",
		"cam_dist": 1.45,
		"description": "Two winters at Dayê's loom. Heavy woven wool in crimson, ochre, and faded indigo, carrying the faint scent of cedar smoke and winter rain.",
		"story_note": "Carried uphill from the family doorstep in 1988."
	},
	"photograph": {
		"name": "Father's Photograph",
		"kurdish": "Wêneyê bavê — Vintage paper photograph",
		"model": "res://assets/models/family_photo.glb",
		"cam_dist": 1.02,
		"description": "A worn 1981 paper print of Father standing beside the dry-stone courtyard wall in his olive şal û şapik and checkered cemedanî, before the valley darkened.",
		"story_note": "Tucked safely beneath your êlek through the night."
	},
	"firewood": {
		"name": "Dry berû Firewood",
		"kurdish": "Êzingê berû — Zagros dwarf oak",
		"model": "res://assets/models/firewood_bundle.glb",
		"cam_dist": 1.25,
		"description": "Seasoned branches of gnarled Zagros dwarf oak tied with coarse hemp cord—dry enough to wake Xaltîka Şîrîn's dying embers.",
		"story_note": "Gathered beneath the northern berû oaks on the ridge."
	},
	"cold_water": {
		"name": "Cold Mountain Water",
		"kurdish": "Ava çiyayê — Zagros spring water",
		"model": "res://assets/models/water_vessel.glb",
		"cam_dist": 0.95,
		"description": "Clear snowmelt drawn from the limestone brook. Cold enough to numb your fingers and wash the ash from your throat.",
		"story_note": "Drawn at the clear mountain stream above the camp."
	},
	"nane_tiri": {
		"name": "Warm nanê tîrî",
		"kurdish": "nanê tîrî — Traditional thin Kurdish flatbread",
		"model": "res://assets/models/nane_tiri.glb",
		"cam_dist": 1.05,
		"description": "Thin sheets of traditional flatbread baked over Xaltîka Şîrîn's revived embers and folded in clean linen to hold their warmth.",
		"story_note": "Baked at the ridge campfire for Dayê."
	},
}

# Narrative flags defined in GEMINI.md
var prologue_choice: String = "" # "kelim", "photograph", or "nothing"
var prologue_completed: bool = false
var talked_to_daye: bool = false
var talked_to_sirin: bool = false
var talked_to_rostem: bool = false
var has_wood: bool = false
var has_water: bool = false
var has_bread: bool = false
var fire_restored: bool = false
var chapter1_completed: bool = false

# Keepsakes & Supplies inventory
var inventory: Array[String] = []

# Runtime UI / control state
var is_dialogue_active: bool = false
var is_inventory_open: bool = false
var is_transitioning: bool = false
var current_objective: String = ""
var player_speed_multiplier: float = 1.0
var pixel_style_mode: int = 0 # 0 = Cozy Pixel 360p, 1 = Retro 270p, 2 = Soft Miniature HD


func _ready() -> void:
	_ensure_input_actions()


func _ensure_input_actions() -> void:
	var bindings: Dictionary = {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E, KEY_SPACE, KEY_ENTER],
		"choice_1": [KEY_1],
		"choice_2": [KEY_2],
		"choice_3": [KEY_3],
		"inventory": [KEY_I, KEY_TAB],
		"sprint": [KEY_SHIFT],
		"toggle_pixel_style": [KEY_P],
	}
	for action_name in bindings.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var keys: Array = bindings[action_name]
		for k in keys:
			var key_code: Key = k as Key
			var ev_phys := InputEventKey.new()
			ev_phys.physical_keycode = key_code
			if not InputMap.action_has_event(action_name, ev_phys):
				InputMap.action_add_event(action_name, ev_phys)
			var ev_log := InputEventKey.new()
			ev_log.keycode = key_code
			if not InputMap.action_has_event(action_name, ev_log):
				InputMap.action_add_event(action_name, ev_log)


func reset_prologue() -> void:
	prologue_choice = ""
	prologue_completed = false
	talked_to_daye = false
	talked_to_sirin = false
	talked_to_rostem = false
	has_wood = false
	has_water = false
	has_bread = false
	fire_restored = false
	chapter1_completed = false
	inventory.clear()
	is_dialogue_active = false
	is_inventory_open = false
	is_transitioning = false
	player_speed_multiplier = 1.0
	inventory_changed.emit(inventory)
	set_objective("Pause at the family doorstep — or flee uphill.")


func start_chapter1_state() -> void:
	talked_to_daye = false
	talked_to_sirin = false
	talked_to_rostem = false
	has_wood = false
	has_water = false
	has_bread = false
	fire_restored = false
	chapter1_completed = false
	is_dialogue_active = false
	is_inventory_open = false
	is_transitioning = false
	# Weight from carrying the kelim eases once Avin reaches the camp and sets it down
	set_movement_weight(1.0)
	if prologue_choice == "kelim" and not has_item("kelim"):
		add_item("kelim")
	elif prologue_choice == "photograph" and not has_item("photograph"):
		add_item("photograph")
	inventory_changed.emit(inventory)


func set_prologue_choice(choice: String) -> void:
	prologue_choice = choice
	if choice == "kelim":
		set_movement_weight(0.76)
		add_item("kelim")
	elif choice == "photograph":
		set_movement_weight(1.0)
		add_item("photograph")
	else:
		set_movement_weight(1.0)
	prologue_choice_made.emit(choice)


func add_item(item_id: String) -> void:
	if not ITEM_CATALOG.has(item_id):
		push_warning("Unknown inventory item: " + item_id)
		return
	if not inventory.has(item_id):
		inventory.append(item_id)
		inventory_changed.emit(inventory)
		item_collected.emit(item_id)


func remove_item(item_id: String) -> void:
	if inventory.has(item_id):
		inventory.erase(item_id)
		inventory_changed.emit(inventory)


func has_item(item_id: String) -> bool:
	return inventory.has(item_id)


func get_item_info(item_id: String) -> Dictionary:
	return ITEM_CATALOG.get(item_id, {})


func set_movement_weight(multiplier: float) -> void:
	player_speed_multiplier = clampf(multiplier, 0.5, 1.2)
	movement_weight_changed.emit(player_speed_multiplier)


func set_dialogue_active(active: bool) -> void:
	if is_dialogue_active == active:
		return
	is_dialogue_active = active
	if active and is_inventory_open:
		set_inventory_open(false)
	dialogue_state_changed.emit(active)


func set_inventory_open(open: bool) -> void:
	if is_inventory_open == open:
		return
	is_inventory_open = open
	inventory_toggled.emit(open)


func set_objective(text: String) -> void:
	current_objective = text
	objective_changed.emit(text)


func can_player_move() -> bool:
	return not is_dialogue_active and not is_inventory_open and not is_transitioning


func cycle_pixel_style() -> void:
	pixel_style_mode = (pixel_style_mode + 1) % 3
	pixel_style_changed.emit(pixel_style_mode)


func get_pixel_style_name() -> String:
	match pixel_style_mode:
		0:
			return "Cozy Pixel"
		1:
			return "Retro Pixel"
		_:
			return "Soft Miniature"
