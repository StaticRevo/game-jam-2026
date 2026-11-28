extends Area2D

const ItemData = preload("res://scripts/items/item_data.gd")
const Feedback = preload("res://scripts/items/item_feedback.gd")
const Rewind = preload("res://scripts/rewind/rewind_manager.gd")

@export var item_name: String = "Supply coin"
@export var data: ItemData
var collected := false

func _ready() -> void:
	if data == null:
		data = ItemData.token(item_name) as ItemData
	else:
		item_name = data.item_label()
	var sprites := find_children("*", "Sprite2D", false, false)
	Feedback.attach(self, data, sprites[0] as Sprite2D if not sprites.is_empty() else null)

func can_interact(character: CharacterBody2D) -> bool:
	return character.has_method("add_inventory_item") and character.is_in_group(&"human") and character.is_alive() and character.is_active and not collected

func interaction_hint() -> String:
	return "Pick up " + item_name

func interact(character: CharacterBody2D) -> void:
	if not can_interact(character) or Rewind.blocks_events(self):
		return
	if not character.add_inventory_item(item_name, data):
		Feedback.notify(self, data, false)
		return
	collected = true
	Feedback.notify(self, data, true)
	hide()
	set_deferred("monitorable", false)

func rewind_properties() -> Array:
	return [&"collected"]
