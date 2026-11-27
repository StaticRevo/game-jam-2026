@tool
extends Parallax2D

## Fraction of the viewport at which the bottom edge of this artwork is placed.
@export_range(0.0, 1.5, 0.01) var bottom_anchor := 1.0:
	set(value):
		bottom_anchor = value
		layout(_layout_size)

## Fine placement in viewport pixels. Both copies move together.
@export var placement_offset := Vector2.ZERO:
	set(value):
		placement_offset = value
		layout(_layout_size)

@export var fill_viewport_height := false:
	set(value):
		fill_viewport_height = value
		layout(_layout_size)

var _layout_size := Vector2.ZERO

func layout(viewport_size: Vector2) -> void:
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	_layout_size = viewport_size
	var tile := get_node_or_null("Tile") as Sprite2D
	var mirror := get_node_or_null("Mirror") as Sprite2D
	if tile == null or mirror == null or tile.texture == null:
		return

	var art_scale := maxf(1.0, floorf(viewport_size.y / 240.0))
	var tile_size := tile.texture.get_size()
	var tile_scale := Vector2(art_scale, art_scale)
	var tile_y := roundf(viewport_size.y * bottom_anchor - tile_size.y * art_scale)
	if fill_viewport_height:
		tile_scale.y = viewport_size.y / tile_size.y
		tile_y = 0.0

	var tile_width := tile_size.x * art_scale
	tile.scale = tile_scale
	mirror.scale = tile_scale
	tile.position = Vector2(0.0, tile_y) + placement_offset
	mirror.position = tile.position + Vector2(tile_width, 0.0)
	repeat_size = Vector2(tile_width * 2.0, 0.0)
	repeat_times = ceili(viewport_size.x / repeat_size.x) + 1
