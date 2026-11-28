extends Area2D

const WeaponData = preload("res://scripts/combat/weapon_data.gd")
const Rewind = preload("res://scripts/rewind/rewind_manager.gd")

@export var data: WeaponData
@export var show_name := false
const Feedback = preload("res://scripts/items/item_feedback.gd")
var holder: Node2D
var visual: Node2D

func _ready() -> void:
	if data != null:
		visual = Feedback.attach(self, data, $Sprite2D)
		$Name.text = data.item_label()
		$Name.add_theme_color_override(&"font_color", data.color())
		$Name.visible = show_name

func rewind_properties() -> Array:
	return [&"holder"]

func prompt_label() -> String:
	return "Pick up"

func interaction_hint() -> String:
	return "Equip " + data.item_label()

func can_interact(character: Node) -> bool:
	return data != null and holder == null and character.is_in_group(&"human") and character.has_method(&"equip_weapon") and character.is_alive() and character.is_active

func interact(character: Node) -> void:
	if not Rewind.blocks_events(self) and can_interact(character):
		character.equip_weapon(self)

func notify_inventory_full() -> void:
	Feedback.notify(self, data, false)

func equip_to(character: Node2D) -> void:
	holder = character
	Feedback.notify(self, data, true)
	hide()

func drop_at(point: Vector2) -> void:
	holder = null
	global_position = point
	show()
	if visual != null:
		visual.play_drop()
