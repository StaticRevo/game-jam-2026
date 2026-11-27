class_name Lever
extends ChainLink
## A lever or a hanging mechanism. Flips a child node called "Handle".
## Add an InteractionZone child (allowed = HUMAN) to let the human pull it,
## or leave it out and trigger it from another link (the broom hitting it).

@export var pulled_rotation_degrees: float = 40.0
@export var pull_time: float = 0.25


func _react() -> void:
	var handle := get_node_or_null("Handle") as Node2D
	if handle == null:
		return
	var tween := create_tween()
	tween.tween_property(handle, "rotation_degrees", pulled_rotation_degrees, pull_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished
