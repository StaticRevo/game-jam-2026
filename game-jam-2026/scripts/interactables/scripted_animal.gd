class_name ScriptedAnimal
extends ChainLink
## A bird or squirrel that runs or flies along fixed points when frightened.
## No AI: it just follows the waypoints you set (offsets from its start position).

@export var waypoints: Array[Vector2] = [Vector2(64, -32)]
@export var time_per_point: float = 0.3
## Hide at the end (a bird flying off-screen).
@export var disappear_at_end: bool = false
## Animation to play while moving, if there's an AnimatedSprite2D child.
@export var move_animation: StringName = &"move"


func _reaction_steps() -> Array:
	var sprite := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(move_animation):
		sprite.play(move_animation)
	var start := position
	var previous := start
	var steps := []
	for offset in waypoints:
		var point := start + offset
		var track := Sequence.track(self, ^"position", point, time_per_point, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		track["from"] = previous
		steps.append(Sequence.step(time_per_point, [track], _face.bind(point.x < previous.x)))
		previous = point
	steps.append(Sequence.step(0.0, [], _finish_anim.bind(sprite)))
	return steps

func _finish_anim(sprite: AnimatedSprite2D) -> void:
	if sprite != null:
		sprite.stop()
	if disappear_at_end:
		hide()
		set_solid(false)

func _face(left: bool) -> void:
	for child in get_children():
		if child is Sprite2D or child is AnimatedSprite2D:
			child.flip_h = left
