@tool
extends Parallax2D

@export var repeat_horizontally := true
@export var placement_offset := Vector2.ZERO
@export var use_world_anchor := false
@export var world_anchor := Vector2.ZERO
@export var source_pivot := Vector2.ZERO

var _tiles: Array[Sprite2D] = []
var _tile_width := 0.0
var _base := Vector2.ZERO

func layout(viewport_size: Vector2, pixel_scale: float, offset: Vector2) -> void:
	if _tiles.is_empty():
		_tiles.assign([$Tile, $Mirror])
	var first := _tiles[0]
	# Snap the strip width once so adjacent copies always share the same pixel boundary.
	_tile_width = ceilf(first.texture.get_width() * pixel_scale)
	var strip_scale := _tile_width / first.texture.get_width() if repeat_horizontally else pixel_scale
	_base = Vector2(0.0, viewport_size.y - first.texture.get_height() * pixel_scale) + placement_offset + offset
	var count := ceili(viewport_size.x / _tile_width) + 2 if repeat_horizontally and not use_world_anchor else 1
	while _tiles.size() < count:
		var tile := Sprite2D.new()
		tile.texture = first.texture
		tile.centered = false
		add_child(tile)
		_tiles.append(tile)
	for i in _tiles.size():
		_tiles[i].visible = i < count
		_tiles[i].scale = Vector2.ONE * strip_scale
		_tiles[i].flip_h = i % 2 == 1

func place(center: Vector2, zoom: Vector2, viewport_size: Vector2, reference_y: float, pixel_scale: float, vertical_strength: float, offset: Vector2) -> void:
	if use_world_anchor:
		_tiles[0].position = (viewport_size * 0.5 + (world_anchor - center) * zoom - source_pivot * pixel_scale + placement_offset + offset).round()
		return

	var shift := Vector2(-center.x * zoom.x, -(center.y - reference_y) * zoom.y * vertical_strength) * scroll_scale
	var origin := _base + shift
	if repeat_horizontally:
		var phase := fposmod(-origin.x, _tile_width * 2.0)
		var offset_tiles := int(floorf(phase / _tile_width))
		var start_x := -roundf(fposmod(phase, _tile_width))
		for i in _tiles.size():
			var tile := _tiles[i]
			if tile.visible:
				tile.position = Vector2(start_x + i * _tile_width, roundf(origin.y))
				tile.flip_h = (i + offset_tiles) % 2 == 1
	else:
		_tiles[0].position = origin
