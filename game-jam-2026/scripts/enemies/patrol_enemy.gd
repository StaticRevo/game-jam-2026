extends CharacterBody2D
## Ground enemy with a rewindable patrol, telegraphed attack, and damage states.

signal defeated

enum Detection { BOTH, HUMAN, GINGER, DISABLED }

const Rewind = preload("res://scripts/rewind/rewind_manager.gd")
const PlatformRoute = preload("res://scripts/enemies/platform_route.gd")
const Vision = preload("res://scripts/enemies/enemy_vision.gd")
const Restart = preload("res://scripts/interactables/level_restart.gd")

@export_group("Patrol")
@export_range(0.0, 400.0) var movement_speed := 36.0
## Maximum patrol distance on either side of the spawn point.
@export_range(0.0, 1024.0) var patrol_distance := 48.0
## Confines all movement, including pursuit and knockback, to the patrol ground.
@export var stay_in_patrol_range := false
## Optional signed left/right patrol limits relative to the spawn point.
@export var patrol_offsets := Vector2.ZERO
@export_range(0.0, 1.0, 0.01) var patrol_turn_pause := 0.16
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

@export_group("Navigation")
@export_range(1.0, 1024.0) var pursuit_range := 160.0
@export_range(0.0, 600.0) var jump_speed := 0.0
@export_range(0.0, 160.0) var safe_drop := 24.0
@export_range(0.0, 10.0) var search_duration := 1.5
@export_range(0.0, 1.0, 0.05) var aggression := 0.5
@export var debug_navigation := false:
	set(value):
		debug_navigation = value
		queue_redraw()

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
var _patrol_pause := 0.0
var _stride := 0.0
var _spawn := Vector2.ZERO
var _spawn_x: float
var _behavior: StringName = &"idle"
var _destination := Vector2.ZERO
var _last_seen := Vector2.ZERO
var _alert_left := 0.0
var _search_left := 0.0
var _search_origin_reached := false
var _route_cooldown := 0.0
var _route_points := PackedVector2Array()
var _route_active := false
var _route_speed := 0.0
var _launch_delay := 0.0
var _blocked_time := 0.0
var _backoff_left := 0.0
var _backoff_direction := 0.0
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
	_spawn = global_position
	_spawn_x = _spawn.x
	_destination = _spawn
	_patrol_direction = -1.0 if starts_facing_left else 1.0
	_face(_patrol_direction)
	var sensor := $DetectionArea/CollisionShape2D as CollisionShape2D
	var circle := CircleShape2D.new()
	circle.radius = maxf(detection_radius, pursuit_range)
	sensor.shape = circle
	for group in [&"human", &"ginger"]:
		for character in get_tree().get_nodes_in_group(group):
			if character is PhysicsBody2D:
				add_collision_exception_with(character)
	if play_emerge_on_spawn and sprite.sprite_frames.has_animation(&"emerge"):
		_set_state(&"emerge")

