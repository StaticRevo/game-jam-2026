extends Node
## Makes Level 2 easier or harder depending on the choices made in Level 1.
##   Both choices -> easy, one -> medium, none -> hard (the normal Level 2).
##   "mice_help": the ledge mouse is already at the hanging rock (guide only one).
##   "dog_follows": the dog walks in and holds the orange pedal for you.

## For testing: pretend Level 1 went a certain way (only in this scene's
## Inspector; "From Level 1" uses the real choices).
@export_enum("From Level 1", "Easy (both)", "Medium (mouse only)", "Medium (dog only)", "Hard (none)") var test_choices := 0

const DOG_TEXTURE := preload("res://assets/sprites/level_1/dog.png")

@onready var level: Node2D = get_parent()
var mice_help := false
var dog_follows := false
var dog: Sprite2D


func _ready() -> void:
	StoryState.begin_level("level_2")
	match test_choices:
		1: _pretend(true, true)
		2: _pretend(true, false)
		3: _pretend(false, true)
		4: _pretend(false, false)
	mice_help = StoryState.happens("mice_help")
	dog_follows = StoryState.happens("dog_follows")
	level.ready.connect(_apply, CONNECT_ONE_SHOT)


func _pretend(mice: bool, has_dog: bool) -> void:
	StoryState.clear_choice("l1_mouse")
	StoryState.clear_choice("l1_dog")
	if mice:
		StoryState.set_choice("l1_mouse", "mice_help", 1.0, "(test) You shared your lunch with a mouse.")
	if has_dog:
		StoryState.set_choice("l1_dog", "dog_follows", 1.0, "(test) You made friends with the dog.")
	StoryState._rolled.clear()


func _apply() -> void:
	if mice_help:
		var mouse: Node2D = level.get_node("Sluice/CanopyMouse")
		mouse.position = Vector2(1374, 410.5)
		level.set("canopy_home", true)
	if dog_follows:
		var pedal: Node2D = level.get_node("Crossing/Pedal")
		dog = Sprite2D.new()
		dog.name = "FollowingDog"
		dog.texture = DOG_TEXTURE
		dog.scale = Vector2(1.0625, 1.0625)
		dog.z_index = 1
		dog.position = Vector2(60, 404.1875)
		level.get_node("Crossing").add_child(dog)
		var t := dog.create_tween()
		t.tween_property(dog, "position:x", pedal.position.x, 2.2)
		t.tween_callback(ButterflySignal.spawn.bind(dog))


## True once the dog is sitting on the orange pedal.
func dog_on_pedal() -> bool:
	if dog == null:
		return false
	var pedal: Node2D = level.get_node("Crossing/Pedal")
	return absf(dog.position.x - pedal.position.x) < 2.0


## Swaps the hint text when a helper has done part of the job.
func objective(text: String) -> String:
	if dog_follows and text.begins_with("Hold the orange pedal with the human."):
		return "The dog is holding the orange pedal. Send Ginger into the mouse passage."
	return text
