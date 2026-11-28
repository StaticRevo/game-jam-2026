extends ColorRect

signal closed

const Actor = preload("res://scripts/characters/playable_character.gd")
const PRICES := {"Health": 3, "Speed": 2, "Shield": 4, "Berries": 1}
const DETAILS := {"Health": "Restore 40 HP", "Speed": "Run 50% faster for 10s", "Shield": "Block enemy damage for 8s", "Berries": "Restore 30 stamina"}
const SHEET = preload("res://assets/sprites/32x32.png")
const TILES := {"Health": Vector2i(5,31), "Speed": Vector2i(8,31), "Shield": Vector2i(9,31), "Berries": Vector2i(3,27)}
var wallet: Actor
var drinker: Actor
var balance := Label.new()
var stock := {}
var buy_buttons := {}
var use_buttons := {}

const CAT = preload("res://assets/sprites/FreeCat/1_Cat_Idle-Sheet.png")
const COIN = preload("res://assets/sprites/coin.png")
const ACCENTS := {"Health": "#ed997b", "Speed": "#edc46f", "Shield": "#bda9e6", "Berries": "#9bca96"}
var panel := PanelContainer.new()

func _ready() -> void:
	color = Color("#10171ce0")
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.add_theme_stylebox_override("panel", _box("#182d30", "#9ab898", 12, 1))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	header.add_child(_icon(CAT, Rect2(0,0,32,32), 46))
	var heading := VBoxContainer.new()
	header.add_child(heading)
	var title := _label("Clover's shop", 21, "#ffe4ad")
	title.theme_type_variation = &"HeadingLabel"
	heading.add_child(title)
	heading.add_child(_label("Trading with %s" % drinker.name, 13, "#bed6c7"))
	var purse := HBoxContainer.new()
	column.add_child(purse)
	purse.add_child(_icon(COIN, Rect2(0,0,16,16), 20))
	balance.add_theme_font_size_override("font_size", 15)
	balance.modulate = Color("#ffda85")
	purse.add_child(balance)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	column.add_child(scroll)
	var cards := VBoxContainer.new()
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 6)
	scroll.add_child(cards)
	for kind: String in PRICES:
		_add_item(cards, kind)
	var back := _button(column, "Back to game", func(): closed.emit())
	back.grab_focus()
	resized.connect(_fit)
	_fit()
	_refresh()

func _fit() -> void:
	var extent := Vector2(minf(344, size.x - 20), minf(480, size.y - 20)).floor()
	panel.offset_left = -floorf(extent.x / 2)
	panel.offset_right = panel.offset_left + extent.x
	panel.offset_top = -floorf(extent.y / 2)
	panel.offset_bottom = panel.offset_top + extent.y

func _box(fill: String, edge: String, padding: int, border: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(fill)
	style.border_color = Color(edge)
	style.set_border_width_all(border)
	style.set_corner_radius_all(4)
	for side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
		style.set_content_margin(side, padding)
	return style

func _icon(sheet: Texture2D, region: Rect2, pixels: int) -> TextureRect:
	var art := AtlasTexture.new()
	art.atlas = sheet
	art.region = region
	art.filter_clip = true
	var icon := TextureRect.new()
	icon.texture = art
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(pixels,pixels)
	return icon

func _label(caption: String, pixels: int, tint: String) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", pixels)
	label.modulate = Color(tint)
	return label

func _add_item(cards: VBoxContainer, kind: String) -> void:
	var card := PanelContainer.new()
	var style := _box("#253c3f", ACCENTS[kind], 7, 0)
	style.border_width_left = 3
	card.add_theme_stylebox_override("panel", style)
	cards.add_child(card)
	var body := VBoxContainer.new()
	card.add_child(body)
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 8)
	body.add_child(info)
	info.add_child(_icon(SHEET, Rect2(Vector2(TILES[kind]) * 32, Vector2(32,32)), 32))
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(copy)
	var name_line := HBoxContainer.new()
	copy.add_child(name_line)
	var item_name := "Trail berries" if kind == "Berries" else "%s potion" % kind
	var title := _label(item_name, 16, "#fff1d8")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_line.add_child(title)
	stock[kind] = _label("", 12, "#c4d8c9")
	name_line.add_child(stock[kind])
	var detail := _label(DETAILS[kind], 13, "#d0ddd5")
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(detail)
	var actions := HBoxContainer.new()
	body.add_child(actions)
	var price := int(PRICES[kind])
	var cost := "%d coin" % price if price == 1 else "%d coins" % price
	buy_buttons[kind] = _button(actions, "Buy · " + cost, _buy.bind(kind))
	use_buttons[kind] = _button(actions, "Eat" if kind == "Berries" else "Drink", _drink.bind(kind))

func _button(row: Container, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_stylebox_override("normal", _box("#365650", "#658b73", 5, 1))
	button.add_theme_stylebox_override("hover", _box("#48695b", "#dbbf83", 5, 1))
	button.add_theme_stylebox_override("pressed", _box("#29453c", "#dbbf83", 5, 1))
	button.add_theme_stylebox_override("disabled", _box("#293837", "#43534d", 5, 1))
	row.add_child(button)
	button.pressed.connect(action)
	return button

func _refresh() -> void:
	balance.text = "%d coins" % wallet.coins
	for kind: String in PRICES:
		stock[kind].text = "Owned %d" % wallet.potions[kind]
		buy_buttons[kind].disabled = wallet.coins < PRICES[kind]
		use_buttons[kind].disabled = not _can_drink(kind)


func _buy(kind: String) -> void:
	if wallet.coins >= PRICES[kind]:
		wallet.coins -= PRICES[kind]
		wallet.potions[kind] += 1
	_refresh()

func _can_drink(kind: String) -> bool:
	if wallet.potions[kind] <= 0 or not drinker.is_alive():
		return false
	match kind:
		"Berries": return drinker.stamina < drinker.max_stamina
		"Health": return drinker.health < drinker.max_health
		"Speed": return drinker.speed_potion_time <= 0
		"Shield": return drinker.shield_potion_time <= 0
	return false

func _drink(kind: String) -> void:
	if not _can_drink(kind):
		return
	wallet.potions[kind] -= 1
	match kind:
		"Berries": drinker.stamina = minf(drinker.max_stamina, drinker.stamina + 30)
		"Health": drinker.change_health(40)
		"Speed": drinker.speed_potion_time = 10
		"Shield": drinker.shield_potion_time = 8
	_refresh()
