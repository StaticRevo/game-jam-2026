extends Button

signal item_dropped(source: int, target: int)

var slot_index: int
var inventory: Control

func _get_drag_data(_at_position: Vector2) -> Variant:
	if icon == null or not inventory.can_move_slot(slot_index):
		return null
	var preview := TextureRect.new()
	preview.texture = icon
	preview.custom_minimum_size = Vector2(44, 44)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_drag_preview(preview)
	return self

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return is_instance_valid(data) and data is Button and data.get_script() == get_script() and data.inventory == inventory and data != self and data.icon != null and inventory.can_move_slot(slot_index) and inventory.can_move_slot(data.slot_index)

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	item_dropped.emit(data.slot_index, slot_index)
