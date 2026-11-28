extends CharacterBody2D
## Ground enemy with a rewindable patrol, telegraphed attack, and damage states.

signal defeated

enum Detection { BOTH, HUMAN, GINGER, DISABLED }

const Rewind = preload("res://scripts/rewind/rewind_manager.gd")
const Vision = preload("res://scripts/enemies/enemy_vision.gd")
const Restart = preload("res://scripts/interactables/level_restart.gd")

@export_group("Patrol")
@export_range(0.0, 400.0) var movement_speed := 36.0
## Maximum patrol distance on either side of the spawn point.
@export_range(0.0, 1024.0) var patrol_distance := 48.0
@export var art_faces_left := false
@export var starts_facing_left := false
@export var play_emerge_on_spawn := true
@export var avoid_ledges := true
@export var movement_animation: StringName = &"move"

@export_group("Detection")
@export var detection: Detection = Detection.BOTH
@export_range(1.0, 512.0) var detection_radius := 72.0
@export var detect_inactive := true
@export_flags_2d_physics var vision_mask := 1
@export_range(0.0, 400.0) var chase_speed := 52.0

@export_group("Combat")
@export_range(1.0, 500.0) var max_health := 30.0
@export_range(0.0, 500.0) var attack_damage := 15.0
@export_range(1.0, 128.0) var attack_range := 20.0
@export_range(1.0, 128.0) var attack_height := 24.0
@export_range(0.0, 10.0) var attack_cooldown := 0.65
@export var attack_animation: StringName = &"attack"
@export_range(0, 32) var hit_frame := 2

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var detection_area: Area2D = $DetectionArea
@onready var health: float = max_health

var _engaged_target: Node2D
var _stride := 0.0
var _spawn_x: float
var _patrol_direction := 1.0
var _state: StringName = &"idle"
var _cooldown := 0.0
var _attack_direction := 1.0
var _attack_spent := false
var _grounded := false
var _restart_pending := false
var _knockback_x := 0.0
var _flash_remaining := 0.0

func _ready() -> void:
	_spawn_x = global_position.x
	_patrol_direction = -1.0 if starts_facing_left else 1.0
	_face(_patrol_direction)
	var sensor := $DetectionArea/CollisionShape2D as CollisionShape2D
	var circle := CircleShape2D.new()
	circle.radius = detection_radius
	sensor.shape = circle
	for group in [&"human", &"ginger"]:
		for character in get_tree().get_nodes_in_group(group):
			if character is PhysicsBody2D:
				add_collision_exception_with(character)
	if play_emerge_on_spawn and sprite.sprite_frames.has_animation(&"emerge"):
		_set_state(&"emerge")

func rewind_properties() -> Array:
	return [
		&"_engaged_target", &"_stride", &"health", &"_patrol_direction", &"_state", &"_cooldown", &"_attack_direction",
		&"_attack_spent", &"_grounded", &"_restart_pending", &"_knockback_x", &"_flash_remaining", &"collision_layer",
	]

func is_alive() -> bool:
	return health > 0.0

func take_damage(amount: float, impulse := Vector2.ZERO) -> void:
	if amount <= 0.0 or _state == &"death" or Rewind.blocks_events(self):
		return
	health = maxf(0.0, health - amount)
	_knockback_x = impulse.x
	velocity.y += impulse.y
	_flash_remaining = 0.12
	sprite.modulate = Color(1.0, 0.77, 0.74)
	if health == 0.0:
		collision_layer = 0
		defeated.emit()
	_set_state(&"death" if health == 0.0 else &"hurt")

