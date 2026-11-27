class_name Gate
extends ChainLink
## Slides open when triggered (garden gate, road obstacle).
## Give it a StaticBody2D child so it blocks the path while closed.

@export var open_offset: Vector2 = Vector2(0, -96)
@export var open_time: float = 0.6


func _react() -> void:
	var tween := create_tween()
	tween.tween_property(self, "position", position + open_offset, open_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished
	set_solid(false)
