extends "res://scripts/items/item_data.gd"

enum Effect { HEALTH, STAMINA, SPEED, SHIELD }
const SPEED_MULTIPLIER := 1.5
const SHEET := preload("res://assets/sprites/32x32.png")
static var _catalog: Dictionary = {}

@export var effect: Effect
@export var amount := 0.0
@export var duration := 0.0
@export var price := 1

static func catalog() -> Dictionary:
	if _catalog.is_empty():
		_add("Health", "Health potion", Effect.HEALTH, 40, 0, 3, Vector2i(5, 31))
		_add("Speed", "Speed potion", Effect.SPEED, 0, 10, 2, Vector2i(8, 31))
		_add("Shield", "Shield potion", Effect.SHIELD, 0, 8, 4, Vector2i(9, 31))
		_add("Berries", "Trail berries", Effect.STAMINA, 30, 0, 1, Vector2i(3, 27))
	return _catalog

static func _add(key: String, title: String, effect_id: int, power: float, seconds: float, cost: int, tile: Vector2i) -> void:
	var item = load("res://scripts/items/consumable_data.gd").new()
	item.item_id = StringName("consumable_" + key.to_lower())
	item.display_name = title
	item.category = "Consumable"
	item.rarity = 0 if key == "Berries" else 1
	item.max_stack = 9
	item.effect = effect_id
	item.amount = power
	item.duration = seconds
	item.price = cost
	var icon := AtlasTexture.new()
	icon.atlas = SHEET
	icon.region = Rect2(Vector2(tile) * 32, Vector2(32, 32))
	icon.filter_clip = true
	item.texture = icon
	_catalog[key] = item

func effect_text() -> String:
	match effect:
		Effect.HEALTH: return "Restores %.0f HP." % amount
		Effect.STAMINA: return "Restores %.0f stamina." % amount
		Effect.SPEED: return "+%d%% movement speed for %.0f s." % [roundi((SPEED_MULTIPLIER - 1.0) * 100.0), duration]
		Effect.SHIELD: return "Blocks incoming damage for %.0f s." % duration
	return ""

func effect_color() -> Color:
	match effect:
		Effect.HEALTH: return Color("#ff9e8c")
		Effect.STAMINA: return Color("#a9e5a1")
		Effect.SPEED: return Color("#ffce76")
		Effect.SHIELD: return Color("#c7b1fa")
	return Color.WHITE

func restriction(target: Node) -> String:
	if not is_instance_valid(target) or not target.is_alive():
		return "No living recipient"
	match effect:
		Effect.HEALTH:
			if target.health >= target.max_health: return "Health already full"
		Effect.STAMINA:
			if target.stamina >= target.max_stamina: return "Stamina already full"
		Effect.SPEED:
			if target.speed_potion_time > 0: return "Speed already active"
		Effect.SHIELD:
			if target.shield_potion_time > 0: return "Shield already active"
	return ""

func apply_to(target: Node) -> String:
	match effect:
		Effect.HEALTH:
			var previous: float = target.health
			target.change_health(amount)
			return "+%.0f HP" % (target.health - previous)
		Effect.STAMINA:
			var previous: float = target.stamina
			target.stamina = minf(target.max_stamina, target.stamina + amount)
			return "+%.0f stamina" % (target.stamina - previous)
		Effect.SPEED:
			target.speed_potion_time = duration
			return "Speed for %.0f s" % duration
		Effect.SHIELD:
			target.shield_potion_time = duration
			return "Shield for %.0f s" % duration
	return ""