func _physics_process(delta: float) -> void:
	if _restart_pending:
		Restart.restart(get_tree())
		return

	if not visible and _state == &"death":
		return
	_flash_remaining = maxf(0.0, _flash_remaining - delta)
	if _flash_remaining == 0.0:
		sprite.modulate = Color.WHITE
	_cooldown = maxf(0.0, _cooldown - delta)
	var direction := 0.0
	var speed := movement_speed
	var patrolling := false
	match _state:
		&"attack":
			_update_attack()
		&"hurt", &"emerge":
			if not sprite.is_playing():
				_set_state(&"idle")
		&"death":
			if not sprite.is_playing():
				hide()
		_:
			var target := _find_target()
			_engaged_target = target
			if target != null:
				direction = signf(target.global_position.x - global_position.x)
				speed = chase_speed
				if _in_attack_range(target):
					if direction != 0.0:
						_face(direction)
					direction = 0.0
					if _cooldown == 0.0:
						_attack_spent = false
						_set_state(&"attack")
			elif patrol_distance > 0.0:
				patrolling = true
				if (global_position.x - _spawn_x) * _patrol_direction >= patrol_distance:
					_patrol_direction *= -1.0
				direction = _patrol_direction

			if direction != 0.0 and speed > 0.0 and avoid_ledges and _grounded and not _ground_ahead(direction):
				if target == null:
					_patrol_direction *= -1.0
				direction = 0.0
				_stride = 0.0
			if _state != &"attack":
				if absf(_stride) > 1.0 or (direction != 0.0 and speed > 0.0):
					_set_state(movement_animation)
				else:
					_set_state(&"idle")

	if _state == &"death":
		velocity = Vector2.ZERO
		return
	_knockback_x = move_toward(_knockback_x, 0.0, 360.0 * delta)
	_stride = move_toward(_stride, direction * speed, 400.0 * delta) if _state == movement_animation else 0.0
	if _state == movement_animation:
		if absf(_stride) > 1.0 and (direction != 0.0 or absf(_stride) > 8.0):
			_face(_stride)
		var cadence := clampf(absf(_stride) / maxf(1.0, movement_speed), 0.55, 1.65)
		if not is_equal_approx(sprite.get_playing_speed(), cadence):
			sprite.play(sprite.animation, cadence)
	velocity.x = _stride + _knockback_x
	velocity += get_gravity() * delta
	move_and_slide()
	_grounded = is_on_floor()
	if patrolling and direction != 0.0 and is_on_wall():
		_patrol_direction *= -1.0
		_stride = 0.0

func is_engaged_with(actor: Node2D) -> bool:
	return is_alive() and _engaged_target == actor

func _find_target(attacking := false) -> Node2D:
	if detection == Detection.DISABLED or Rewind.blocks_contacts(self):
		return null
	var nearest: Node2D
	var best_distance := INF
	for body in detection_area.get_overlapping_bodies():
		var human := body.is_in_group(&"human")
		var ginger := body.is_in_group(&"ginger")
		if not (human or ginger):
			continue
		if (detection == Detection.HUMAN and not human) or (detection == Detection.GINGER and not ginger):
			continue
		if body.has_method(&"is_alive") and not body.is_alive():
			continue
		if not detect_inactive and body.get("is_active") == false:
			continue
		if detection_area.global_position.distance_squared_to(body.global_position) > detection_radius * detection_radius:
			continue
		if not Vision.can_see(self, detection_area.global_position, body, vision_mask):
			continue
		if attacking:
			var side := signf(body.global_position.x - global_position.x)
			if (side != 0.0 and side != _attack_direction) or not _in_attack_range(body):
				continue
		var distance := global_position.distance_squared_to(body.global_position)
		if distance < best_distance:
			best_distance = distance
			nearest = body
	return nearest

func _update_attack() -> void:
	var last_frame := sprite.sprite_frames.get_frame_count(sprite.animation) - 1
	var impact_frame := mini(hit_frame, last_frame)
	if not _attack_spent and sprite.frame >= impact_frame and not Rewind.blocks_contacts(self):
		_attack_spent = true
		var target := _find_target(true)
		if target != null and attack_damage > 0.0:
			if target.has_method(&"change_health"):
				target.change_health(-attack_damage)
			else:
				_restart_pending = true
	if not sprite.is_playing():
		_cooldown = attack_cooldown
		_set_state(&"idle")

func _in_attack_range(target: Node2D) -> bool:
	var offset := target.global_position - global_position
	return absf(offset.x) <= attack_range and absf(offset.y) <= attack_height

func _ground_ahead(direction: float) -> bool:
	var origin := global_position + Vector2(direction * 12.0, -3.0)
	var query := PhysicsRayQueryParameters2D.create(origin, origin + Vector2(0, 12), collision_mask, [get_rid()])
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func _set_state(state: StringName) -> void:
	if _state == state:
		return
	_state = state
	var animation := attack_animation if state == &"attack" else state
	if not sprite.sprite_frames.has_animation(animation):
		animation = &"attack" if state == &"attack" else &"move"
	sprite.play(animation)

func _face(direction: float) -> void:
	_attack_direction = signf(direction)
	sprite.flip_h = (direction < 0.0) != art_faces_left
