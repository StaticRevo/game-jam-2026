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


func _react() -> void:
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "position", position + fall_offset, fall_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if fall_rotation_degrees != 0.0:
		tween.tween_property(self, "rotation_degrees", rotation_degrees + fall_rotation_degrees, fall_time)
	await tween.finished
	if break_on_land:
		var smash := create_tween()
		smash.tween_property(self, "scale", Vector2(1.4, 0.3), 0.08)
		smash.tween_property(self, "modulate:a", 0.0, 0.15)
		await smash.finished
		set_solid(false)
		visible = false
