class_name FallingObject
extends ChainLink
## Falls, tips over or rolls when triggered.
## Flowerpots, brooms, weights, branches, rolling rocks.
## Tip: for a tipping broom, put the node's origin at its base.

@export var fall_offset: Vector2 = Vector2(0, 64)
@export var fall_rotation_degrees: float = 0.0
@export var fall_time: float = 0.45
## Breakable: squash and disappear on landing.
@export var break_on_land: bool = false


func _reaction_steps() -> Array:
	var tracks := [Sequence.track(self, ^"position", position + fall_offset, fall_time, Tween.TRANS_QUAD)]
	if fall_rotation_degrees != 0.0:
		tracks.append(Sequence.track(self, ^"rotation_degrees", rotation_degrees + fall_rotation_degrees, fall_time))
	var steps := [Sequence.step(fall_time, tracks)]
	if break_on_land:
		steps.append(Sequence.step(0.15, [
			Sequence.track(self, ^"scale", Vector2(1.4, 0.3), 0.08),
			Sequence.track(self, ^"modulate:a", 0.0, 0.15),
		], Callable(), _break_apart))
	return steps

func _break_apart() -> void:
	set_solid(false)
	hide()
