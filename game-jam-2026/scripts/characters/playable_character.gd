extends CharacterBody2D

signal died(character: CharacterBody2D)
signal coins_changed(balance: int)

const BOOST_DURATION: float = 0.65
const BOOST_MULTIPLIER: float = 1.5
const BOOST_STAMINA_COST: float = 25.0

const Consumable = preload("res://scripts/items/consumable_data.gd")
const PotionPresentation = preload("res://scripts/characters/potion_presentation.gd")
const SIP_AT := 0.27
const DRINK_LENGTH := 0.54

const HeavyCrate = preload("res://scripts/interactables/heavy_crate.gd")
const Settings = preload("res://ui/player_settings.gd")

@export var allow_arrow_keys := false
@export var move_speed: float = 130.0
@export var jump_speed: float = 270.0
@export var move_animation: StringName = &"walk"

@export var max_health: float = 100.0
@export var max_stamina: float = 100.0
@export var jump_stamina_cost: float = 22.0
@export var stamina_recovery: float = 24.0

var campaign_combat_scale := 1.0
var is_active: bool = false
var death_floor_y := INF
var _dead := false
var _death_pose_tween: Tween
var boost_time_remaining: float = 0.0

@onready var health: float = max_health
@onready var stamina: float = max_stamina
@onready var interaction_area: Area2D = $InteractionArea
@onready var sprite_rest_position: Vector2 = $AnimatedSprite2D.position

var coins := 0:
	set(value):
		if coins != value:
			coins = value
			coins_changed.emit(coins)
var speed_potion_time := 0.0
var shield_potion_time := 0.0
var consuming_item: Consumable
var consume_elapsed := 0.0
var _sip_committed := false
var potion_feedback_text := ""
var potion_feedback_color := Color.WHITE
var potion_feedback_left := 0.0
var _potion_visual: Node2D

var inventory: Array[String] = []
var inventory_data: Dictionary = {}
var selected_inventory_slot := 0
const Sequence = preload("res://scripts/rewind/rewind_sequence.gd")
const Rewind = preload("res://scripts/rewind/rewind_manager.gd")

var interaction_motion := Sequence.new()
var grounded := false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var combat = $Combat
@onready var _settings := Settings.for_tree(get_tree()) as Settings

func _ready() -> void:
	if is_in_group(&"human"):
		_potion_visual = PotionPresentation.new()
		add_child(_potion_visual)
	for peer in get_tree().get_nodes_in_group(&"playable_character"):
		if peer is PhysicsBody2D and peer != self:
			add_collision_exception_with(peer)
			peer.add_collision_exception_with(self)

func rewind_properties() -> Array:
	return [&"is_active", &"boost_time_remaining", &"health", &"stamina", &"inventory", &"inventory_data", &"coins", &"speed_potion_time", &"shield_potion_time", &"consuming_item", &"consume_elapsed", &"_sip_committed", &"potion_feedback_text", &"potion_feedback_color", &"potion_feedback_left", &"selected_inventory_slot", &"grounded"]

func capture_rewind_state() -> Array:
	return interaction_motion.capture()

func restore_rewind_state(state: Array) -> void:
	interaction_motion.restore(state)

func _physics_process(delta: float) -> void:
	advance_movement(delta)

func movement_axis() -> float:
	if is_using_consumable():
		return 0.0
	var axis := Input.get_axis("move_left", "move_right")
	if allow_arrow_keys and is_zero_approx(axis):
		return Input.get_axis("ui_left", "ui_right")
	return axis

func update_facing(movement_direction: float, pushing := false) -> void:
	if not is_active:
		return
	var facing := movement_direction
	if _settings.face_mouse and not pushing:
		var mouse_offset := get_global_mouse_position().x - global_position.x
		facing = signf(mouse_offset) if absf(mouse_offset) > 2.0 else 0.0
	if not is_zero_approx(facing):
		sprite.flip_h = facing < 0.0

