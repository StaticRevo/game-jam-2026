extends Control

@export var forest_texture: Texture2D
@export var clean_sky_texture: Texture2D
@export_range(0.0, 200.0) var scroll_speed := 28.0

const PREVIEW_LABEL := Rect2(0, 0, 80, 32)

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
	var source := Rect2(Vector2.ZERO, forest_texture.get_size())
	var tile := _tile_size()
	var start := -floorf(fposmod(phase, 1.0) * tile.x)
	var mirrored := phase >= 1.0
	_draw_tile(source, tile, start, mirrored)
	_draw_tile(source, tile, start + tile.x, not mirrored)


func _tile_size() -> Vector2:
	var region_size := forest_texture.get_size()
	var cover_scale := maxf(size.x / region_size.x, size.y / region_size.y)
	return (region_size * cover_scale).ceil()


func _draw_tile(source: Rect2, tile: Vector2, x: float, mirrored: bool) -> void:
	# Alternating reflections match the pixels on both sides of each join.
	draw_set_transform(Vector2(x + tile.x if mirrored else x, size.y - tile.y),
		0.0, Vector2(-1.0 if mirrored else 1.0, 1.0))
	draw_texture_rect_region(forest_texture, Rect2(Vector2.ZERO, tile), source)
	if clean_sky_texture != null:
		# Cover the preview's baked-in label with the matching sky from the pack.
		var patch_size := (PREVIEW_LABEL.size * tile / source.size).ceil()
		draw_texture_rect_region(clean_sky_texture, Rect2(Vector2.ZERO, patch_size), PREVIEW_LABEL)
	draw_set_transform(Vector2.ZERO)
