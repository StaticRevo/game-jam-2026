extends CanvasLayer

@onready var layers: Node2D = $Layers

func _ready() -> void:
	get_viewport().size_changed.connect(_layout_layers)
	_layout_layers()
	_update_scroll()

func _process(_delta: float) -> void:
	_update_scroll()

func _layout_layers() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var art_scale := maxf(1.0, floorf(viewport_size.y / 240.0))
	for layer_node in layers.get_children():
		var parallax := layer_node as Parallax2D
		var tile := parallax.get_node("Tile") as Sprite2D
		var mirror := parallax.get_node("Mirror") as Sprite2D
		var tile_size := tile.texture.get_size()
		var tile_scale := Vector2(art_scale, art_scale)
		var tile_y := roundf(viewport_size.y * float(parallax.get_meta(&"bottom")) - tile_size.y * art_scale)
		if parallax.name == &"Sky":
			tile_scale.y = viewport_size.y / tile_size.y
			tile_y = 0.0
		var tile_width := tile_size.x * art_scale
		tile.scale = tile_scale
		mirror.scale = tile_scale
		tile.position = Vector2(0.0, tile_y)
		mirror.position = Vector2(tile_width, tile_y)
		parallax.repeat_size = Vector2(tile_width * 2.0, 0.0)
		parallax.repeat_times = ceili(viewport_size.x / parallax.repeat_size.x) + 1

func _update_scroll() -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var scroll_x := -camera.get_screen_center_position().x * camera.zoom.x
	for layer_node in layers.get_children():
		var parallax := layer_node as Parallax2D
		parallax.screen_offset = Vector2(scroll_x, 0.0)
