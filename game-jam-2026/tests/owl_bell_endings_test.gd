extends SceneTree
## Owl bell shortcut in Level 3 and the three Sky Home endings.
var fails := 0
func check(c, m):
	print(("PASS " if c else "FAIL ") + m)
	if not c: fails += 1
func _initialize(): _run.call_deferred()

func _level3(owl: String) -> Node:
	StoryState.reset_all()
	StoryState._level_id = "level_2"
	if owl != "":
		StoryState.set_choice("l2_owlet", owl, 1.0, "test")
	change_scene_to_file("res://scenes/level_3.tscn")
	await create_timer(4.0).timeout
	return current_scene

func _run():
	var l = await _level3("owl_helps")
	await create_timer(3.0).timeout
	check(l.loft_pin and not l.ground_pin, "saved owlet: mother owl flipped only the high switch")
	check(l.reaction_caption.is_empty(), "owl scene finished, player can move")
	l.first_bridge_open = true
	l.active = l.human
	l.human.position = l.get_node("Machines/Bell").position + Vector2(-10, 0)
	l._interact()
	await create_timer(1.0).timeout
	check(not l.second_bridge_open, "bell still needs the rest of the puzzle (no shortcut)")
	l.ground_pin = true; l.route = 3
	l._raise_skybridge()
	await create_timer(12.0).timeout
	check(l.second_bridge_open, "bell cinematic raises the skybridge")
	var up := 0
	for c in l.get_node("Platforming").get_children():
		if c is AnimatableBody2D and c.get_meta(&"crossing", 0) == 2 and c.visible and c.collision_layer == 1 and is_equal_approx(c.modulate.a, 1.0):
			up += 1
	check(up == 3, "all 3 stepping platforms rose and are solid (%d)" % up)

	var route = l.get_node("SideTrail") if l.has_node("SideTrail") else null
	for c in l.get_children():
		if c.get_script() != null and c.get_script().resource_path.ends_with("chain_route.gd"): route = c
	check(route != null and route.locked(), "owl only: Bell tower shortcut still locked")
	StoryState.set_choice("l1_mouse", "mice_help", 1.0, "t")
	check(not route.locked(), "mouse fed + owl saved: Bell tower shortcut unlocked")

	l = await _level3("")
	for c in l.get_children():
		if c.get_script() != null and c.get_script().resource_path.ends_with("chain_route.gd"): route = c
	check(route.locked() and not route.can_interact(l.active), "no kind choices: can't ring the little bell")
	check(not l.loft_pin, "no owl choice: high switch still off")
	l.first_bridge_open = true
	l.active = l.human
	l.human.position = l.get_node("Machines/DrainPin").position + Vector2(-8, 0)
	check(l.puzzle_interaction_prompt().get("label", "") == "Ginger only", "human near switch is told it's Ginger only")
	l._interact()
	check(not l.ground_pin and "Ginger" in l.hint, "human can't flip the switch, gets a hint")

	var Home = load("res://scripts/sky_home.gd")
	check(Home.ending_for(3) == "full" and Home.ending_for(2) == "full", "2+ kind: Full House")
	check(Home.ending_for(1) == "home" and Home.ending_for(0) == "home", "mixed: Home")
	check(Home.ending_for(-1) == "empty", "more unkind: Empty House")
	StoryState.reset_all()
	for e in ["mice_help", "dog_follows", "owl_helps"]:
		StoryState.set_choice("t_" + e, e, 1.0, "")
	change_scene_to_file("res://scenes/sky_home.tscn")
	await create_timer(6.0).timeout
	var home = current_scene
	check(home.ending == "full" and home.guests.size() == 3, "full house: dog, mouse and owl at home")
	check(home.get_node("Caption/Margin/Rows/Story").text.begins_with("Ending 1 of 3"), "caption names the ending")
	root.get_texture().get_image().save_png("/tmp/end_full.png")
	StoryState.reset_all()
	for e in ["frightened_mouse", "startled_dog"]:
		StoryState.set_choice("t_" + e, e, 1.0, "")
	change_scene_to_file("res://scenes/sky_home.tscn")
	await create_timer(6.0).timeout
	check(current_scene.ending == "empty" and current_scene.guests.is_empty(), "unkind run: empty house, no guests")
	root.get_texture().get_image().save_png("/tmp/end_empty.png")
	print("FAILS: %d" % fails)
	quit()
