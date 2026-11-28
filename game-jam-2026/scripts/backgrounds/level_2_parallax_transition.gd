@tool
extends "res://scripts/backgrounds/parallax_transition.gd"

## These sheets share the same strip coordinates across all three routes.
@export var forest_sheet: Texture2D
@export var ending_sheet: Texture2D
## Right edge of the level in world pixels. The large tree is cut off at this edge.
@export var right_boundary := 1930.0
## Starting and ending distances are authored for a 1152px viewport at zoom 2.
@export var reference_half_width := 288.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1110
	for backdrop in [opening, destination]:
		backdrop.transition_driven = true
		backdrop.set_process(false)
		for layer_name in ["GroundTrim", "SwampTrees", "Undergrowth"]:
			backdrop.composite.get_node(layer_name).hide()
	destination.composite.get_node("EndingTree").world_anchor = Vector2(right_boundary, 422.0)
	_apply_sheet(opening, forest_sheet)
	_apply_sheet(destination, ending_sheet)
	update_backgrounds()

func _apply_sheet(backdrop: CanvasLayer, sheet: Texture2D) -> void:
	if sheet == null:
		return
	for scenery in backdrop.composite.get_children():
		var tile := scenery.get_node("Tile") as Sprite2D
		var mirror := scenery.get_node("Mirror") as Sprite2D
		var atlas := tile.texture.duplicate() as AtlasTexture
		atlas.atlas = sheet
		tile.texture = atlas
		mirror.texture = atlas

func _blend(center: Vector2, zoom: Vector2, viewport_size: Vector2, editor_mode: bool) -> void:
	var half_width := viewport_size.x / (2.0 * zoom.x)
	var amount := blend_at(center.x + maxf(0.0, half_width - reference_half_width))
	opening.present(center, zoom, viewport_size, 1.0 if amount < 1.0 else 0.0, editor_mode)
	destination.present(center, zoom, viewport_size, amount, editor_mode)
