class_name EnemyMouse
extends Area2D
## Swamp mouse. Patrols back and forth. Touching a visible human kills that character.
## When Ginger comes close, it panics, runs away and is gone for good,
## and can start a chain (Next Links On Scared), e.g. it runs into a hollow log.
## Needs a CollisionShape2D child and optionally a Sprite2D / AnimatedSprite2D.
## Make the CollisionShape2D TALLER than the mouse sprite (about the human's jump height)
## so the human can't just hop over it. The danger zone is invisible; the sprite stays small.

const Vision = preload("res://scripts/enemies/enemy_vision.gd")
const RestartLevel = preload("res://scripts/interactables/level_restart.gd")

const Rewind = preload("res://scripts/rewind/rewind_manager.gd")

signal caught_human
signal scared

## Patrol between the start position and start + this offset.
@export var patrol_offset: Vector2 = Vector2(96, 0)
@export var patrol_speed: float = 60.0
## Ginger within this distance scares it.
@export var scare_radius: float = 56.0
@export var flee_speed: float = 160.0
@export var flee_time: float = 0.8
@export_flags_2d_physics var vision_mask := 1
## Legacy inspector name. On contact, kill the human or restart legacy test rooms.
@export var restart_on_touch: bool = true
@export_range(1.0, 500.0) var max_health := 25.0
@export var next_links_on_scared: Array[NodePath] = []

var is_scared: bool = false
var _start: Vector2
var _going_to_end: bool = true
var _flee_dir: float = 1.0
var _flee_left: float = 0.0
var _restart_pending := false
@onready var health := max_health
var _stagger := 0.0
var _knockback := Vector2.ZERO


const Contacts = preload("res://scripts/rewind/rewind_contacts.gd")
var _contacts := Contacts.new()

func _ready() -> void:
	add_to_group(&"enemy")
	set_collision_layer_value(5, true)
	set_collision_mask_value(1, true)
	_start = position


func is_alive() -> bool:
	return health > 0.0

func is_engaged_with(actor: Node2D) -> bool:
	return is_alive() and not is_scared and _contacts.contacts.has(actor.get_instance_id())

func take_damage(amount: float, impulse := Vector2.ZERO) -> void:
	if amount <= 0.0 or not is_alive() or Rewind.blocks_events(self):
		return
	health = maxf(0.0, health - amount)
	_knockback = impulse
	_stagger = 0.20
	modulate = Color(1.0, 0.5, 0.5, modulate.a)
	if not is_alive():
		hide()
		collision_layer = 0
		_restart_pending = false

func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	if _stagger > 0.0:
		_stagger = maxf(0.0, _stagger - delta)
		var query := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -8),
			global_position + Vector2(0, -8) + Vector2(_knockback.x * delta, 0), 1)
		if _knockback.x != 0.0 and get_world_2d().direct_space_state.intersect_ray(query).is_empty():
			position.x += _knockback.x * delta
		_knockback = _knockback.move_toward(Vector2.ZERO, 360.0 * delta)
		if _stagger == 0.0:
			modulate = Color(1, 1, 1, modulate.a)
		return
	if _restart_pending:
		RestartLevel.restart(get_tree())
		return
	if not Rewind.blocks_contacts(self) and not is_scared:
		var visible_contacts: Array[int] = []
		for body in get_overlapping_bodies():
			if body.is_in_group(&"human") and _can_see(body):
				var id := body.get_instance_id()
				visible_contacts.append(id)
				if not _contacts.contacts.has(id):
					_on_body_entered(body)
		_contacts.contacts = visible_contacts
	if is_scared:
		_flee(delta)
		return
	_check_for_ginger()
	if is_scared:
		return
	var target := _start + patrol_offset if _going_to_end else _start
	position = position.move_toward(target, patrol_speed * delta)
	_face(target.x < position.x)
	if position.is_equal_approx(target):
		_going_to_end = not _going_to_end


func _check_for_ginger() -> void:
	for cat in get_tree().get_nodes_in_group("ginger"):
		if cat is Node2D and global_position.distance_to(cat.global_position) <= scare_radius and _can_see(cat):
			scare(cat.global_position)
			return


## Make the mouse flee from a point (Ginger). Safe to call from a chain too.
func scare(from_point: Vector2) -> void:
	if Rewind.blocks_events(self) or is_scared or not is_alive():
		return
	is_scared = true
	set_deferred("monitoring", false)
	_flee_dir = signf(global_position.x - from_point.x)
	if _flee_dir == 0.0:
		_flee_dir = 1.0
	_flee_left = flee_time
	_face(_flee_dir < 0.0)
	scared.emit()
	for path in next_links_on_scared:
		var link := get_node_or_null(path)
		if link != null and link.has_method("trigger"):
			link.trigger()


## Lets a chain call it like any other link.
func trigger() -> void:
	scare(global_position - Vector2(1, 0))


func _flee(delta: float) -> void:
	if _flee_left <= 0.0:
		return
	_flee_left -= delta
	position.x += _flee_dir * flee_speed * delta
	modulate.a = clampf(_flee_left / flee_time, 0.0, 1.0)
	if _flee_left <= 0.0:
		visible = false
		collision_layer = 0


func _on_body_entered(body: Node2D) -> void:
	if Rewind.blocks_events(self) or is_scared or not is_alive():
		return
	caught_human.emit()
	if restart_on_touch:
		if body.has_method(&"die"):
			body.die()
		else:
			_restart_pending = true

func _can_see(body: Node2D) -> bool:
	return Vision.can_see(self, global_position + Vector2(0, -8), body, vision_mask)


func _face(left: bool) -> void:
	for child in get_children():
		if child is Sprite2D or child is AnimatedSprite2D:
			child.flip_h = left

func rewind_properties() -> Array:
	return [&"_contacts:contacts", &"is_scared", &"_going_to_end", &"_flee_dir", &"_flee_left", &"_restart_pending", &"health", &"_stagger", &"_knockback", &"collision_layer"]
