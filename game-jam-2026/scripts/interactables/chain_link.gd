class_name ChainLink
extends Node2D
## One step in a chain reaction.
## Call trigger() to run it: it plays its reaction, emits `finished`,
## then triggers every node listed in `next_links`.
## Wire chains in the Inspector: drag the next objects into Next Links.

signal triggered
signal finished

## The links to trigger after this one has finished reacting.
@export var next_links: Array[NodePath] = []
## Wait this long (seconds) before reacting. Good for comic timing.
@export var delay_before: float = 0.0
## If true, this link can only ever fire once (prevents repeated triggers).
@export var one_shot: bool = true
## Optional: play this animation on a child AnimationPlayer as the reaction.
@export var animation_name: StringName = &""

var has_fired: bool = false


func trigger() -> void:
	if one_shot and has_fired:
		return
	has_fired = true
	triggered.emit()
	if delay_before > 0.0:
		await get_tree().create_timer(delay_before).timeout
	await _react()
	finished.emit()
	for path in next_links:
		var link := get_node_or_null(path)
		if link != null and link.has_method("trigger"):
			link.trigger()
		else:
			push_warning("%s: next link '%s' was not found or cannot be triggered" % [name, path])


## Override this in each object type. It may use await.
func _react() -> void:
	var player := get_node_or_null("AnimationPlayer") as AnimationPlayer
	if player != null and animation_name != &"" and player.has_animation(animation_name):
		player.play(animation_name)
		await player.animation_finished


## Turns the solid collision of this object on or off
## (only shapes that belong to a physics body, never interaction zones).
func set_solid(enabled: bool) -> void:
	for shape in find_children("*", "CollisionShape2D", true, false):
		if shape.get_parent() is PhysicsBody2D:
			shape.set_deferred("disabled", not enabled)
	for poly in find_children("*", "CollisionPolygon2D", true, false):
		if poly.get_parent() is PhysicsBody2D:
			poly.set_deferred("disabled", not enabled)