func advance_movement(delta: float, pushing_crate: bool = false) -> void:
	if _dead:
		return

	speed_potion_time = maxf(0, speed_potion_time - delta)
	shield_potion_time = maxf(0, shield_potion_time - delta)
	interaction_motion.advance(delta)
	_advance_consumable(delta)
	boost_time_remaining = maxf(0.0, boost_time_remaining - delta)
	var direction := 0.0
	if is_active and not is_using_consumable():
		direction = movement_axis()
		if Input.is_action_just_pressed("speed_boost") and boost_time_remaining == 0.0 and stamina >= BOOST_STAMINA_COST:
			stamina -= BOOST_STAMINA_COST
			boost_time_remaining = BOOST_DURATION
		if grounded and Input.is_action_just_pressed("jump") and stamina >= jump_stamina_cost:
			stamina -= jump_stamina_cost
			velocity.y = -jump_speed
		elif grounded and boost_time_remaining == 0.0:
			stamina = minf(max_stamina, stamina + stamina_recovery * delta)

	var speed := effective_move_speed()
	if direction != 0.0:
		velocity.x = direction * speed
	elif grounded:
		velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
	elif is_active:
		velocity.x = move_toward(velocity.x, 0.0, 650.0 * delta)
	velocity += get_gravity() * delta
	move_and_slide()
	grounded = is_on_floor()
	if global_position.y > death_floor_y:
		die()
		return

	if direction != 0.0 and is_on_floor() and is_in_group(&"human"):
		for index in get_slide_collision_count():
			var collision := get_slide_collision(index)
			var crate := collision.get_collider() as HeavyCrate
			if crate != null and collision.get_normal().x * direction < -0.7:
				crate.push(self, Vector2(direction * move_speed * 0.5 * delta, 0.0))
				pushing_crate = true
				break

	var pushing: bool = pushing_crate and grounded and direction != 0.0 and not combat.is_attacking() and sprite.sprite_frames.has_animation(&"push")
	sprite.skew = direction * 0.16 if pushing else 0.0

	if combat.is_attacking() or is_using_consumable():
		return
	if not interaction_motion.is_running():
		update_facing(direction, pushing)
	var animation := &"idle"
	if not is_on_floor():
		var airborne_animation := &"jump" if velocity.y < 0.0 else &"fall"
		if airborne_animation == &"fall" and sprite.sprite_frames.has_animation(&"fall_start"):
			if sprite.animation == &"jump" or (sprite.animation == &"fall_start" and sprite.is_playing()):
				airborne_animation = &"fall_start"
		if sprite.sprite_frames.has_animation(airborne_animation):
			animation = airborne_animation
	elif pushing:
		animation = &"push"
	elif absf(get_real_velocity().x) > 2.0:
		animation = &"run" if speed > move_speed and sprite.sprite_frames.has_animation(&"run") else move_animation
	var moving := is_on_floor() and animation != &"idle"
	var reference_speed := speed if animation == &"run" and move_animation != &"run" else move_speed
	var cadence := clampf(absf(get_real_velocity().x) / maxf(reference_speed, 1.0), 0.45, 2.0) if moving and not pushing else 1.0
	if sprite.animation != animation or (moving and not is_equal_approx(sprite.get_playing_speed(), cadence)):
		sprite.play(animation, cadence)

func equip_weapon(pickup: Area2D) -> bool:
	return combat.equip(pickup)

func get_interaction_target() -> Area2D:
	if _dead or not is_active or combat.is_attacking() or is_using_consumable() or Rewind.blocks_contacts(self):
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
	var recovery := Sequence.track(sprite, ^"position", sprite_rest_position, 0.13, Tween.TRANS_SINE)
	recovery["from"] = sprite_rest_position + reach
	interaction_motion.start([
		Sequence.step(0.09, [Sequence.track(sprite, ^"position", sprite_rest_position + reach, 0.09, Tween.TRANS_SINE)]),
		Sequence.step(0.13, [recovery]),
	])
	target.interact(self)

func _cancel_interaction_animation() -> void:
	if interaction_motion.is_running():
		interaction_motion.start([])
		sprite.position = sprite_rest_position

func is_alive() -> bool:
	return not _dead

func change_health(amount: float) -> void:
	if _dead or (amount < 0 and shield_potion_time > 0):
		return
	health = clampf(health + amount, 0.0, max_health)
	if health == 0.0:
		die()

func die() -> void:
	if _dead:
		return
	_dead = true
	health = 0.0
	is_active = false
	velocity = Vector2.ZERO
	boost_time_remaining = 0.0
	collision_layer = 0
	collision_mask = 0
	interaction_area.set_deferred("monitoring", false)
	combat.cancel_attack()
	_finish_consumable()
	_cancel_interaction_animation()
	sprite.skew = 0.0
	if sprite.sprite_frames.has_animation(&"death"):
		sprite.play(&"death")
	elif is_in_group(&"human"):
		sprite.animation = &"jump"
		sprite.set_frame_and_progress(0, 0.0)
		sprite.pause()
		var side := -1.0 if sprite.flip_h else 1.0
		_death_pose_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_death_pose_tween.tween_property(sprite, "rotation", side * PI / 2.0, 0.20)
		_death_pose_tween.tween_property(sprite, "position", sprite_rest_position + Vector2(-side * 5.0, 10.0), 0.20)
		_death_pose_tween.tween_property(sprite, "modulate", Color(0.65, 0.69, 0.74, 0.9), 0.20)
	else:
		sprite.pause()
		sprite.rotation = -PI / 2.0 if sprite.flip_h else PI / 2.0
		sprite.position = Vector2(0, -4)
		sprite.modulate = Color(0.58, 0.62, 0.68, 0.82)
	var manager := Rewind.find_in(self)
	if manager != null:
		manager.lock_for_attempt()
	died.emit(self)

