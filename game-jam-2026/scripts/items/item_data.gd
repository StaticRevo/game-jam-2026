extends Resource

enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }
const NAMES := ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
const COLORS := [Color("#c9cdd8"), Color("#8cdb8a"), Color("#85c4ff"), Color("#d1a3ff"), Color("#ffd26e")]
const COINS := preload("res://assets/sprites/coin.png")

@export var item_id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var category := "Collectible"
@export var rarity: Rarity = Rarity.COMMON
@export var texture: Texture2D
@export var ground_texture: Texture2D
@export_range(1, 999) var max_stack := 99
@export_range(0.2, 2.0, 0.05) var ground_scale := 0.60
@export_range(0.0, 1.0, 0.05) var glow_intensity := 0.45
@export var pickup_sound: AudioStream
@export var special_effect := ""

func item_label() -> String:
	return display_name

func color() -> Color:
	return COLORS[rarity]

func rarity_label() -> String:
	return NAMES[rarity]

## Existing campaign tokens and coins use the original coin artwork.
static func token(item_name: String) -> Resource:
	var item = load("res://scripts/items/item_data.gd").new()
	item.display_name = item_name
	item.item_id = StringName(item_name)
	item.description = "A collectible kept in Human’s pack."
	var icon := AtlasTexture.new()
	icon.atlas = COINS
	icon.region = Rect2(0, 0, 16, 16)
	icon.filter_clip = true
	item.texture = icon
	return item
