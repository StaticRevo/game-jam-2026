extends VBoxContainer

const SLOT_COUNT := 9
const ItemData = preload("res://scripts/items/item_data.gd")
const Rewind = preload("res://scripts/rewind/rewind_manager.gd")
const Consumable = preload("res://scripts/items/consumable_data.gd")
const Inspector = preload("res://scripts/ui/item_inspector.gd")

var _slots: Array[PanelContainer] = []
var _icons: Array[TextureRect] = []
var _item_fades: Dictionary = {}
var _counts: Array[Label] = []
var _fallback_items := {}
var _rarity_styles := {}
var hovered_slot := -1
var _normal := StyleBoxFlat.new()
var _selected := StyleBoxFlat.new()
var _items: Array[Dictionary] = []
var _shortcuts: Array[Label] = []
var _previous_items: Array[Dictionary] = []
var _pending_highlights: Dictionary = {}
var _slot_pulses: Dictionary = {}
var _inspector: Inspector
var _actor: Node
var gameplay_visible := true:
	set(value):
		gameplay_visible = value
		if not value:
			hide()
var _shown_balance := -1
var _coin_pulse: Tween
@onready var _coin_amount: Label = $Header/CoinBalance/Amount
@onready var _detail: Label = $Header/Detail
@onready var _row: HBoxContainer = $Slots

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_inspector = Inspector.new()
	_inspector.hotbar = self
	add_child(_inspector)
	_normal.bg_color = Color("#241a17")
	_normal.border_color = Color("#594433")
	_normal.set_border_width_all(2)
	_selected = _normal.duplicate()
	_selected.border_color = Color(0.92, 0.75, 0.42)
	for index in SLOT_COUNT:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(32, 32)
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.gui_input.connect(_select_with_mouse.bind(index))
		slot.mouse_entered.connect(func() -> void: hovered_slot = index)
		slot.mouse_exited.connect(func() -> void:
			if hovered_slot == index:
				hovered_slot = -1
		)
		_row.add_child(slot)
		_slots.append(slot)
		var padding := MarginContainer.new()
		padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for edge in ["left", "right", "top", "bottom"]:
			padding.add_theme_constant_override("margin_" + edge, 4)
		slot.add_child(padding)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		padding.add_child(icon)
		_icons.append(icon)
		var count := Label.new()
		count.add_theme_font_size_override(&"font_size", 8)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(count)
		_counts.append(count)
		var shortcut := Label.new()
		shortcut.text = str(index + 1)
		shortcut.add_theme_font_size_override(&"font_size", 8)
		shortcut.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		shortcut.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shortcut.add_theme_color_override(&"font_outline_color", Color("#20130e"))
		shortcut.add_theme_constant_override(&"outline_size", 3)
		slot.add_child(shortcut)
		_shortcuts.append(shortcut)

func _process(_delta: float) -> void:
	_actor = _active_human() if gameplay_visible else null
	visible = _actor != null
	if not visible:
		hovered_slot = -1
		return
	_update_coin_balance(_actor.coins)
	_items = _build_items(_actor)
	var selected: int = _actor.selected_inventory_slot
	for index in SLOT_COUNT:
		var item := _items[index] if index < _items.size() else {}
		_slots[index].add_theme_stylebox_override(&"panel", _slot_style(item.get("data"), index == selected, index == hovered_slot))
		_update_icon(index, item.get("icon"))
		var quantity: int = item.get("quantity", 0)
		_counts[index].text = str(quantity) if quantity > 0 else ("E" if item.has("weapon") and item.weapon == _actor.combat.equipped_weapon else "")
		var previous := _previous_items[index] if index < _previous_items.size() else {}
		if not item.is_empty() and (item.get("data") != previous.get("data") or quantity > int(previous.get("quantity", 0))):
			_pending_highlights[index] = true
		if Rewind.blocks_events(self):
			_pending_highlights.clear()
		elif not get_tree().paused and _pending_highlights.erase(index):
			_pulse_slot(index)
	_previous_items = _items.duplicate(true)
	var highlighted := _items[selected] if selected < _items.size() else {}
	var caption: String = highlighted.get("name", "Empty hand" if selected == 0 else "Empty slot")
	var amount: int = highlighted.get("quantity", 0)
	var use_hint := "  ·  F Use" if highlighted.get("data") is Consumable else ""
	_detail.text = caption + ("  x%d" % amount if amount > 1 else "") + use_hint

