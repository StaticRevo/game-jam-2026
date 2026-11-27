extends CharacterBody2D

const BOOST_DURATION: float = 0.65
const BOOST_MULTIPLIER: float = 1.5
const BOOST_STAMINA_COST: float = 25.0

const HeavyCrate = preload("res://scripts/interactables/heavy_crate.gd")

@export var move_speed: float = 130.0
@export var jump_speed: float = 270.0
@export var move_animation: StringName = &"walk"

@export var max_health: float = 100.0
@export var max_stamina: float = 100.0
@export var jump_stamina_cost: float = 22.0
@export var stamina_recovery: float = 24.0

var is_active: bool = false
var boost_time_remaining: float = 0.0

@onready var health: float = max_health
@onready var stamina: float = max_stamina
@onready var interaction_area: Area2D = $InteractionArea
@onready var sprite_rest_position: Vector2 = $AnimatedSprite2D.position

var inventory: Array[String] = []
var interaction_tween: Tween

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	for peer in get_tree().get_nodes_in_group(&"playable_character"):
		if peer is PhysicsBody2D and peer != self:
			add_collision_exception_with(peer)
			peer.add_collision_exception_with(self)

func _physics_process(delta: float) -> void:
	if not is_active:
		boost_time_remaining = 0.0
		velocity.x = 0.0
		_cancel_interaction_animation()
		if sprite.animation != &"idle":
			sprite.play(&"idle")
		return

	boost_time_remaining = maxf(0.0, boost_time_remaining - delta)
	if Input.is_action_just_pressed("speed_boost") and boost_time_remaining == 0.0 and stamina >= BOOST_STAMINA_COST:
		stamina -= BOOST_STAMINA_COST
		boost_time_remaining = BOOST_DURATION

	var direction := Input.get_axis("move_left", "move_right")
	if is_on_floor():
		if Input.is_action_just_pressed("jump") and stamina >= jump_stamina_cost:
			stamina -= jump_stamina_cost
			velocity.y = -jump_speed
		elif boost_time_remaining == 0.0:
			stamina = minf(max_stamina, stamina + stamina_recovery * delta)

	var speed := move_speed * BOOST_MULTIPLIER if boost_time_remaining > 0.0 else move_speed
	velocity.x = direction * speed
	velocity += get_gravity() * delta
	move_and_slide()

	if direction != 0.0 and is_on_floor() and is_in_group(&"human"):
		for index in get_slide_collision_count():
			var collision := get_slide_collision(index)
			var crate := collision.get_collider() as HeavyCrate
			if crate != null and collision.get_normal().x * direction < -0.7:
				crate.push(self, Vector2(direction * move_speed * 0.5 * delta, 0.0))
				break

	if direction != 0.0:
		sprite.flip_h = direction < 0.0
	var animation := &"idle"
	if not is_on_floor():
		var airborne_animation := &"jump" if velocity.y < 0.0 else &"fall"
		if sprite.sprite_frames.has_animation(airborne_animation):
			animation = airborne_animation
	elif direction != 0.0:
		animation = move_animation
	if sprite.animation != animation:
		sprite.play(animation)

func get_interaction_target() -> Area2D:
	if not is_active:
		return null

	var nearest: Area2D
	var nearest_distance := INF
	for target in interaction_area.get_overlapping_areas():
		if not target.is_in_group(&"interactable") or not target.has_method(&"interact"):
			continue
		if target.has_method(&"can_interact") and not target.can_interact(self):
			continue
		var distance := interaction_area.global_position.distance_squared_to(target.global_position)
		if distance < nearest_distance:
			nearest = target
			nearest_distance = distance
	return nearest

func interact() -> void:
	var target := get_interaction_target()
	if target == null:
		return

	var toward_target := signf(target.global_position.x - global_position.x)
	if toward_target != 0.0:
		sprite.flip_h = toward_target < 0.0
	_cancel_interaction_animation()
	var facing := -1.0 if sprite.flip_h else 1.0
	var reach := Vector2(facing * 4.0, -2.0)
	if is_in_group(&"ginger"):
		reach = Vector2(facing * 5.0, 2.0)
	interaction_tween = create_tween().set_trans(Tween.TRANS_SINE)
	interaction_tween.tween_property(sprite, "position", sprite_rest_position + reach, 0.09)
	interaction_tween.tween_property(sprite, "position", sprite_rest_position, 0.13)
	target.interact(self)

func _cancel_interaction_animation() -> void:
	if interaction_tween != null and interaction_tween.is_running():
		interaction_tween.kill()
		sprite.position = sprite_rest_position

func change_health(amount: float) -> void:
	health = clampf(health + amount, 0.0, max_health)

func add_inventory_item(item_name: String) -> void:
	if is_in_group(&"human") and not item_name.is_empty():
		inventory.append(item_name)
