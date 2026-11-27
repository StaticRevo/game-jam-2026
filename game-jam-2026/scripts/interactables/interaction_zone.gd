class_name InteractionZone
extends Area2D
## Makes a puzzle object usable with E, following Developer 1's interaction system:
##  - a monitorable Area2D on physics layer 3, in group "interactable"
##  - interact(character): uses the object (triggers the parent ChainLink)
##  - can_interact(character): who may use it (Human / Ginger / Both, and not already used)
##  - interaction_hint(): the prompt text Developer 1's characters show
## Add as a child of a ChainLink (flowerpot, lever...) with a CollisionShape2D.

enum Who { HUMAN, GINGER, BOTH }

const INTERACTABLE_LAYER := 3

## Which character may use this object.
@export var allowed: Who = Who.BOTH
## Prompt shown by the character, e.g. "Knock over", "Pull".
@export var hint_text: String = "Interact"
## What to trigger. Defaults to the parent object.
@export var target_path: NodePath = ^".."
## DEBUG ONLY: listen for E itself and show its own prompt.
## Leave off in real levels: Developer 1's characters call interact().
@export var handles_input_itself: bool = false
@export var interact_action: StringName = &"interact"

var _bodies: Array[Node2D] = []
var _prompt: Label


func _ready() -> void:
	add_to_group("interactable")
	monitorable = true
	collision_layer = 0
	set_collision_layer_value(INTERACTABLE_LAYER, true)
	if handles_input_itself:
		body_entered.connect(_on_body_entered)
		body_exited.connect(_on_body_exited)
		_prompt = Label.new()
		_prompt.position = Vector2(-4, -40)
		_prompt.visible = false
		add_child(_prompt)
	else:
		set_process(false)
		set_process_unhandled_input(false)


# ---------- Developer 1's interface ----------

func can_interact(character: Node) -> bool:
	return is_allowed(character) and not _target_is_spent()


func interaction_hint() -> String:
	return hint_text


func interact(character: Node) -> void:
	if not can_interact(character):
		return
	var target := get_node_or_null(target_path)
	if target != null and target.has_method("trigger"):
		StoryState.last_actor = &"ginger" if character.is_in_group("ginger") else (&"human" if character.is_in_group("human") else &"")
		target.trigger()


# ---------- rules ----------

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


# ---------- debug-only self input (test rooms with stand-in characters) ----------

func _process(_delta: float) -> void:
	var user := _get_user()
	_prompt.visible = user != null and can_interact(user)
	_prompt.text = "E: " + hint_text


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(interact_action):
		return
	var user := _get_user()
	if user != null and can_interact(user):
		interact(user)
		get_viewport().set_input_as_handled()


func _on_body_entered(body: Node2D) -> void:
	if not _bodies.has(body):
		_bodies.append(body)


func _on_body_exited(body: Node2D) -> void:
	_bodies.erase(body)


func _get_user() -> Node2D:
	for body in _bodies:
		if is_instance_valid(body) and is_allowed(body) and is_active_character(body):
			return body
	return null
