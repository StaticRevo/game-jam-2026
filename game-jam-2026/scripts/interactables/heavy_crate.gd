extends CharacterBody2D

func push(pusher: CharacterBody2D, motion: Vector2) -> void:
	if pusher.is_in_group(&"human"):
		move_and_collide(motion)

func rewind_properties() -> Array:
	return []
