extends CharacterBody2D
## DEBUG ONLY stand-in for Developer 1's characters, so puzzles can be tested
## before the real human and Ginger are merged. Delete once they land.

@export var speed: float = 140.0
@export var jump_velocity: float = -330.0
@export var is_active: bool = false

var _grounded := false
var _gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")


func _physics_process(delta: float) -> void:
	if not _grounded:
		velocity.y += _gravity * delta
	if is_active:
		velocity.x = Input.get_axis(&"move_left", &"move_right") * speed
		if Input.is_action_just_pressed(&"jump") and _grounded:
			velocity.y = jump_velocity
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed)
	move_and_slide()
	_grounded = is_on_floor()

func rewind_properties() -> Array:
	return [&"is_active", &"_grounded"]