func rewind_properties() -> Array:
	return [
		&"_engaged_target", &"_patrol_pause", &"_stride", &"health", &"_patrol_direction", &"_state", &"_cooldown", &"_attack_direction",
		&"_attack_spent", &"_grounded", &"_restart_pending", &"_knockback_x", &"_flash_remaining", &"collision_layer",
		&"_behavior", &"_destination", &"_last_seen", &"_alert_left", &"_search_left", &"_search_origin_reached",
		&"_route_cooldown", &"_route_points", &"_route_active", &"_route_speed", &"_launch_delay",
		&"_blocked_time", &"_backoff_left", &"_backoff_direction",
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
	if _state == &"death":
		_behavior = &"death"
		velocity = Vector2.ZERO
		if not sprite.is_playing():
			hide()
		return
	_route_cooldown = maxf(0.0, _route_cooldown - delta)
	_backoff_left = maxf(0.0, _backoff_left - delta)
	_patrol_pause = maxf(0.0, _patrol_pause - delta)
	var desired_speed := 0.0
	if _state == &"attack":
		_behavior = &"attack"
		_update_attack()
	elif _state == &"hurt" or _state == &"emerge":
		if not sprite.is_playing():
			_set_state(&"idle")
	else:
		desired_speed = _navigate(delta)
		if _state != &"attack":
			var moving := absf(desired_speed) > 1.0 or absf(_stride) > 2.0 or _route_active
			_set_state(movement_animation if moving else &"idle")

	_knockback_x = move_toward(_knockback_x, 0.0, 360.0 * delta)
	if _route_active:
		_launch_delay = maxf(0.0, _launch_delay - delta)
		_stride = _route_speed if _launch_delay <= 0.0 else 0.0
	else:
		_stride = move_toward(_stride, desired_speed, lerpf(260.0, 520.0, aggression) * delta)
	if _state == movement_animation:
		if absf(_stride) > 3.0:
			_face(_stride)
		var cadence := clampf(absf(_stride) / maxf(1.0, movement_speed), 0.55, 1.65)
		if not is_equal_approx(sprite.get_playing_speed(), cadence):
			sprite.play(sprite.animation, cadence)
	elif not _route_active:
		_stride = 0.0
	velocity.x = _stride + _knockback_x
	if stay_in_patrol_range:
		velocity.x = clampf(velocity.x, (_spawn_x - patrol_distance - global_position.x) / delta, (_spawn_x + patrol_distance - global_position.x) / delta)
	velocity += get_gravity() * delta
	move_and_slide()
	_grounded = is_on_floor()
	if _route_active and (_grounded and velocity.y >= 0.0 or is_on_wall() or is_on_ceiling()):
		_route_active = false
		_route_points.clear()
		_route_cooldown = 0.28
	_update_blockage(desired_speed, delta)
	if debug_navigation:
		queue_redraw()

func _navigate(delta: float) -> float:
	var target := _find_target()
	var speed := _choose_destination(target, delta)
	if _route_active or speed <= 0.0:
		return 0.0
	if stay_in_patrol_range:
		_destination.x = clampf(_destination.x, _spawn_x - patrol_distance, _spawn_x + patrol_distance)
	var displacement := _destination - global_position
	var direction := signf(displacement.x)
	if _backoff_left > 0.0:
		return _backoff_direction * movement_speed if _ground_ahead(_backoff_direction) else 0.0
	var ground_ahead := direction == 0.0 or not avoid_ledges or _ground_ahead(direction)
	var wall_ahead := direction != 0.0 and test_move(global_transform, Vector2(direction * 5.0, 0.0))
	var needs_route := not ground_ahead or wall_ahead or displacement.y < -14.0
	if _grounded and needs_route and _behavior != &"patrol" and _route_cooldown == 0.0:
		_route_cooldown = lerpf(0.55, 0.28, aggression)
		var route := PlatformRoute.plan(self, _destination, direction if direction != 0.0 else _patrol_direction, maxf(speed, chase_speed), jump_speed, safe_drop)
		if not route.is_empty():
			_route_points = route.points
			_route_speed = route.horizontal
			_launch_delay = route.delay
			_route_active = true
			velocity.y = -route.jump
			return 0.0
	if not ground_ahead or wall_ahead:
		_stride = 0.0
		if _behavior == &"patrol":
			if _ground_ahead(-direction) and not test_move(global_transform, Vector2(-direction * 5.0, 0.0)):
				_turn_patrol(-direction)
			else:
				_patrol_pause = patrol_turn_pause
		elif wall_ahead and _grounded:
			_update_blockage(direction * speed, delta)
		return 0.0
	if absf(displacement.x) < 4.0:
		return 0.0
	return direction * speed

func _choose_destination(target: Node2D, delta: float) -> float:
	if target != null:
		if target != _engaged_target:
			_behavior = &"alert"
			_alert_left = lerpf(0.25, 0.04, aggression)
		_engaged_target = target
		var feet := target.get_node_or_null("CollisionShape2D") as CollisionShape2D
		_last_seen = target.global_position
		if feet != null and feet.shape != null:
			_last_seen = feet.to_global(Vector2(0.0, feet.shape.get_rect().end.y))
		_destination = _last_seen
		_search_left = search_duration
		_search_origin_reached = false
		if _alert_left > 0.0:
			_alert_left = maxf(0.0, _alert_left - delta)
			return 0.0
		_behavior = &"pursuit"
		if not _route_active and _in_attack_range(target):
			var direction := signf(target.global_position.x - global_position.x)
			if direction != 0.0:
				_face(direction)
			if _cooldown == 0.0:
				_attack_spent = false
				_set_state(&"attack")
				_behavior = &"attack"
			return 0.0
		return chase_speed

	_engaged_target = null
	if _search_left > 0.0:
		_behavior = &"search"
		_search_left = maxf(0.0, _search_left - delta)
		if global_position.distance_to(_last_seen) < 16.0:
			_search_origin_reached = true
		_destination = _last_seen
		if _search_origin_reached:
			var sweep := -1.0 if _search_left < search_duration * 0.4 else 1.0
			_destination.x += sweep * _patrol_direction * 24.0
		return chase_speed * 0.82

	var span := patrol_offsets if patrol_distance > 0.0 and patrol_offsets.x < patrol_offsets.y else Vector2(-patrol_distance, patrol_distance)
	var x := global_position.x - _spawn.x
	var outside_lane := x < span.x - 7.0 or x > span.y + 7.0 or absf(global_position.y - _spawn.y) > 20.0
	if outside_lane or (_behavior == &"return" and global_position.distance_to(_spawn) > 10.0):
		_behavior = &"return"
		_destination = _spawn
		return chase_speed * 0.80

	if is_equal_approx(span.x, span.y):
		_behavior = &"idle"
		return 0.0
	_behavior = &"patrol"
	if _patrol_pause > 0.0:
		return 0.0
	if _patrol_direction > 0.0 and x >= span.y - 3.0 or _patrol_direction < 0.0 and x <= span.x + 3.0:
		_turn_patrol(-_patrol_direction)
		return 0.0
	_destination = _spawn + Vector2(span.y if _patrol_direction > 0.0 else span.x, 0.0)
	return movement_speed

func _turn_patrol(direction: float) -> void:
	_patrol_direction = direction
	_patrol_pause = patrol_turn_pause
	_stride = 0.0

func _update_blockage(desired_speed: float, delta: float) -> void:
	if not _grounded or _route_active or _backoff_left > 0.0:
		_blocked_time = 0.0
		return
	if absf(desired_speed) > 3.0 and (is_on_wall() or absf(get_real_velocity().x) < 1.0):
		_blocked_time += delta
	elif absf(desired_speed) > 3.0:
		_blocked_time = 0.0
	if _blocked_time < 0.45:
		return
	_blocked_time = 0.0
	if _behavior == &"patrol":
		_turn_patrol(-_patrol_direction)
	else:
		_backoff_direction = -signf(desired_speed)
		_backoff_left = 0.32
	_stride = 0.0

func _draw() -> void:
	if not debug_navigation:
		return
	draw_arc(to_local(detection_area.global_position), detection_radius, 0.0, TAU, 36, Color("#48dbc1a8"), 1.0)
	draw_arc(to_local(_spawn), pursuit_range, 0.0, TAU, 40, Color("#e3ad6a70"), 1.0)
	if _route_points.size() > 1:
		var points := PackedVector2Array()
		for point in _route_points:
			points.append(to_local(point))
		draw_polyline(points, Color("#ffd369"), 1.0)
	elif _behavior != &"idle":
		draw_line(Vector2.ZERO, to_local(_destination), Color("#ffd36980"))
	draw_string(ThemeDB.fallback_font, Vector2(-26, -42), String(_behavior).capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, Color.WHITE)

func is_engaged_with(actor: Node2D) -> bool:
	return is_alive() and _engaged_target == actor and _behavior in [&"alert", &"pursuit", &"attack"]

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
		var radius := maxf(detection_radius, pursuit_range) if not attacking and body == _engaged_target else detection_radius
		if not attacking and global_position.distance_to(_spawn) > pursuit_range:
			continue
		if not attacking and detection_area.global_position.distance_squared_to(body.global_position) > radius * radius:
			continue
		if not Vision.can_see(self, detection_area.global_position, body, vision_mask):
			continue
		if attacking:
			var side := signf(body.global_position.x - global_position.x)
			if (side != 0.0 and side != _attack_direction) or not _in_attack_range(body):
				continue
		var distance := global_position.distance_squared_to(body.global_position)
		if not attacking and body.get("is_active") == true:
			distance *= 0.75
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
	var bounds: Rect2 = $CollisionShape2D.shape.get_rect()
	var origin := global_position + Vector2(direction * (bounds.size.x * 0.5 + 4.0), -3.0)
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
