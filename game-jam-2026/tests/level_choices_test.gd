extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, description: String) -> void:
	print(("PASS " if condition else "FAIL ") + description)
	if not condition:
		failures += 1

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _check_route(actor_name: String, target_path: String, action: String, route: String, consequence: String) -> void:
	StoryState.reset_all()
	change_scene_to_file("res://scenes/level_1.tscn")
	await scene_changed
	var level = current_scene
	level.cheese_finished = true
	level.pot_finished = true
	var target := level.get_node(target_path) as Node2D
	target.show()
	var actor := level.get_node("Characters/" + actor_name) as Node2D
	level.active = actor
	actor.position = target.position
	var choice = level.get_node("StoryChoices")
	var prompt: Dictionary = level.puzzle_interaction_prompt()
	_check(prompt.get("target") == target and prompt.get("label") == action, actor_name + " sees " + action)
	_check(choice.choose(actor), "makes the choice")
	_check(choice.next_scene.ends_with(route) and StoryState.happens(consequence), "sets " + route + " and records " + consequence)
	_check(not choice.choose(actor), "first choice locks the route")
	level.continue_campaign(choice.next_scene)
	await scene_changed
	var swamp = current_scene
	_check(swamp.scene_file_path.ends_with(route), "loads " + route)
	_check(swamp.canopy_home == (consequence == "mice_help"), "only the calm route gets the canopy mouse helper")
	await _frames(3)

func _run() -> void:
	await _check_route("Human", "CheeseChain/Mouse", "Feed mouse", "level_2.tscn", "mice_help")
	await _check_route("Ginger", "CheeseChain/Mouse", "Pounce", "level_2_high_water.tscn", "frightened_mouse")
	await _check_route("Ginger", "PotChain/Dog", "Hiss at dog", "level_2_flash_flood.tscn", "startled_dog")
	print("FAILS: %d" % failures)
	quit(failures)
