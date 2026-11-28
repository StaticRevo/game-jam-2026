class_name StoryConditional
extends Node2D
## Shows or hides everything under it depending on the story.
## Use it for helpers (kitten), extra enemies (mice), shortcuts and ending layers.
## Never put something the player NEEDS to finish the level under one of these.

@export var event: String = "kitten_helps"
## true: show when the event happens. false: show when it does NOT happen.
@export var show_if_happens: bool = true
## Ignore the dice and just check the chance (good for ending layers).
@export var use_threshold: bool = false
@export_range(0.0, 1.0, 0.05) var threshold: float = 0.5

signal decided(active: bool)
var active := false


func _ready() -> void:
	# Wait one frame so StoryLevelStart has run first.
	_decide.call_deferred()


func _decide() -> void:
	var yes := StoryState.chance(event) >= threshold if use_threshold else StoryState.happens(event)
	active = yes == show_if_happens
	visible = active
	process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	if not active:
		_disable_collisions(self)
	decided.emit(active)


func _disable_collisions(n: Node) -> void:
	for c in n.get_children():
		if c is CollisionShape2D or c is CollisionPolygon2D:
			c.set_deferred("disabled", true)
		elif c is Area2D:
			c.set_deferred("monitoring", false)
			c.set_deferred("monitorable", false)
		_disable_collisions(c)
