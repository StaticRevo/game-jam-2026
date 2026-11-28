extends SceneTree
var fails := 0
func check(c, m):
	print(("PASS " if c else "FAIL ") + m)
	if not c: fails += 1
func frames(n):
	for i in n: await physics_frame
func _initialize(): _run.call_deferred()
func _run():
	change_scene_to_file("res://scenes/level_1.tscn"); await frames(20)
	var l = current_scene
	var sc = l.get_node("StoryChoices")
	l.cheese_finished = true; l.pot_finished = true
	var dog: Node2D = l.get_node("PotChain/Dog"); dog.position = Vector2(1070, 404.1875)
	l.active = l.human; l.human.position = dog.position + Vector2(-10, -5)
	check(sc.prompt_for(l.human).get("label", "") == "Pet dog", "human sees Pet dog")
	l.active = l.ginger; l.ginger.position = dog.position + Vector2(-10, -5)
	check(sc.prompt_for(l.ginger).get("label", "") == "Hiss at dog", "ginger sees Hiss at dog")
	check(sc.choose(l.human), "human pets the dog")
	await frames(30)
	check(StoryState.happens("dog_follows") and sc.next_scene.ends_with("level_2.tscn"), "pet -> dog follows, normal Level 2")
	check(sc.prompt_for(l.human).is_empty(), "one choice per run")
	l.continue_campaign(sc.next_scene)
	await frames(400)
	var l2 = current_scene
	check(l2.get_node("StoryChoices").dog_on_pedal() and l2._pedal_held(), "Level 2: the dog holds the orange pedal")
	print("FAILS: %d" % fails)
	quit(fails)
