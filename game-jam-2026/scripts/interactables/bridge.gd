class_name Bridge
extends ChainLink
## Lowers (rotates) into place when triggered.
## Put the node origin on the hinge, the plank pointing right,
## then rotate the node to its raised angle in the editor.

@export var lowered_rotation_degrees: float = 0.0
@export var lower_time: float = 0.8


func _reaction_steps() -> Array:
	return [Sequence.step(lower_time, [
		Sequence.track(self, ^"rotation_degrees", lowered_rotation_degrees, lower_time, Tween.TRANS_BOUNCE, Tween.EASE_OUT),
	])]
