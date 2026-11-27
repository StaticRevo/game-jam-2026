class_name PressurePlate
extends "res://scripts/interactables/chain_link.gd"
## Triggers when something heavy enough lands on it.
## Needs an Area2D child called "Detector" (with a CollisionShape2D).
## Optional child "Plate" (the visual) sinks a little when pressed.

## Bodies in any of these groups press the plate.
@export var pressed_by_groups: Array[StringName] = [&"pushable", &"human"]
@export var sink_distance: float = 4.0


func _ready() -> void:
	var detector := get_node_or_null("Detector") as Area2D
	if detector == null:
		push_warning("%s: PressurePlate needs an Area2D child called Detector" % name)
		return
	detector.set_collision_mask_value(1, true)
	detector.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	for group in pressed_by_groups:
		if body.is_in_group(group):
			trigger()
			return


func _react() -> void:
	var plate := get_node_or_null("Plate") as Node2D
	if plate == null:
		return
	var tween := create_tween()
	tween.tween_property(plate, "position:y", plate.position.y + sink_distance, 0.1)
	await tween.finished
