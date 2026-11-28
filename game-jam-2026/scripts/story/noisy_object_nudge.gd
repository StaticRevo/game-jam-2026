class_name NoisyObjectNudge
extends StoryNudge
## StoryNudge for something Ginger knocks over loudly but the human moves
## quietly (the vase). Ginger: it tips over and smashes. Human: it slides aside.

@export var slide_offset: Vector2 = Vector2(-20, 0)
@export var shard_color: Color = Color(0.4, 0.55, 0.8)


func _react() -> void:
	super()
	var info := get_node_or_null("Info")
	if info: info.hide()
	if StoryState.last_actor == &"ginger":
		var t := create_tween()
		t.tween_property(self, "rotation", deg_to_rad(90), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await t.finished
		StoryFX.shards(self, shard_color, 8)
		StoryFX.shake(self)
		hide()
	else:
		var t := create_tween()
		t.tween_property(self, "position", position + slide_offset, 0.6).set_trans(Tween.TRANS_SINE)
		await t.finished
