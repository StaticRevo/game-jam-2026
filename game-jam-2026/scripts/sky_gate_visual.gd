@tool
extends Node2D

const OUTLINE := Color("#282838")
const IRON := Color("#545d72")
const IRON_EDGE := Color("#8491a6")
const BRASS := Color("#b37b49")
const BRASS_EDGE := Color("#f2c77b")

func _draw() -> void:
	var collider := get_parent().get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collider == null or collider.shape == null:
		return
	var bounds := collider.transform * collider.shape.get_rect()
	var left := bounds.position.x
	var right := bounds.end.x
	var top := bounds.position.y
	var bottom := bounds.end.y
	var tall := bounds.size.y >= 40.0

	for x in [left, right - 3.0]:
		draw_rect(Rect2(x, top, 3.0, bounds.size.y), OUTLINE)
		draw_rect(Rect2(x + 1.0, top + 1.0, 1.0, bounds.size.y - 2.0), IRON_EDGE)
	if tall:
		draw_rect(Rect2(-1.5, top + 3.0, 3.0, bounds.size.y - 6.0), OUTLINE)
		draw_rect(Rect2(-0.5, top + 3.0, 1.0, bounds.size.y - 6.0), IRON)

	for y in [top, lerpf(top, bottom, 0.31), lerpf(top, bottom, 0.72), bottom - 3.0]:
		draw_rect(Rect2(left, y, bounds.size.x, 3.0), OUTLINE)
		draw_rect(Rect2(left + 1.0, y, bounds.size.x - 2.0, 1.0), BRASS_EDGE)
		draw_rect(Rect2(left + 2.0, y + 1.0, bounds.size.x - 4.0, 1.0), BRASS)

	if tall:
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, -7.0), Vector2(5.0, 0.0), Vector2(0.0, 7.0), Vector2(-5.0, 0.0),
		]), OUTLINE)
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, -5.0), Vector2(3.0, 0.0), Vector2(0.0, 5.0), Vector2(-3.0, 0.0),
		]), BRASS_EDGE)
		draw_rect(Rect2(-1.0, -2.0, 2.0, 4.0), IRON)
