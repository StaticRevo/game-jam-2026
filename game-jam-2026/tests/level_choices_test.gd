extends SceneTree
var fails := 0
func check(c, m):
	print(("PASS " if c else "FAIL ") + m)
	if not c: fails += 1
func frames(n):
	for i in n: await physics_frame
func _initialize(): _run.call_deferred()

func _level1(mouse_by: String, dog_by: String) -> void:
	change_scene_to_file("res://scenes/level_1.tscn"); await frames(20)
	var l = current_scene
	var sc = l.get_node("StoryChoices")
	l.cheese_finished = true
	l.pot_finished = true
	var mouse: Node2D = l.get_node("CheeseChain/Mouse"); mouse.show(); mouse.position = Vector2(455, 411.75)
	var dog: Node2D = l.get_node("PotChain/Dog"); dog.position = Vector2(1070, 404.1875)
	for pair in [[mouse_by, mouse], [dog_by, dog]]:
		if pair[0] == "": continue
		var a = l.human if pair[0] == "human" else l.ginger
		l.active = a
		a.position = pair[1].position + Vector2(-10, -5)
		var p: Dictionary = l.puzzle_interaction_prompt()
		check(p.get("target") == pair[1], "level 1 prompt '%s' on %s" % [p.get("label", ""), pair[1].name])
		check(sc.choose(a), "choice made by " + pair[0])
		check(l.puzzle_interaction_prompt().is_empty() or l.puzzle_interaction_prompt().get("target") != pair[1], "can't choose twice")
	await frames(60)

func _level2(test_choice: int = 0) -> Node:
	var packed: PackedScene = load("res://scenes/level_2.tscn")
	var l = packed.instantiate()
	l.get_node("StoryChoices").test_choices = test_choice
	var old = current_scene
	root.add_child(l); current_scene = l
	if old: old.queue_free()
	await frames(200)
	return l

func _run():
	await _level1("human", "human")
	check(StoryState.happens("mice_help") and StoryState.happens("dog_follows"), "both good -> both helpers")
	var l2 = await _level2()
	var sc2 = l2.get_node("StoryChoices")
	check(l2.canopy_home, "easy: ledge mouse already home")
	check(sc2.dog_on_pedal() and l2._pedal_held(), "easy: dog holds the pedal")
	l2.notes = 3
	check(l2.campaign_objective(l2.human, "Hold the orange pedal with the human. Send Ginger into the mouse passage.").begins_with("The dog"), "dog hint text")
	check(StoryState.recap().size() == 2, "recap has 2 lines: %s" % [StoryState.recap()])

	await _level1("ginger", "")
	check(not StoryState.happens("mice_help") and not StoryState.happens("dog_follows"), "ginger pounce -> no helpers")
	check(StoryState.recap().size() == 1 and "pounced" in StoryState.recap()[0], "bad recap line")
	l2 = await _level2()
	check(not l2.canopy_home and not l2.get_node("StoryChoices").dog_on_pedal(), "hard: no help")

	await _level1("", "human")
	l2 = await _level2()
	check(not l2.canopy_home and l2._pedal_held(), "medium: dog only")
	# restart level 2 keeps the same choices
	l2.get_tree().reload_current_scene(); await frames(200)
	check(current_scene.get_node("StoryChoices").dog_follows, "restart keeps choices")

	for tc in [[1, true, true], [2, true, false], [3, false, true], [4, false, false]]:
		l2 = await _level2(tc[0])
		var s = l2.get_node("StoryChoices")
		check(s.mice_help == tc[1] and s.dog_follows == tc[2], "test option %d" % tc[0])
	print("FAILS: %d" % fails)
	quit(fails)
