class_name NoisyObjectNudge
extends StoryNudge
## StoryNudge for something Ginger knocks over loudly but the human moves
## quietly (the vase). Ginger: it tips over and smashes. Human: it slides
## aside. Rewind-safe.

@export var slide_offset: Vector2 = Vector2(-20, 0)
@export var shard_color: Color = Color(0.4, 0.55, 0.8)


func _reaction_steps() -> Array:
	var steps := super()  # sets `actor` and applies the choice
	steps.append(Sequence.step(0.0, [], _hide_info))
	if StoryState.last_actor == &"ginger":
		steps.append(Sequence.step(0.25, [track_from(self, ^"rotation", rotation, rotation + deg_to_rad(90), 0.25, Tween.TRANS_QUAD, Tween.EASE_IN)]))
		steps.append(Sequence.step(0.0, [], _smash))
	else:
		steps.append(Sequence.step(0.6, [track_from(self, ^"position", position, position + slide_offset, 0.6, Tween.TRANS_SINE)]))
	return steps


func _hide_info() -> void:
	var info := get_node_or_null("Info")
	if info: info.hide()


func _smash() -> void:
	StoryFX.shards(self, shard_color, 8)
	StoryFX.shake(self)
	hide()
