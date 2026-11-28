@tool
extends StaticBody2D

const WOOD := preload("res://assets/tiles/overworld/wood_platform.png")
const OPEN_HEIGHT := 91.0
const GROUND_Y := 39.0
const HEADER_Y := -137.0
const PANEL_TOP := -39.0
const ROPE := Color("#d1a477")
const IRON := Color("#41404a")
const BOLT := Color("#d7a56a")

var lift := 0.0:
	set(value):
		lift = value
		queue_redraw()


func raise_gate(level: Node) -> void:
	if collision_layer == 0:
		return
	StoryFX.dust(level, to_global(Vector2(0, GROUND_Y)), 7, Color("#bea184"))
	var motion: Tween = level.reaction_tween()
	motion.tween_property(self, "lift", 4.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(self, "lift", 2.0, 0.12)
	motion.tween_property(self, "lift", OPEN_HEIGHT + 2.0, 0.84).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(self, "lift", OPEN_HEIGHT, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await motion.finished
	collision_layer = 0
	StoryFX.shake(level, 1.3, 0.13)


func _draw() -> void:
	var top := PANEL_TOP - roundf(lift)
	var frame_height := GROUND_Y - HEADER_Y
	draw_polyline(PackedVector2Array([Vector2(-50, 36), Vector2(-23, 36), Vector2(-23, HEADER_Y + 5), Vector2(0, HEADER_Y + 5)]), Color("#6e4b32"), 2.0)
	for x in [-23.0, 15.0]:
		_plank(Rect2(x, HEADER_Y, 8, frame_height), Rect2(4, 12, 8, 20), Color("#c69b75"))
		draw_rect(Rect2(x, HEADER_Y, 2, frame_height), Color("#302227"))
		draw_rect(Rect2(x + 2, HEADER_Y + 10, 1, frame_height - 15), Color("#a97752"))
		draw_rect(Rect2(x - 2, GROUND_Y - 7, 12, 7), Color("#514648"))
		draw_rect(Rect2(x - 2, GROUND_Y - 7, 12, 2), Color("#82706b"))

	draw_line(Vector2(0, HEADER_Y + 5), Vector2(0, top + 2), ROPE, 2.0)
	for x in [-13.0, -5.0, 3.0, 11.0]:
		_plank(Rect2(x, top + 1, 5, 77), Rect2(14, 7, 5, 25), Color("#d0a583"))
		draw_rect(Rect2(x, top + 1, 1, 77), Color("#44302a"))
	for y in [2.0, 36.0, 68.0]:
		_plank(Rect2(-15, top + y, 32, 6), Rect2(0, 2, 32, 6), Color("#d9aa78"))
		draw_rect(Rect2(-15, top + y + 4, 32, 2), IRON)
		for x in [-12.0, 12.0]:
			draw_rect(Rect2(x, top + y + 2, 2, 2), BOLT)

	_plank(Rect2(-27, HEADER_Y - 2, 54, 9), Rect2(0, 1, 32, 9), Color("#e4b88d"))
	draw_rect(Rect2(-27, HEADER_Y + 5, 54, 2), Color("#362629"))
	for x in [-23.0, 20.0]:
		draw_rect(Rect2(x, HEADER_Y - 1, 4, 7), IRON)
		draw_rect(Rect2(x + 1, HEADER_Y + 1, 2, 2), BOLT)
	var axle := Vector2(0, HEADER_Y + 4)
	draw_rect(Rect2(axle - Vector2(5, 5), Vector2(10, 10)), IRON)
	draw_rect(Rect2(axle - Vector2(3, 3), Vector2(6, 6)), Color("#96714b"))
	var spoke := Vector2.from_angle(lift * 0.24) * 3.0
	draw_line((axle - spoke).round(), (axle + spoke).round(), BOLT, 2.0)


func _plank(bounds: Rect2, source: Rect2, tint: Color) -> void:
	draw_texture_rect_region(WOOD, bounds, source, tint)
