extends Node
## Each animal gets one choice per attempt, and both count:
##   Mouse: human feeds it (mice help in Level 2) or Ginger pounces (High Water).
##   Dog: human pets it (it holds the pedal in Level 2) or Ginger hisses (Flash Flood).
## The worst thing you did picks Level 2: Flash Flood > High Water > normal.

const REACH := 34.0

@onready var level: Node2D = get_parent()
var mouse_choice := ""   # "", "fed" or "pounced"
var dog_choice := ""     # "", "petted" or "hissed"
## Empty until the player has made at least one animal choice (the exit waits for one).
var next_scene: String:
	get:
		if mouse_choice == "" and dog_choice == "":
			return ""
		if dog_choice == "hissed":
			return "res://scenes/level_2_flash_flood.tscn"
		if mouse_choice == "pounced":
			return "res://scenes/level_2_high_water.tscn"
		return "res://scenes/level_2.tscn"


func _ready() -> void:
	# Level 1 is the start of the story, so a fresh visit starts with no choices.
	if StoryState._level_id != "level_1":
		StoryState.reset_all()
	StoryState.begin_level("level_1")


## Used by level_1.gd to show the interaction prompt.
func prompt_for(actor: Node2D) -> Dictionary:
	var t := _target(actor)
	return {} if t.is_empty() else {"target": t.node, "label": t.label}


func _target(actor: Node2D) -> Dictionary:
	if actor == null or level.get("complete") or not str(level.get("reaction_caption")).is_empty():
		return {}
	var is_human: bool = actor == level.get("human")
	var mouse: Node2D = level.get_node("CheeseChain/Mouse")
	if level.get("cheese_finished") and mouse_choice == "" and mouse.visible and actor.position.distance_to(mouse.position) < REACH:
		return {"node": mouse, "label": "Feed mouse" if is_human else "Pounce", "kind": "mouse"}
	var dog: Node2D = level.get_node("PotChain/Dog")
	if level.get("pot_finished") and dog_choice == "" and dog.visible and actor.position.distance_to(dog.position) < REACH + 6.0:
		return {"node": dog, "label": "Pet dog" if is_human else "Hiss at dog", "kind": "dog"}
	return {}


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or event.is_echo() or level.get("restarting_after_death"):
		return
	if choose(level.get("active")):
		get_viewport().set_input_as_handled()


## Makes the choice the actor is standing next to. Returns false if there is none.
func choose(actor: Node2D) -> bool:
	var t := _target(actor)
	if t.is_empty():
		return false
	var is_human: bool = actor == level.get("human")
	StoryState.last_actor = &"human" if is_human else &"ginger"
	if t.kind == "mouse":
		_mouse(t.node, is_human)
	else:
		_dog(t.node, is_human)
	# Lock the choice in: rewinding can't undo it.
	level.get("rewind").checkpoint()
	return true


func _mouse(mouse: Node2D, is_human: bool) -> void:
	ButterflySignal.spawn(mouse)
	if is_human:
		mouse_choice = "fed"
		StoryState.set_choice("l1_mouse", "mice_help", 1.0, "You shared your lunch with a hungry mouse, so the swamp mice came to help you.")
		StoryFX.hearts(mouse)
		StoryFX.hop(mouse, 6.0, 2)
	else:
		mouse_choice = "pounced"
		StoryState.set_choice("l1_mouse", "frightened_mouse", 1.0, "The fleeing mouse knocked the spillway wide open and woke a guard in the ruins.")
		var t := mouse.create_tween()
		t.tween_property(mouse, "position:x", mouse.position.x - 120.0, 0.6)
		t.parallel().tween_property(mouse, "modulate:a", 0.0, 0.6)
		t.tween_callback(mouse.hide)


func _dog(dog: Node2D, is_human: bool) -> void:
	ButterflySignal.spawn(dog)
	if is_human:
		# Petting: the dog follows you and holds the orange pedal in Level 2.
		dog_choice = "petted"
		StoryState.set_choice("l1_dog", "dog_follows", 1.0, "You made friends with the dog, so it followed you and held the pedal.")
		StoryFX.hearts(dog)
		StoryFX.hop(dog, 6.0, 2)
		return
	dog_choice = "hissed"
	StoryState.set_choice("l1_dog", "startled_dog", 1.0, "The dog bolted through the spillway gate. A flash flood swept the low trail.")
	StoryFX.shake(dog, 2.0, 0.2)
	var t := dog.create_tween()
	t.tween_property(dog, "position:x", dog.position.x + 220.0, 0.8)
	t.parallel().tween_property(dog, "modulate:a", 0.0, 0.8)
	t.tween_callback(dog.hide)
