class_name InteractionZone
extends Area2D
## Add as a child of any ChainLink (flowerpot, lever...) with a CollisionShape2D.
## When an allowed, active character is inside and presses Interact, it triggers the target.
## Also shows a small prompt above the object.

enum Who { HUMAN, GINGER, BOTH }

## Which character may use this object.
@export var allowed: Who = Who.BOTH
## What to trigger. Defaults to the parent object.
@export var target_path: NodePath = ^".."
@export var prompt_text: String = "E"
@export var prompt_offset: Vector2 = Vector2(-4, -40)
@export var interact_action: StringName = &"interact"

var _bodies: Array[Node2D] = []
var _prompt: Label


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_prompt = Label.new()
	_prompt.text = prompt_text
	_prompt.position = prompt_offset
	_prompt.visible = false
	add_child(_prompt)


func _process(_delta: float) -> void:
	_prompt.visible = _get_user() != null and not _target_is_spent()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(interact_action):
		return
	if _get_user() == null or _target_is_spent():
		return
	var target := get_node_or_null(target_path)
	if target != null and target.has_method("trigger"):
		target.trigger()
		get_viewport().set_input_as_handled()


func _on_body_entered(body: Node2D) -> void:
	if not _bodies.has(body):
		_bodies.append(body)


func _on_body_exited(body: Node2D) -> void:
	_bodies.erase(body)


## Returns the active, allowed character standing in the zone, or null.
func _get_user() -> Node2D:
	for body in _bodies:
		if is_instance_valid(body) and is_allowed(body) and is_active_character(body):
			return body
	return null


func is_allowed(body: Node) -> bool:
	match allowed:
		Who.HUMAN:
			return body.is_in_group("human")
		Who.GINGER:
			return body.is_in_group("ginger")
		_:
			return body.is_in_group("human") or body.is_in_group("ginger")


## Characters expose `is_active` (Developer 1). Missing property counts as active.
static func is_active_character(body: Node) -> bool:
	var value = body.get("is_active")
	return value == null or value == true


func _target_is_spent() -> bool:
	var target := get_node_or_null(target_path)
	return target is ChainLink and target.one_shot and target.has_fired
