@tool
extends CanvasLayer

const Layer = preload("res://scripts/backgrounds/atlas_parallax_layer.gd")

@export_range(0.0, 1.0, 0.01) var background_opacity := 1.0
## Minimum uniform scale. The artwork fits the full viewport height without stretching its aspect ratio.
@export_range(1, 8) var minimum_pixel_scale := 1
@export_range(1, 1024) var source_height := 268
@export var background_offset := Vector2.ZERO
@export_range(0.0, 1.0, 0.01) var vertical_parallax_strength := 0.0
@export var vertical_reference_y := 366.0
@export var editor_preview_size := Vector2i(1152, 648)
@export var editor_camera_center := Vector2(288, 366)
@export var editor_camera_zoom := Vector2(2, 2)

var transition_driven := false
var _size := Vector2.ZERO
var _last_layout: Array
var _pixel_scale := 1.0
@onready var display: SubViewportContainer = $Display
@onready var render_viewport: SubViewport = $Display/RenderViewport
@onready var composite: Node2D = $Display/RenderViewport/Composite

func _ready() -> void:
	# The presentation also updates while the world is paused for rewind.
	render_viewport.world_2d = World2D.new()
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = 1100
	if not Engine.is_editor_hint():
		var driver := get_parent()
		transition_driven = driver != null and driver.has_method(&"update_backgrounds")
		if transition_driven:
			set_process(false)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		var key := editor_layout_key()
		if key != _last_layout:
			_last_layout = key
			present(editor_camera_center, editor_camera_zoom, Vector2(editor_preview_size), 1.0, true)
	elif not transition_driven:
		var camera := get_viewport().get_camera_2d()
		if camera != null:
			present(camera.get_screen_center_position(), camera.zoom, get_viewport().get_visible_rect().size, 1.0)

func editor_layout_key() -> Array:
	var key := [editor_preview_size, editor_camera_center, editor_camera_zoom, minimum_pixel_scale, source_height, background_offset, background_opacity, vertical_parallax_strength, vertical_reference_y]
	for child in composite.get_children():
		if child is Layer:
			key.append_array([child.repeat_horizontally, child.placement_offset, child.world_anchor, child.use_world_anchor, child.source_pivot, child.scroll_scale])
	return key

func present(center: Vector2, zoom: Vector2, viewport_size: Vector2, blend: float, force_layout := false) -> void:
	var alpha := clampf(blend * background_opacity, 0.0, 1.0)
	display.visible = alpha > 0.0
	render_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if display.visible else SubViewport.UPDATE_DISABLED
	if not display.visible:
		return
	display.modulate.a = alpha
	var layout_changed := viewport_size != _size or force_layout
	if layout_changed:
		_size = viewport_size
		render_viewport.size = Vector2i(viewport_size).max(Vector2i.ONE)
		display.size = viewport_size
		_pixel_scale = maxf(float(minimum_pixel_scale), _size.y / float(source_height))
	for child in composite.get_children():
		var scenery := child as Layer
		if scenery == null:
			continue
		if layout_changed:
			scenery.layout(viewport_size, _pixel_scale, background_offset)
		scenery.place(center, zoom, viewport_size, vertical_reference_y, _pixel_scale, vertical_parallax_strength, background_offset)
