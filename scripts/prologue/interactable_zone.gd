extends Area3D
class_name InteractableZone

## Reusable contextual interactable area for doorstep objects, villagers, and triggers.

signal interacted

@export var prompt_text: String = "Examine"
@export var one_shot: bool = true
@export var available: bool = true


func _ready() -> void:
	add_to_group("interactable")


func is_available() -> bool:
	return available


func get_prompt_text() -> String:
	return prompt_text


func trigger_interact() -> void:
	if not available:
		return
	if one_shot:
		available = false
	interacted.emit()
