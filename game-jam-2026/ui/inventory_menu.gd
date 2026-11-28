extends CenterContainer

signal closed

const Slot = preload("res://ui/inventory_slot.gd")
const MenuSounds = preload("res://ui/menu_sounds.gd")
const ATLAS := preload("res://assets/sprites/32x32.png")
const COINS := preload("res://assets/sprites/coin.png")
const MAIN_HAND := 0
const GRID_SIDE := 8
const SLOT_SIZE := 40
const SLOT_GAP := 4
const GRID_HEIGHT := GRID_SIDE * SLOT_SIZE + (GRID_SIDE - 1) * SLOT_GAP

var live_character: Node
var contents: Array[Dictionary] = []
var buttons: Array[Button] = []
var selected := -1
var status: Label
var close_button: Button

func _ready() -> void:
	reset_inventory()
	var panel := PanelContainer.new()
	var wood := StyleBoxFlat.new()
	wood.bg_color = Color("#493126")
	wood.border_color = Color("#a67a50")
	wood.set_border_width_all(3)
	wood.shadow_color = Color("#100b09b0")
	wood.shadow_size = 8
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		wood.set_content_margin(side, 14)
	panel.add_theme_stylebox_override("panel", wood)
	add_child(panel)
	panel.draw.connect(_draw_paneling.bind(panel))

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	panel.add_child(content)

	var header := HBoxContainer.new()
	content.add_child(header)
	var title := Label.new()
	title.text = "Inventory"
	title.add_theme_font_size_override("font_size", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	close_button = Button.new()
	close_button.text = "Close"
	header.add_child(close_button)
	MenuSounds.bind(close_button)
	close_button.pressed.connect(closed.emit)

	var equipment := HBoxContainer.new()
	content.add_child(equipment)
	var hand := Label.new()
	hand.text = "Main hand"
	equipment.add_child(hand)
	_add_slot(equipment, MAIN_HAND)

	content.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.follow_focus = true
	content.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = GRID_SIDE
	grid.add_theme_constant_override("h_separation", SLOT_GAP)
	grid.add_theme_constant_override("v_separation", SLOT_GAP)
	scroll.add_child(grid)
	for index in range(1, contents.size()):
		_add_slot(grid, index)

	status = Label.new()
	status.text = "Use the backpack slots to sort items." if live_character != null else "Drag or select two slots to move an item."
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(245, 38)
	content.add_child(status)
	resized.connect(_fit_grid.bind(scroll, panel, content))
	_fit_grid(scroll, panel, content)
	_update_slots()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#171211b8"))

func _fit_grid(scroll: ScrollContainer, panel: PanelContainer, content: VBoxContainer) -> void:
	var chrome := panel.get_theme_stylebox("panel").get_minimum_size().y
	chrome += content.get_combined_minimum_size().y - scroll.custom_minimum_size.y
	scroll.custom_minimum_size.y = clampf(size.y - chrome - 16, SLOT_SIZE, GRID_HEIGHT)

func _draw_paneling(panel: PanelContainer) -> void:
	for y in range(26, int(panel.size.y) - 4, 26):
		panel.draw_line(Vector2(3, y), Vector2(panel.size.x - 3, y), Color("#2b1c16"), 2)
		panel.draw_line(Vector2(3, y + 2), Vector2(panel.size.x - 3, y + 2), Color("#604232"), 1)
	for x in [8.0, panel.size.x - 8.0]:
		for y in [8.0, panel.size.y - 8.0]:
			panel.draw_rect(Rect2(x - 2, y - 2, 4, 4), Color("#a8a095"))
			panel.draw_line(Vector2(x - 1, y + 1), Vector2(x + 1, y - 1), Color("#56483d"), 1)

func reset_inventory() -> void:
	contents.clear()
	contents.resize(1 + GRID_SIDE * GRID_SIDE)
	for index in contents.size():
		contents[index] = {}
	if live_character == null:
		contents[1] = {"name": "Coin", "icon": _crop(COINS, Rect2(0, 0, 16, 16))}
		contents[2] = {"name": "Star", "icon": _crop(ATLAS, Rect2(352, 0, 32, 32))}
	else:
		var combat = live_character.get("combat")
		var weapon = combat.equipped_weapon if combat != null else null
		if weapon != null:
			contents[MAIN_HAND] = {"name": weapon.data.weapon_name, "icon": weapon.data.texture}
		for index in mini(live_character.inventory.size(), GRID_SIDE * GRID_SIDE):
			var item: String = live_character.inventory[index]
			contents[index + 1] = {"name": item, "icon": _crop(COINS, Rect2(0, 0, 16, 16))}
	selected = -1
	if is_instance_valid(status):
		status.text = "Use the backpack slots to sort items." if live_character != null else "Drag or select two slots to move an item."
		_update_slots()

func get_main_hand() -> Dictionary:
	return contents[MAIN_HAND].duplicate()

func _crop(atlas: Texture2D, region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = region
	texture.filter_clip = true
	return texture

func _add_slot(parent: Container, index: int) -> void:
	var slot := Slot.new()
	slot.slot_index = index
	slot.inventory = self
	slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	slot.expand_icon = true
	slot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var inset := StyleBoxFlat.new()
	inset.bg_color = Color("#383020") if index == MAIN_HAND else Color("#241a16")
	inset.border_color = Color("#b58b53") if index == MAIN_HAND else Color("#805b42")
	inset.set_border_width_all(2)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		inset.set_content_margin(side, 4)
	slot.add_theme_stylebox_override("normal", inset)
	var hover := inset.duplicate() as StyleBoxFlat
	hover.bg_color = inset.bg_color.lightened(0.15)
	slot.add_theme_stylebox_override("hover", hover)
	slot.add_theme_stylebox_override("pressed", hover)
	slot.pressed.connect(_select_slot.bind(index))
	slot.item_dropped.connect(_move_item)
	parent.add_child(slot)
	buttons.append(slot)

func _select_slot(index: int) -> void:
	if not can_move_slot(index):
		status.text = "Equip a weapon in the level to change your main hand."
		return
	if selected == index:
		selected = -1
		status.text = "Selection cleared."
	elif selected >= 0:
		_move_item(selected, index)
		return
	elif not contents[index].is_empty():
		selected = index
		status.text = "Selected %s. Choose a destination." % contents[index]["name"]
	_update_slots()

func can_move_slot(index: int) -> bool:
	return live_character == null or index != MAIN_HAND

func _move_item(source: int, target: int) -> void:
	if not can_move_slot(source) or not can_move_slot(target):
		selected = -1
		status.text = "Equip a weapon in the level to change your main hand."
		_update_slots()
		return
	var item := contents[source]
	contents[source] = contents[target]
	contents[target] = item
	selected = -1
	status.text = "Moved %s." % item["name"]
	if source == MAIN_HAND or target == MAIN_HAND:
		status.text = "Main hand: %s" % contents[MAIN_HAND].get("name", "Empty")
	if live_character != null:
		var sorted_items: Array[String] = []
		for index in range(1, contents.size()):
			if not contents[index].is_empty():
				sorted_items.append(contents[index].name)
		sorted_items.append_array(live_character.inventory.slice(GRID_SIDE * GRID_SIDE))
		live_character.inventory = sorted_items
	MenuSounds.play(get_tree())
	_update_slots()

func _update_slots() -> void:
	for index in buttons.size():
		var button := buttons[index]
		button.icon = contents[index].get("icon")
		button.text = ">" if index == selected else ""
		var slot_name := "Main hand" if index == MAIN_HAND else "Slot %d" % index
		button.tooltip_text = "%s: %s" % [slot_name, contents[index].get("name", "Empty")]
