class_name Gate
extends ChainLink
## Slides open when triggered (garden gate, road obstacle).
## Give it a StaticBody2D child so it blocks the path while closed.

@export var open_offset: Vector2 = Vector2(0, -96)
@export var open_time: float = 0.6


func _reaction_steps() -> Array:
	return [Sequence.step(open_time, [
		Sequence.track(self, ^"position", position + open_offset, open_time, Tween.TRANS_BACK, Tween.EASE_OUT),
	], Callable(), set_solid.bind(false))]
