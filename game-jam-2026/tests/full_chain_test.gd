extends SceneTree
var fails := 0
func check(c, m):
	print(("PASS " if c else "FAIL ") + m)
	if not c: fails += 1
func frames(n):
	for i in n: await physics_frame
func _initialize(): _run.call_deferred()

func _run():
	# Level 1: Ginger hisses at the dog -> barrel tips -> flood
	change_scene_to_file("res://scenes/level_1.tscn"); await frames(20)
	var l = current_scene
	l.cheese_finished = true; l.pot_finished = true
	var dog: Node2D = l.get_node("PotChain/Dog"); dog.position = Vector2(1070, 404.1875)
	l.active = l.ginger; l.ginger.position = dog.position + Vector2(-10, -5)
	check(l.get_node("StoryChoices").choose(l.ginger), "ginger hisses at the dog")
	await frames(60)
	check(StoryState.happens("startled_dog"), "startled dog recorded")
	l.continue_campaign(l.get_node("StoryChoices").next_scene)
	await frames(30)
	check(current_scene.scene_file_path.ends_with("level_2_flash_flood.tscn"), "hiss -> Flash Flood Level 2: %s" % current_scene.scene_file_path)

	# Level 2: lost owlet, human helps
	await frames(400)
	var l2 = current_scene
	var sc2 = l2.get_node("StoryChoices")
	var owlet: Node2D = l2.get_node("Owlet")
	check(owlet.visible, "owlet is on the east bank")
	l2.active = l2.human; l2.human.global_position = owlet.global_position + Vector2(-12, 0)
	check(l2.puzzle_interaction_prompt().get("label", "") == "Lift to branch", "human prompt: Lift to branch")
	l2.active = l2.ginger; l2.ginger.global_position = owlet.global_position + Vector2(-12, 0)
	check(l2.puzzle_interaction_prompt().get("label", "") == "Chase", "ginger prompt: Chase")
	sc2.choose_owlet(true)
	await frames(120)
	check(StoryState.happens("owl_helps") and not owlet.visible, "owlet back on its branch")

	# Level 3: the mother owl waits on the tower bell (shortcut)
	change_scene_to_file("res://scenes/level_3.tscn"); await frames(30)
	var l3 = current_scene
	var busy := false
	for i in 600:
		await physics_frame
		if not l3.reaction_caption.is_empty(): busy = true
		if busy and l3.reaction_caption.is_empty(): break
	check(busy, "level 3 opening shot played")
	await frames(10)
	check(l3.owl_bell and l3.has_node("Machines/BellOwl"), "mother owl waits on the bell")
	check(l3.human.is_active, "play resumes")

	# Level 3 again, owlet chased: extra guard
	StoryState.clear_choice("l2_owlet")
	StoryState.set_choice("l2_owlet", "owl_angry", 1.0, "Ginger chased a lost owlet. Its cries woke an extra guard in the Sky Ruins.")
	StoryState._rolled.clear()
	StoryState._level_id = "level_2"  # pretend we came from Level 2 again
	change_scene_to_file("res://scenes/level_3.tscn"); await frames(30)
	l3 = current_scene
	check(l3.get_node_or_null("Encounter/AngryOwlGuard") != null and l3.get_node_or_null("Encounter/RuinsGuard1") != null, "chased owlet: extra guard + normal guard")
	await frames(300)
	check(l3.reaction_caption.is_empty(), "play resumes after angry-owl shot")
	var missed: Array = l3.get_node("StoryChoices").missed_lines()
	check(missed.has("What if you had helped the lost owlet?"), "what-if for owlet: %s" % [missed])
	l3.final_gate_open = true
	l3.active = l3.human
	l3.human.global_position = l3.get_node("Exit").global_position
	await frames(150)
	check(l3.find_child("BecauseOfYou", true, false) != null, "end-of-game Because of you card")
	print("recap: ", StoryState.recap())
	print("FAILS: %d" % fails)
	quit(fails)
