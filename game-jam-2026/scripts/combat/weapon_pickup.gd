extends Area2D

const WeaponData = preload("res://scripts/combat/weapon_data.gd")
const Rewind = preload("res://scripts/rewind/rewind_manager.gd")

@export var data: WeaponData
@export var show_name := true
var holder: Node2D

func _ready() -> void:
	if data != null:
		$Sprite2D.texture = data.texture
		$Name.text = data.weapon_name
		$Name.visible = show_name

func rewind_properties() -> Array:
	return [&"holder"]

func interaction_hint() -> String:
	return "Equip " + data.weapon_name

func can_interact(character: Node) -> bool:
	return data != null and holder == null and character.is_in_group(&"human") and character.has_method(&"equip_weapon") and character.is_alive() and character.is_active

func interact(character: Node) -> void:
	if not Rewind.blocks_events(self) and can_interact(character):
		character.equip_weapon(self)

func equip_to(character: Node2D) -> void:
	holder = character
	hide()

func drop_at(point: Vector2) -> void:
	holder = null
	global_position = point
	show()
