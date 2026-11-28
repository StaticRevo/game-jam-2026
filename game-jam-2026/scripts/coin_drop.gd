extends Node2D

const COIN = preload("res://assets/sprites/coin.png")
var amount := 0
var age := 0.0

func _ready() -> void:
	hide()
	z_index = 4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func rewind_properties() -> Array:
	return [&"amount", &"age"]

func release(enemy: Node2D) -> void:
	global_position = enemy.global_position
	amount = randi_range(1, 5)
	age = 0
	show()
	queue_redraw()

func _physics_process(delta: float) -> void:
	if not visible or RewindManager.blocks_contacts(self):
		return
	age += delta
	queue_redraw()
	if age < 0.4:
		return
	var level := get_parent()
	var actor: CharacterBody2D = level.get("active")
	if actor.is_alive() and actor.global_position.distance_to(global_position + Vector2.UP * 10) <= 27:
		level.get("human").coins += amount
		amount = 0
		hide()

func _draw() -> void:
	for i in amount:
		var spread := i - (amount - 1) * 0.5
		var t := minf(1, age / 0.4)
		var bounce := sin(PI * t) * 13 + sin(age * 4 + i) * 1.5
		var pos := Vector2(spread * 6 * t - 8, -17 - bounce)
		draw_texture_rect_region(COIN, Rect2(pos.round(), Vector2(16,16)), Rect2(0,0,16,16))