func respawn_at(checkpoint_position: Vector2, layers: Vector2i) -> void:
	if _death_pose_tween != null:
		_death_pose_tween.kill()
		_death_pose_tween = null
	_dead = false
	global_position = checkpoint_position
	velocity = Vector2.ZERO
	grounded = false
	health = max_health
	stamina = max_stamina
	boost_time_remaining = 0.0
	collision_layer = layers.x
	collision_mask = layers.y
	interaction_area.monitoring = true
	combat.cancel_attack()
	_cancel_interaction_animation()
	sprite.position = sprite_rest_position
	sprite.rotation = 0.0
	sprite.skew = 0.0
	sprite.modulate = Color.WHITE
	sprite.play(&"idle")

func _item_quantities() -> Dictionary:
	var quantities := {}
	for item in inventory:
		quantities[item] = int(quantities.get(item, 0)) + 1
	return quantities

func backpack_slots_used() -> int:
	var quantities := _item_quantities()
	var slots: int = combat.carried_weapons.size()
	for item in quantities:
		var profile: Resource = inventory_data.get(item)
		var stack_limit: int = profile.max_stack if profile != null else 99
		slots += ceili(float(quantities[item]) / stack_limit)
	return slots

func add_inventory_item(item_name: String, data: Resource = null) -> bool:
	if _dead or not is_in_group(&"human") or item_name.is_empty():
		return false
	var key := String(data.item_id) if data != null and data.item_id != &"" else item_name
	var limit: int = data.max_stack if data != null else 99
	if backpack_slots_used() >= 8 and inventory.count(key) % limit == 0:
		return false
	inventory.append(key)
	if data != null:
		inventory_data[key] = data
	return true

func remove_inventory_item(item_name: String) -> bool:
	var index := inventory.find(item_name)
	if _dead or not is_in_group(&"human") or index < 0:
		return false
	inventory.remove_at(index)
	combat.reconcile_inventory_selection()
	return true

func buy_consumable(data: Resource) -> String:
	if _dead or not is_in_group(&"human") or Rewind.blocks_events(self):
		return "Purchase unavailable"
	if coins < data.price:
		return "Not enough coins"
	if not add_inventory_item(data.item_label(), data):
		return "Inventory full"
	coins -= data.price
	return ""

func effective_move_speed() -> float:
	var boost := BOOST_MULTIPLIER if boost_time_remaining > 0.0 else 1.0
	var potion := Consumable.SPEED_MULTIPLIER if speed_potion_time > 0.0 else 1.0
	return move_speed * maxf(boost, potion)

func is_using_consumable() -> bool:
	return consuming_item != null

func drink_lift() -> float:
	return smoothstep(0.0, SIP_AT, consume_elapsed) * (1.0 - smoothstep(SIP_AT + 0.085, DRINK_LENGTH, consume_elapsed))

func use_consumable(data: Consumable) -> Dictionary:
	if _dead or not is_in_group(&"human") or Rewind.blocks_events(self):
		return {"error": "Item unavailable"}
	if is_using_consumable() or combat.is_attacking():
		return {"error": "Finish the current action first"}
	if data == null or not inventory.has(String(data.item_id)):
		return {"error": "None in inventory"}
	var error := data.restriction(self)
	if not error.is_empty():
		return {"error": error}
	_cancel_interaction_animation()
	sprite.play(&"idle")
	sprite.set_frame_and_progress(0, 0.0)
	sprite.pause()
	velocity.x = 0.0
	consuming_item = data
	consume_elapsed = 0.0
	_sip_committed = false
	return {}

func _advance_consumable(delta: float) -> void:
	potion_feedback_left = maxf(0.0, potion_feedback_left - delta)
	if not is_using_consumable():
		return
	consume_elapsed += delta
	var side := -1.0 if sprite.flip_h else 1.0
	var lean := -side * 0.11 * drink_lift()
	var feet := Vector2(0.0, 16.0 * sprite.scale.y)
	sprite.rotation = lean
	sprite.position = sprite_rest_position + feet - feet.rotated(lean)
	if not _sip_committed and consume_elapsed >= SIP_AT:
		_sip_committed = true
		_commit_consumable(consuming_item)
	if consume_elapsed >= DRINK_LENGTH:
		_finish_consumable()

func _commit_consumable(data: Consumable) -> void:
	var error := data.restriction(self)
	var key := String(data.item_id)
	if error.is_empty() and not inventory.has(key):
		error = "None in inventory"
	potion_feedback_left = 1.0
	if not error.is_empty():
		potion_feedback_text = error
		potion_feedback_color = Color("#f2a39b")
		return
	potion_feedback_text = data.apply_to(self)
	remove_inventory_item(key)
	potion_feedback_color = data.effect_color()
	_potion_visual.show_effect()

func _finish_consumable() -> void:
	if is_using_consumable():
		sprite.rotation = 0.0
		sprite.position = sprite_rest_position
		sprite.play(&"idle")
	consuming_item = null
	consume_elapsed = 0.0
	_sip_committed = false
