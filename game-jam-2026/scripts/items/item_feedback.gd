extends RefCounted

const Visual = preload("res://scripts/items/ground_item_visual.gd")

static func attach(item: Node2D, data: Resource, sprite: Sprite2D) -> Node2D:
	if sprite == null:
		sprite = Sprite2D.new()
		item.add_child(sprite)
	var visual := Visual.new()
	visual.data = data
	visual.sprite = sprite
	item.add_child(visual)
	# Draw glow and shadow below the sprite, retaining the real pickup position.
	item.move_child(visual, sprite.get_index())
	return visual

static func notify(item: Node2D, data: Resource, success: bool) -> void:
	var tree := item.get_tree()
	tree.call_group(&"item_inspector", &"show_pickup", data, success, item.get_global_transform_with_canvas().origin)
