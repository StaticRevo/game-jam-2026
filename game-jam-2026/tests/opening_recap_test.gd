extends SceneTree
var fails := 0
func check(c, m):
	print(("PASS " if c else "FAIL ") + m)
	if not c: fails += 1
func frames(n):
	for i in n: await physics_frame
func _initialize(): _run.call_deferred()

func _run():
	StoryState.reset_all()
	StoryState.set_choice("x_mouse", "mice_help", 1.0, "You shared your crumbs with a hungry mouse, so the swamp mice came to help you.")
	StoryState.set_choice("x_barrel", "flood", 1.0, "The dog knocked over the rain barrel, and the flood ran all the way to the swamp.")
	change_scene_to_file("res://scenes/level_2_flash_flood.tscn")
	await frames(60)
	var l = current_scene
	var saw_bubble := false
	var frozen := false
	for i in 800:
		await physics_frame
		if l.find_child("MemoryBubble", true, false) != null: saw_bubble = true
		if not l.reaction_caption.is_empty(): frozen = true
		if saw_bubble and l.reaction_caption.is_empty() and i > 60: break
	check(saw_bubble, "memory bubble shows the cause")
	check(frozen, "play pauses for the opening shot")
	await frames(30)
	check(l.reaction_caption.is_empty() and l.human.is_active, "play resumes after the opening")
	var sc = l.get_node("StoryChoices")
	var missed: Array = sc.missed_lines()
	check(missed.size() == 2, "missed what-ifs: %s" % [missed])
	l.boardwalk_open = true
	l.human.global_position = l.get_node("Exit").global_position
	await frames(15)
	check(not l.complete, "human waits for Ginger")
	l.ginger.global_position = l.get_node("Exit").global_position
	await frames(240)
	check(l.complete, "level complete")
	var card = l.find_child("BecauseOfYou", true, false)
	check(card != null, "Because of you card shows")
	await frames(400)
	var ev := InputEventAction.new(); ev.action = "interact"; ev.pressed = true
	Input.parse_input_event(ev)
	await frames(60)
	check(l.has_node("TreeClimb"), "recap leads into the tree climb")
	await frames(510)
	check(current_scene != l and current_scene.scene_file_path.ends_with("level_3.tscn"), "continues to level 3: %s" % [current_scene.scene_file_path if current_scene else "none"])
	print("FAILS: %d" % fails)
	quit(fails)
