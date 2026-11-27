class_name PushableCrate
extends CharacterBody2D
## A crate, box or log the human can push. Ginger can stand on it but not push it.
## Needs an Area2D child called "PushZone", a bit wider than the crate,
## so it notices a character pressing against either side.

@export var push_speed: float = 70.0
## Characters in these groups can push it.
@export var pushed_by_groups: Array[StringName] = [&"human"]
@export var move_left_action: StringName = &"move_left"
@export var move_right_action: StringName = &"move_right"

const Rewind = preload("res://scripts/rewind/rewind_manager.gd")

var _gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
@onready var _push_zone: Area2D = get_node_or_null("PushZone")


func _ready() -> void:
	add_to_group("pushable")


func _physics_process(delta: float) -> void:
	velocity.y += _gravity * delta
	velocity.x = 0.0
	var pusher := _get_pusher()
	if pusher != null:
		var dir := Input.get_axis(move_left_action, move_right_action)
		var pusher_side := signf(global_position.x - pusher.global_position.x)
		# Only push away from the character, never pull.
		if dir != 0.0 and signf(dir) == pusher_side:
			velocity.x = dir * push_speed
	move_and_slide()


func _get_pusher() -> Node2D:
	if _push_zone == null or Rewind.blocks_contacts(self):
		return null
	for body in _push_zone.get_overlapping_bodies():
		if body == self:
			continue
		if not InteractionZone.is_active_character(body):
			continue
		# Ignore a character standing on top of the crate
		# (its centre is above the crate, not beside it).
		if absf(body.global_position.x - global_position.x) < _half_width():
			continue
		for group in pushed_by_groups:
			if body.is_in_group(group):
				return body
	return null


func _half_width() -> float:
	for child in get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			return child.shape.size.x / 2.0
	return 16.0

func rewind_properties() -> Array:
	return []
