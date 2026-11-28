extends Node2D
## The bottle, aura and floating text are drawn from the same rewindable playhead
## that commits the item transaction.

const Consumable = preload("res://scripts/items/consumable_data.gd")
const Rewind = preload("res://scripts/rewind/rewind_manager.gd")
const SIP_SOUND = preload("res://assets/sounds/power_up.wav")
const FONT = preload("res://assets/fonts/PixelOperator8-Bold.ttf")

@onready var actor = get_parent()
var _sound := AudioStreamPlayer2D.new()

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sound.stream = SIP_SOUND
	_sound.volume_db = -15.0
	add_child(_sound)

func show_effect() -> void:
	_sound.play()

func _process(_delta: float) -> void:
	if Rewind.blocks_events(self) and _sound.playing:
		_sound.stop()
	queue_redraw()

func _draw() -> void:
	if not actor.is_alive():
		return
	var sprite: AnimatedSprite2D = actor.sprite
	if not is_instance_valid(sprite):
		return
	var side := -1.0 if sprite.flip_h else 1.0
	if actor.is_using_consumable():
		var data: Consumable = actor.consuming_item
		var lift: float = actor.drink_lift()
		var at := sprite.position + Vector2(side * lerpf(7.0, 10.0, lift), lerpf(2.0, -9.0, lift))
		draw_set_transform(at.round(), side * lerpf(-0.15, -0.85, lift))
		draw_texture_rect(data.texture, Rect2(-5, -5, 10, 10), false)
		draw_set_transform(Vector2.ZERO)

	var foot := sprite.position + Vector2(0, 14)
	if actor.shield_potion_time > 0.0:
		var center := sprite.position + Vector2(0, -2)
		draw_arc(center, 19, 0.15, 1.35, 12, Color(0.72, 0.63, 0.95, 0.58), 1.0)
		draw_arc(center, 19, 3.30, 4.48, 12, Color(0.72, 0.63, 0.95, 0.58), 1.0)
	if actor.speed_potion_time > 0.0 and absf(actor.velocity.x) > 15.0:
		var trail_direction := signf(actor.velocity.x)
		for i in 2:
			var offset := Vector2(-trail_direction * (10 + i * 3), -2 - i * 3)
			draw_line(foot + offset, foot + offset - Vector2(trail_direction * 5.0, 0), Color(1.0, 0.78, 0.40, 0.48), 1.0)

	if actor.potion_feedback_left <= 0.0:
		return
	var age: float = 1.0 - actor.potion_feedback_left
	var tint: Color = actor.potion_feedback_color
	tint.a = clampf(actor.potion_feedback_left * 2.5, 0.0, 1.0)
	for i in 4:
		var point := sprite.position + Vector2.from_angle(TAU * i / 4.0 + 0.5) * (9.0 + age * 12.0)
		draw_rect(Rect2(point.round(), Vector2(2, 2)), Color(tint, tint.a * 0.65))
	var text: String = actor.potion_feedback_text
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var origin := Vector2(-width * 0.5, sprite.position.y - 24.0 - age * 9.0).round()
	draw_string_outline(FONT, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 2, Color(0.06, 0.07, 0.10, tint.a))
	draw_string(FONT, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, tint)
