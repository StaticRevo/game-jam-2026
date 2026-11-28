@tool
extends Node2D

## Optional width override starting at TransitionStart. Zero uses TransitionEnd.
@export_range(0.0, 1800.0, 1.0) var transition_width := 0.0
@export var editor_preview_camera_x := 288.0

var _editor_key: Array

@onready var opening = $Opening
@onready var destination = $Destination
@onready var transition_start: Marker2D = $TransitionStart
@onready var transition_end: Marker2D = $TransitionEnd

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = 1110
	opening.transition_driven = true
	destination.transition_driven = true
	opening.set_process(false)
	destination.set_process(false)
	# Level 1 places the cottage and near pines directly on its terrain.
	opening.composite.get_node("BrokenHouse").hide()
	opening.composite.get_node("Pines").hide()
	destination.composite.get_node("Pines").hide()
	opening.composite.get_node("GroundTrim").hide()
	if not Engine.is_editor_hint():
		update_backgrounds()

func _process(_delta: float) -> void:
	update_backgrounds()

func update_backgrounds() -> void:
	if Engine.is_editor_hint():
		var key := [editor_preview_camera_x, transition_width, transition_start.global_position, transition_end.global_position, opening.editor_layout_key(), destination.editor_layout_key()]
		if key == _editor_key:
			return
		_editor_key = key
		_blend(Vector2(editor_preview_camera_x, opening.editor_camera_center.y), opening.editor_camera_zoom, Vector2(opening.editor_preview_size), true)
		return
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		_blend(camera.get_screen_center_position(), camera.zoom, get_viewport().get_visible_rect().size, false)

func blend_at(camera_x: float) -> float:
	var first := transition_start.global_position.x
	var last := transition_end.global_position.x
	if transition_width > 0.0:
		last = first + transition_width
	var progress := clampf((camera_x - first) / maxf(1.0, last - first), 0.0, 1.0)
	return smoothstep(0.0, 1.0, progress)

func _blend(center: Vector2, zoom: Vector2, viewport_size: Vector2, editor_mode: bool) -> void:
	var amount := blend_at(center.x)
	# Lay the destination over a fully opaque opening to avoid dimming the sky.
	opening.present(center, zoom, viewport_size, 1.0 if amount < 1.0 else 0.0, editor_mode)
	destination.present(center, zoom, viewport_size, amount, editor_mode)
