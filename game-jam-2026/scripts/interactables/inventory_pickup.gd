extends Area2D

@export var item_name: String = "Supply coin"

var collected := false

func can_interact(character: CharacterBody2D) -> bool:
	return character.has_method("add_inventory_item") and character.is_in_group(&"human") and not collected

func interaction_hint() -> String:
	return "Pick up " + item_name.to_lower()

func interact(character: CharacterBody2D) -> void:
	if not can_interact(character):
		return
	collected = true
	character.call("add_inventory_item", item_name)
	hide()
	set_deferred("monitorable", false)

func rewind_properties() -> Array:
	return [&"collected"]
