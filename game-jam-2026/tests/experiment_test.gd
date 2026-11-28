extends SceneTree
## Plays the experimental Level 1 in every way that matters.
var fails := 0
func check(c, m):
	print(("PASS " if c else "FAIL ") + m)
	if not c: fails += 1
func frames(n):
	for i in n: await physics_frame
func _initialize(): _run.call_deferred()
func _snap(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await process_frame
	root.get_texture().get_image().save_png("/tmp/x_%s.png" % name)
func _wait(l, cond: Callable, limit := 1500, tag := "") -> int:
	var n := 0
	while not cond.call() and n < limit:
		await physics_frame
		n += 1
		if tag != "" and n % 30 == 0: await _snap("%s_%03d" % [tag, n])
	return n
func _do(l, who, action: String) -> void:
	l.active = who
	l.call(action)

func _load() -> Node:
	change_scene_to_file("res://scenes/experiment/level_1_x.tscn"); await frames(20)
	return current_scene

func _solve_a(l, tag := "") -> void:
	l.house_crate.position = Vector2(438, 402)
	l.ginger.position = l.house_pot.position + Vector2(10, 4)
	await frames(2)
	_do(l, l.ginger, "_seesaw_chain")
	var n := await _wait(l, func(): return l.chain_a_done, 1500, tag)
	check(l.chain_a_done and l.tall_shelf.collision_layer == 1, "seesaw chain builds the shelf bridge (%d frames)" % n)
	await frames(5)

func _run():
	await _snap("start")
	# 1) Seesaw set up wrong: fizzles and rewinds.
	var l = await _load()
	await _snap("start")
	l.active = l.ginger
	l.ginger.position = l.house_pot.position + Vector2(10, 4)
	await frames(2)
	var p: Dictionary = l.puzzle_interaction_prompt()
	check(p.get("label", "") == "Nudge pot", "Ginger can nudge the house pot")
	_do(l, l.ginger, "_seesaw_chain")
	await _wait(l, func(): return l.reaction_caption.is_empty(), 900, "fail")
	check(not l.chain_a_done and l.house_pot.visible and l.house_pot.position.distance_to(Vector2(368, 259)) < 1.0, "empty seesaw: fizzles, then time rewinds the pot")
	# 2) Seesaw set up right + choices.
	l.active = l.human
	l.human.position = l.mouse.position + Vector2(12, -8); await frames(2)
	check(l.puzzle_interaction_prompt().get("label", "") == "Share crumbs", "human can share crumbs")
	_do(l, l.human, "_mouse_choice")
	await _solve_a(l, "seesaw")
	l.active = l.human
	l.human.position = l.dog.position + Vector2(-20, -5); await frames(2)
	check(l.puzzle_interaction_prompt().get("label", "") == "Pet", "human can pet the dog")
	_do(l, l.human, "_pet_dog")
	l.ginger.position = l.garden_pot.position + Vector2(8, 4); await frames(2)
	_do(l, l.ginger, "_garden_chain")
	var n := await _wait(l, func(): return l.chain_b_done, 1500, "calm")
	check(l.chain_b_done and l.log_bridge.collision_layer == 1 and l.get_node("PotChain/ExitGate").collision_layer == 0, "calm dog chain opens the way (%d frames)" % n)
	check(StoryState.happens("dog_follows") and StoryState.happens("mice_help") and not StoryState.happens("flood"), "best case: dog follows, mice help, no flood")
	# 3) Panicked dog, barrel unguarded -> flood.
	l = await _load()
	await _solve_a(l)
	l.ginger.position = l.garden_pot.position + Vector2(8, 4); await frames(2)
	_do(l, l.ginger, "_garden_chain")
	await _wait(l, func(): return l.chain_b_done, 1800, "panic")
	check(l.flooded and StoryState.happens("flood") and not StoryState.happens("dog_follows"), "panicked dog floods the swamp")
	# 4) Panicked dog, barrel shielded -> no flood.
	l = await _load()
	await _solve_a(l)
	l.garden_crate.position = Vector2(718, 402)
	l.ginger.position = l.garden_pot.position + Vector2(8, 4); await frames(2)
	_do(l, l.ginger, "_garden_chain")
	await _wait(l, func(): return l.chain_b_done, 1800)
	check(not l.flooded and not StoryState.happens("flood") and l.chain_b_done, "crate shields the barrel")
	# 5) Restart keeps nothing, Level 2 gets the right variant.
	l.human.position = Vector2(1350, 399)
	l.active = l.human
	await frames(200)
	check(current_scene.scene_file_path == "res://scenes/level_2.tscn", "goes to the calm Level 2 (%s)" % current_scene.scene_file_path)
	print("FAILS: %d" % fails)
	quit(fails)
