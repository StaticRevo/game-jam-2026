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


func _react() -> void:
	var sprite := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(move_animation):
		sprite.play(move_animation)
	var start := position
	var tween := create_tween()
	var previous := start
	for offset in waypoints:
		var point := start + offset
		var going_left := point.x < previous.x
		tween.tween_callback(_face.bind(going_left))
		tween.tween_property(self, "position", point, time_per_point) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		previous = point
	await tween.finished
	if sprite != null:
		sprite.stop()
	if disappear_at_end:
		visible = false
		set_solid(false)


func _face(left: bool) -> void:
	for child in get_children():
		if child is Sprite2D or child is AnimatedSprite2D:
			child.flip_h = left
