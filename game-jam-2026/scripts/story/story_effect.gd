class_name StoryEffect
extends Node2D
## Base for little "just for show" effects (butterflies, hearts, shards).
## Each effect is drawn purely from its age, so when the player rewinds time
## (T) it plays backwards with everything else, and un-spawns if you rewind
## to before it appeared.

## How long the effect lasts (seconds).
var lifetime := 1.0
var age := 0.0
var _spawn_time := -1.0   # rewind clock time when spawned (-1 = no rewind in this level)
var _manager: Node


static func spawn_effect(at: Node, effect: StoryEffect) -> void:
	var scene := at.get_tree().current_scene
	effect.add_to_group(StoryFX.GROUP)
	scene.add_child(effect)


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep updating while rewind pauses the game
	_manager = get_tree().get_first_node_in_group(&"rewind_manager")
	if _manager != null:
		_spawn_time = float(_manager.get("_time"))


func _process(delta: float) -> void:
	if _manager != null and is_instance_valid(_manager) and _manager.get("is_rewinding"):
		age = float(_manager.get("_cursor")) - _spawn_time
	elif get_tree().paused:
		return
	else:
		age += delta
		if _manager != null and is_instance_valid(_manager):
			# Stay lined up with the rewind clock (it can stand still, e.g. during cutscenes).
			_spawn_time = float(_manager.get("_time")) - age
	visible = age >= 0.0 and age < lifetime
	if visible:
		_show_at(clampf(age, 0.0, lifetime))
	# Keep finished effects around a while so a rewind can bring them back
	# (main's rewind goes back 10 seconds), then clean up.
	var keep := lifetime + (11.0 if _manager != null else 0.0)
	if age > keep or (age < -0.5 and _manager != null and not _manager.get("is_rewinding")):
		queue_free()


## Override: set position/rotation/modulate for this age.
func _show_at(_t: float) -> void:
	pass
