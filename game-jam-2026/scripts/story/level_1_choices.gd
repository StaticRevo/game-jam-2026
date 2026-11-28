extends Node
## The first animal interaction selects the next chapter for this attempt.

const HIGH_WATER := "res://scenes/level_2_high_water.tscn"
const REACH := 34.0

@onready var level: Node2D = get_parent()
var next_scene := ""


func exit_scene() -> String:
	return HIGH_WATER if next_scene.is_empty() else next_scene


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
	if not next_scene.is_empty() or actor == null or level.get("complete") or not str(level.get("reaction_caption")).is_empty():
		return {}
	var is_human: bool = actor == level.get("human")
	var mouse: Node2D = level.get_node("CheeseChain/Mouse")
	if level.get("cheese_finished") and mouse.visible and actor.position.distance_to(mouse.position) < REACH:
		return {"node": mouse, "label": "Feed mouse" if is_human else "Pounce", "kind": "mouse"}
	var dog: Node2D = level.get_node("PotChain/Dog")
	if not is_human and level.get("pot_finished") and dog.visible and actor.position.distance_to(dog.position) < REACH + 6.0:
		return {"node": dog, "label": "Hiss at dog", "kind": "dog"}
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
		_dog(t.node)
	# Lock the choice in: rewinding can't undo it.
	level.get("rewind").checkpoint()
	return true


func _mouse(mouse: Node2D, is_human: bool) -> void:
	ButterflySignal.spawn(mouse)
	if is_human:
		next_scene = "res://scenes/level_2.tscn"
		StoryState.set_choice("l1_mouse", "mice_help", 1.0, "You shared your lunch with a hungry mouse, so the swamp mice came to help you.")
		_explain("The mouse tucked away a crumb. I think it will remember us.", mouse)
		StoryFX.hearts(mouse)
		StoryFX.hop(mouse, 6.0, 2)
	else:
		next_scene = HIGH_WATER
		StoryState.set_choice("l1_mouse", "frightened_mouse", 1.0, "The fleeing mouse knocked the spillway wide open and woke a guard in the ruins.")
		_explain("Oh no, that pounce sent the mouse racing toward the spillway!", mouse)
		var t := mouse.create_tween()
		t.tween_property(mouse, "position:x", mouse.position.x - 120.0, 0.6)
		t.parallel().tween_property(mouse, "modulate:a", 0.0, 0.6)
		t.tween_callback(mouse.hide)


func _dog(dog: Node2D) -> void:
	ButterflySignal.spawn(dog)
	next_scene = "res://scenes/level_2_flash_flood.tscn"
	StoryState.set_choice("l1_dog", "startled_dog", 1.0, "The dog bolted through the spillway gate. A flash flood swept the low trail.")
	_explain("Oh no, Ginger's hiss sent the dog bolting toward the floodgate!", dog)
	StoryFX.shake(dog, 2.0, 0.2)
	var t := dog.create_tween()
	t.tween_property(dog, "position:x", dog.position.x + 220.0, 0.8)
	t.parallel().tween_property(dog, "modulate:a", 0.0, 0.8)
	t.tween_callback(dog.hide)

func _explain(line: String, subject: Node2D) -> void:
	await level.present_reaction(line, subject)
	level.set("reaction_caption", "")
	level.set("reaction_focus", null)
