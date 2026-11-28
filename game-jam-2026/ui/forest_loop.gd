extends Control

@export var forest_texture: Texture2D
@export_range(0.0, 200.0) var scroll_speed := 28.0

var phase := 0.0


func _ready() -> void:
	resized.connect(queue_redraw)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or forest_texture == null:
		return
	var width := _tile_size().x
	if width > 0.0:
		phase = fposmod(phase + scroll_speed * delta / width, 2.0)
		queue_redraw()


func _draw() -> void:
	if forest_texture == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var source := _forest_region()
	var tile := _tile_size()
	var start := -floorf(fposmod(phase, 1.0) * tile.x)
	var mirrored := phase >= 1.0
	_draw_tile(source, tile, start, mirrored)
	_draw_tile(source, tile, start + tile.x, not mirrored)


func _forest_region() -> Rect2:
	var texture_size := forest_texture.get_size()
	# Leave most of the empty sky outside the menu composition.
	var sky_margin := floorf(texture_size.y * 0.22)
	return Rect2(0, sky_margin, texture_size.x, texture_size.y - sky_margin)


func _tile_size() -> Vector2:
	var region_size := _forest_region().size
	var cover_scale := maxf(size.x / region_size.x, size.y / region_size.y)
	return (region_size * cover_scale).ceil()

func ambient_vertical_bounds() -> Vector2:
	if forest_texture == null or size.y <= 0.0:
		return Vector2.ZERO
	# Bottom of the upper canopy and top of the grass in the forest artwork.
	var rows := Vector2(0.60, 0.91) * forest_texture.get_height()
	var source := _forest_region()
	var tile_height := _tile_size().y
	var bounds := Vector2.ONE * (size.y - tile_height) + (rows - Vector2.ONE * source.position.y) * tile_height / source.size.y
	return bounds.clamp(Vector2.ZERO, Vector2.ONE * size.y)


func _draw_tile(source: Rect2, tile: Vector2, x: float, mirrored: bool) -> void:
	# Alternating reflections match the pixels on both sides of each join.
	draw_set_transform(Vector2(x + tile.x if mirrored else x, size.y - tile.y),
		0.0, Vector2(-1.0 if mirrored else 1.0, 1.0))
	draw_texture_rect_region(forest_texture, Rect2(Vector2.ZERO, tile), source)
	draw_set_transform(Vector2.ZERO)
