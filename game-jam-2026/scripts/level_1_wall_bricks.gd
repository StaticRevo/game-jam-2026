@tool
extends Node2D

const HOUSE_TILES := preload("res://assets/tiles/overworld/house_tiles.png")
const BRICKS := Rect2(96, 112, 29, 16)

func _draw() -> void:
	for y in range(0, 146, 16):
		for x in range(0, 242, 29):
			draw_texture_rect_region(HOUSE_TILES, Rect2(Vector2(x, y), BRICKS.size), BRICKS, Color("#b3a1a2"))
