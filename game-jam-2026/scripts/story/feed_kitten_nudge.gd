class_name FeedKittenNudge
extends StoryNudge
## StoryNudge for the hungry kitten: hearts and a happy hop, then it trots
## off (it "follows you" to the next level).

@export var leave_offset: Vector2 = Vector2(140, 0)
@export var leave_time: float = 1.4


func _react() -> void:
	super()
	StoryFX.hearts(self)
	await StoryFX.hop(self).finished
	var info := get_node_or_null("Info")
	if info: info.hide()
	var body := get_node_or_null("Body") as Node2D
	if body and leave_offset.x != 0.0:
		body.scale.x = signf(leave_offset.x)
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "position", position + leave_offset, leave_time)
	t.tween_property(self, "modulate:a", 0.0, 0.5).set_delay(leave_time - 0.5)
	await t.finished
	hide()
