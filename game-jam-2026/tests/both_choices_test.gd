extends SceneTree
var fails := 0
func check(c, m):
	print(("PASS " if c else "FAIL ") + m)
	if not c: fails += 1
func frames(n):
	for i in n: await physics_frame
func _initialize(): _run.call_deferred()

func _level1(mouse_by: String, dog_by: String) -> Node:
	StoryState.reset_all()
	change_scene_to_file("res://scenes/level_1.tscn"); await frames(20)
	var l = current_scene
	var sc = l.get_node("StoryChoices")
	l.cheese_finished = true; l.pot_finished = true
	var mouse: Node2D = l.get_node("CheeseChain/Mouse"); mouse.show(); mouse.position = Vector2(455, 411.75)
	var dog: Node2D = l.get_node("PotChain/Dog"); dog.position = Vector2(1070, 404.1875)
	for pair in [[mouse_by, mouse], [dog_by, dog]]:
		if pair[0] == "": continue
		var a = l.human if pair[0] == "human" else l.ginger
		l.active = a
		a.position = pair[1].position + Vector2(-10, -5)
		check(sc.choose(a), "%s chooses on %s" % [pair[0], pair[1].name])
		check(sc.prompt_for(a).is_empty(), "can't choose %s twice" % pair[1].name)
	await frames(10)
	return sc

func _run():
	var sc = await _level1("human", "human")
	check(sc.next_scene.ends_with("/level_2.tscn") and StoryState.happens("mice_help") and StoryState.happens("dog_follows"), "feed + pet: normal Level 2, both helpers")
	sc.get_parent().continue_campaign(sc.next_scene); await frames(400)
	var l2 = current_scene
	check(l2.canopy_home and l2.get_node("StoryChoices").dog_on_pedal(), "Level 2: mouse in place and dog on the pedal")
	sc = await _level1("ginger", "")
	check(sc.next_scene.ends_with("level_2_high_water.tscn"), "pounce only: High Water")
	sc = await _level1("ginger", "ginger")
	check(sc.next_scene.ends_with("level_2_flash_flood.tscn"), "pounce + hiss: Flash Flood (worst wins)")
	sc = await _level1("human", "ginger")
	check(sc.next_scene.ends_with("level_2_flash_flood.tscn") and StoryState.happens("mice_help"), "feed + hiss: Flash Flood, mice still help")
	sc = await _level1("", "")
	check(sc.next_scene.is_empty(), "no choice yet: exit waits")
	print("FAILS: %d" % fails)
	quit(fails)
