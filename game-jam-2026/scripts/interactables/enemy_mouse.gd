class_name EnemyMouse
extends Area2D
## Swamp mouse. Patrols back and forth. Touching the human restarts the level.
## When Ginger comes close, it panics, runs away and is gone for good,
## and can start a chain (Next Links On Scared), e.g. it runs into a hollow log.
## Needs a CollisionShape2D child (its body) and optionally a Sprite2D / AnimatedSprite2D.

signal caught_human
signal scared

## Patrol between the start position and start + this offset.
@export var patrol_offset: Vector2 = Vector2(96, 0)
@export var patrol_speed: float = 40.0
## Ginger within this distance scares it.
@export var scare_radius: float = 56.0
@export var flee_speed: float = 160.0
@export var flee_time: float = 0.8
@export var restart_on_touch: bool = true
@export var next_links_on_scared: Array[NodePath] = []

var is_scared: bool = false
var _start: Vector2
var _going_to_end: bool = true
var _flee_dir: float = 1.0
var _flee_left: float = 0.0


func _ready() -> void:
	_start = position
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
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
		if cat is Node2D and global_position.distance_to(cat.global_position) <= scare_radius:
			scare(cat.global_position)
			return


## Make the mouse flee from a point (Ginger). Safe to call from a chain too.
func scare(from_point: Vector2) -> void:
	if is_scared:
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


func _on_body_entered(body: Node2D) -> void:
	if is_scared or not body.is_in_group("human"):
		return
	caught_human.emit()
	if restart_on_touch:
		_restart_level.call_deferred()


func _restart_level() -> void:
	# Developer 4's level manager can own this: add it to group "level_manager"
	# with a restart_level() method. Otherwise just reload the scene.
	var manager := get_tree().get_first_node_in_group("level_manager")
	if manager != null and manager.has_method("restart_level"):
		manager.restart_level()
	else:
		get_tree().reload_current_scene()


func _face(left: bool) -> void:
	for child in get_children():
		if child is Sprite2D or child is AnimatedSprite2D:
			child.flip_h = left
