extends ColorRect

signal closed

const Actor = preload("res://scripts/characters/playable_character.gd")
const Consumable = preload("res://scripts/items/consumable_data.gd")
var catalog := Consumable.catalog()
var feedback := Label.new()
var feedback_tween: Tween
var _sound := AudioStreamPlayer.new()
const SHOP_MUSIC = preload("res://assets/AssetsChris/Music/Shop Music.ogg")
const BUY_SOUND = preload("res://assets/sounds/coin.wav")
const USE_SOUND = preload("res://assets/sounds/power_up.wav")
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
	_sound.volume_db = -14.0
	add_child(_sound)
	var music := AudioStreamPlayer.new()
	music.name = "ShopMusic"
	music.stream = SHOP_MUSIC
	music.volume_db = -16.0
	music.autoplay = true
	add_child(music)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			music.stop()
	)
	color = Color("#10171ce0")
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.add_theme_stylebox_override("panel", _box("#32251d", "#a47c57", 12, 2))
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
	for kind: String in catalog:
		_add_item(cards, kind)
	feedback.add_theme_font_size_override(&"font_size", 8)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.custom_minimum_size.y = 18
	column.add_child(feedback)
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
	var style := _box("#453227", ACCENTS[kind], 7, 0)
	style.border_width_left = 3
	card.add_theme_stylebox_override("panel", style)
	cards.add_child(card)
	var body := VBoxContainer.new()
	card.add_child(body)
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 8)
	body.add_child(info)
	var data: Consumable = catalog[kind]
	var item_icon := TextureRect.new()
	item_icon.texture = data.texture
	item_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item_icon.custom_minimum_size = Vector2(32, 32)
	info.add_child(item_icon)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(copy)
	var name_line := HBoxContainer.new()
	copy.add_child(name_line)
	var item_name := data.item_label()
	var title := _label(item_name, 16, "#fff1d8")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_line.add_child(title)
	stock[kind] = _label("", 12, "#c4d8c9")
	name_line.add_child(stock[kind])
	var detail := _label(data.effect_text(), 13, "#d0ddd5")
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(detail)
	var actions := HBoxContainer.new()
	body.add_child(actions)
	var price := data.price
	var cost := "%d coin" % price if price == 1 else "%d coins" % price
	buy_buttons[kind] = _button(actions, "Buy · " + cost, _buy.bind(kind))
	use_buttons[kind] = _button(actions, "Eat" if kind == "Berries" else "Drink", _drink.bind(kind))

func _button(row: Container, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_stylebox_override("normal", _box("#5a412e", "#8c6b4c", 5, 1))
	button.add_theme_stylebox_override("hover", _box("#6d5034", "#dbbf83", 5, 1))
	button.add_theme_stylebox_override("pressed", _box("#3e2a20", "#dbbf83", 5, 1))
	button.add_theme_stylebox_override("disabled", _box("#342b24", "#5c5047", 5, 1))
	row.add_child(button)
	button.pressed.connect(action)
	return button

func _refresh() -> void:
	balance.text = "%d coins" % wallet.coins
	for kind: String in catalog:
		var data: Consumable = catalog[kind]
		var owned := wallet.inventory.count(String(data.item_id))
		stock[kind].text = "Owned %d" % owned
		use_buttons[kind].disabled = owned == 0

func _buy(kind: String) -> void:
	var data: Consumable = catalog[kind]
	var failure := wallet.buy_consumable(data)
	if failure.is_empty():
		_play_feedback(BUY_SOUND)
	_message(data.item_label() + " purchased" if failure.is_empty() else failure, failure.is_empty())
	_refresh()

func _drink(kind: String) -> void:
	var data: Consumable = catalog[kind]
	var result := wallet.use_consumable(data, drinker)
	var success := not result.has("error")
	if success:
		_play_feedback(USE_SOUND)
	_message("%s consumed  %s" % [data.item_label(), result.get("effect", "")] if success else result.error, success)
	_refresh()

func _play_feedback(stream: AudioStream) -> void:
	if not _sound.playing:
		_sound.stream = stream
		_sound.play()

func _message(message: String, success: bool) -> void:
	if feedback_tween != null:
		feedback_tween.kill()
	feedback.text = message
	feedback.modulate = Color("#b5e6a1") if success else Color("#f2a39b")
	feedback_tween = create_tween()
	feedback_tween.tween_interval(1.6)
	feedback_tween.tween_property(feedback, "modulate:a", 0.0, 0.24)
