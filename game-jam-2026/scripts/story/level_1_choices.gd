extends Node
## Butterfly effect choices in Level 1. They change how Level 2 plays.
##   Mouse (after the cheese falls): the human shares lunch -> in Level 2 the
##     swamp mice help (one mouse is already at the hanging rock).
##     Ginger pounces instead -> the mouse runs away, no help.
##   Dog (after the flowerpot falls): the human pets it -> in Level 2 the dog
##     follows you and holds the orange pedal. Ginger hisses -> it runs off.
## Choices stick: rewind can't go back past one (restart the level to undo).

const REACH := 34.0

@onready var level: Node2D = get_parent()
var mouse_choice := ""   # "", "shared" or "pounced"
var dog_choice := ""     # "", "petted" or "hissed"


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
		return {"node": mouse, "label": "Share lunch" if is_human else "Pounce", "kind": "mouse"}
	var dog: Node2D = level.get_node("PotChain/Dog")
	if level.get("pot_finished") and dog_choice == "" and dog.visible and actor.position.distance_to(dog.position) < REACH + 6.0:
		return {"node": dog, "label": "Pet" if is_human else "Hiss", "kind": "dog"}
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
		mouse_choice = "shared"
		StoryState.set_choice("l1_mouse", "mice_help", 1.0, "You shared your lunch with a hungry mouse, so the swamp mice came to help you.")
		StoryFX.hearts(mouse)
		StoryFX.hop(mouse, 6.0, 2)
	else:
		mouse_choice = "pounced"
		StoryState.set_choice("l1_mouse", "happy_ending", -0.1, "Ginger pounced on the mouse, so the swamp mice hid from you.")
		var t := mouse.create_tween()
		t.tween_property(mouse, "position:x", mouse.position.x - 120.0, 0.6)
		t.parallel().tween_property(mouse, "modulate:a", 0.0, 0.6)
		t.tween_callback(mouse.hide)


func _dog(dog: Node2D, is_human: bool) -> void:
	ButterflySignal.spawn(dog)
	if is_human:
		dog_choice = "petted"
		StoryState.set_choice("l1_dog", "dog_follows", 1.0, "You made friends with the dog, so it followed you and held the pedal.")
		StoryFX.hearts(dog)
		StoryFX.hop(dog, 6.0, 2)
	else:
		dog_choice = "hissed"
		StoryState.set_choice("l1_dog", "happy_ending", -0.1, "Ginger hissed at the dog, so it ran off and never came back.")
		StoryFX.shake(dog, 2.0, 0.2)
		var t := dog.create_tween()
		t.tween_property(dog, "position:x", dog.position.x + 220.0, 0.8)
		t.parallel().tween_property(dog, "modulate:a", 0.0, 0.8)
		t.tween_callback(dog.hide)
