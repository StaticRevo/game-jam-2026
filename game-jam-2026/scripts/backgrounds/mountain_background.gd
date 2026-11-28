@tool
extends CanvasLayer

const MountainLayer = preload("res://scripts/backgrounds/mountain_layer.gd")

## Reference viewport used to arrange the background in the 2D editor.
@export var editor_preview_size := Vector2i(1152, 648):
	set(value):
		editor_preview_size = value
		if Engine.is_editor_hint() and is_node_ready():
			_layout_layers()

@onready var layers: Node2D = $Layers

func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
	else:
		get_viewport().size_changed.connect(_layout_layers)
	_layout_layers()
	if not Engine.is_editor_hint():
		_update_scroll()

func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		_update_scroll()

func _layout_layers() -> void:
	var viewport_size := Vector2(editor_preview_size).max(Vector2.ONE) if Engine.is_editor_hint() else get_viewport().get_visible_rect().size
	for layer_node in layers.get_children():
		var parallax := layer_node as MountainLayer
		if parallax != null:
			parallax.layout(viewport_size)

func _update_scroll() -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var scroll_x := -camera.get_screen_center_position().x * camera.zoom.x
	for layer_node in layers.get_children():
		var parallax := layer_node as MountainLayer
		if parallax != null:
			parallax.screen_offset = Vector2(scroll_x, 0.0)