func _active_human() -> Node:
	for actor in get_tree().get_nodes_in_group(&"human"):
		if actor.is_in_group(&"playable_character") and actor.is_active and actor.is_alive():
			return actor
	return null

func _build_items(actor: Node) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	items.append({"name": "Fists"})
	for weapon in actor.combat.carried_weapons:
		if is_instance_valid(weapon):
			items.append({"name": weapon.data.item_label(), "icon": weapon.data.texture, "data": weapon.data, "weapon": weapon})
	var stack_indices := {}
	for item in actor.inventory:
		var data: ItemData = actor.inventory_data.get(item)
		if data == null:
			if not _fallback_items.has(item):
				_fallback_items[item] = ItemData.token(item)
			data = _fallback_items[item]
		var index := int(stack_indices.get(item, -1))
		if index >= 0 and int(items[index].quantity) < data.max_stack:
			items[index].quantity += 1
		elif items.size() < SLOT_COUNT:
			stack_indices[item] = items.size()
			items.append({"name": data.item_label(), "data": data, "icon": data.texture, "quantity": 1})
	return items

func _update_coin_balance(balance: int) -> void:
	if balance == _shown_balance:
		return
	var increased := _shown_balance >= 0 and balance > _shown_balance
	_shown_balance = balance
	_coin_amount.text = "%d coin" % balance if balance == 1 else "%d coins" % balance
	if _coin_pulse != null:
		_coin_pulse.kill()
	_coin_amount.self_modulate = Color.WHITE
	if increased and not get_tree().paused and not Rewind.blocks_events(self):
		_coin_amount.self_modulate = Color(1.25, 1.18, 1.12)
		_coin_pulse = create_tween()
		_coin_pulse.tween_property(_coin_amount, "self_modulate", Color.WHITE, 0.24)

func _pulse_slot(index: int) -> void:
	if _slot_pulses.has(index):
		_slot_pulses[index].kill()
	var slot := _slots[index]
	slot.modulate = Color(1.45, 1.22, 0.8)
	var pulse := create_tween()
	pulse.tween_property(slot, "modulate", Color.WHITE, 0.45)
	_slot_pulses[index] = pulse

func _update_icon(index: int, texture: Texture2D) -> void:
	var icon := _icons[index]
	if icon.texture == texture:
		return
	if _item_fades.has(index):
		_item_fades[index].kill()
		_item_fades.erase(index)
	icon.texture = texture
	icon.modulate.a = 1.0
	if texture != null and not Rewind.blocks_events(self):
		icon.modulate.a = 0.45
		var fade := create_tween()
		fade.tween_property(icon, "modulate:a", 1.0, 0.16)
		_item_fades[index] = fade

func _slot_style(data: ItemData, selected: bool, hovered: bool) -> StyleBoxFlat:
	if data == null and not hovered:
		return _selected if selected else _normal
	var key := "%s/%s/%s" % [data.rarity if data != null else -1, selected, hovered]
	if not _rarity_styles.has(key):
		var style := _normal.duplicate() as StyleBoxFlat
		style.border_color = data.color() if data != null else _selected.border_color
		style.set_border_width_all(3 if selected else 2)
		style.bg_color = style.bg_color.lightened(0.17 if hovered else (0.11 if selected else 0.0))
		_rarity_styles[key] = style
	return _rarity_styles[key]

func _select_with_mouse(event: InputEvent, slot: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		get_viewport().set_input_as_handled()
		if is_instance_valid(_actor) and gameplay_visible and not get_tree().paused:
			_actor.combat.select_inventory_slot(slot)

func _input(event: InputEvent) -> void:
	if not gameplay_visible or get_tree().paused or not event is InputEventKey or not event.pressed or event.echo:
		return
	if (event.keycode if event.keycode != KEY_NONE else event.physical_keycode) != KEY_F:
		return
	var actor := _active_human()
	if actor == null:
		return
	var items := _build_items(actor)
	var slot: int = actor.selected_inventory_slot
	if slot < 0 or slot >= items.size():
		return
	var data := items[slot].get("data") as Consumable
	if data == null:
		return
	var result: Dictionary = actor.use_consumable(data)
	if result.has("error"):
		_inspector.show_item_notice(data, result.error, false)
	get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if not gameplay_visible or not is_visible_in_tree() or not is_instance_valid(_actor) or not _actor.is_alive() or not _actor.is_active or get_tree().paused or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	if key >= KEY_1 and key <= KEY_9:
		_actor.combat.select_inventory_slot(key - KEY_1)
		get_viewport().set_input_as_handled()
