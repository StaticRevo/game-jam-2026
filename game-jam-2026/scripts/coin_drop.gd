extends Area2D

const COIN = preload("res://assets/sprites/coin.png")
const CHIME = preload("res://assets/sounds/coin.wav")
@export var amount := 0
var age := 0.0
var sparkle := 0.0
var sound := AudioStreamPlayer2D.new()

func _ready() -> void:
	collision_layer = 0
	collision_mask = 3
	monitoring = true
	monitorable = false
	var shape := CircleShape2D.new()
	shape.radius = 19.0
	var pickup := CollisionShape2D.new()
	pickup.shape = shape
	pickup.position.y = -9
	add_child(pickup)
	sound.stream = CHIME
	sound.volume_db = -10
	add_child(sound)
	visible = amount > 0
	z_index = 4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func rewind_properties() -> Array:
	return [&"amount", &"age", &"sparkle"]

func capture_rewind_state() -> bool:
	return visible

func restore_rewind_state(_was_visible: bool) -> void:
	sound.stop()
	queue_redraw()

func release(enemy: Node2D) -> void:
	global_position = enemy.global_position
	amount = randi_range(1, 5)
	age = 0
	sparkle = 0
	show()
	queue_redraw()

func can_interact(actor: Node) -> bool:
	return amount > 0 and actor.is_in_group(&"playable_character") and actor.is_alive()

func prompt_label() -> String:
	return "Collect coin"

func interact(actor: Node) -> void:
	if not can_interact(actor) or RewindManager.blocks_contacts(self):
		return
	var wallet = get_parent().get("human")
	if not is_instance_valid(wallet):
		return
	var collected := amount
	amount = 0
	wallet.coins += collected
	sparkle = 0.15
	sound.play()
	queue_redraw()

func _physics_process(delta: float) -> void:
	if not visible or RewindManager.blocks_contacts(self):
		return
	age += delta
	if amount > 0:
		for body in get_overlapping_bodies():
			if can_interact(body):
				interact(body)
				break
	else:
		sparkle = maxf(0.0, sparkle - delta)
		visible = sparkle > 0
	queue_redraw()

func _draw() -> void:
	if sparkle > 0:
		var progress := 1.0 - sparkle / 0.15
		for side in [-1, 1]:
			var point := Vector2(side * (3 + 4 * progress), -10 - 5 * progress)
			draw_rect(Rect2(point.round(), Vector2(2, 2)), Color(1, 0.88, 0.45, 1 - progress))
		return
	var frame := int(age * 8) % (COIN.get_width() / 16)
	for i in amount:
		var spread := i - (amount - 1) * 0.5
		var pos := Vector2(spread * 5 - 8, -17 - sin(age * 2.5))
		draw_texture_rect_region(COIN, Rect2(pos.round(), Vector2(16,16)), Rect2(frame * 16,0,16,16))
