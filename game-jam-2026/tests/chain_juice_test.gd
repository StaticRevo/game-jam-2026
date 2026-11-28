extends SceneTree
## Plays the reworked chain reactions and checks they end where the puzzles need them.
var fails := 0
var shots := []
func check(c, m):
	print(("PASS " if c else "FAIL ") + m)
	if not c: fails += 1
func frames(n):
	for i in n: await physics_frame
func _initialize(): _run.call_deferred()
func _snap(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await process_frame
	root.get_texture().get_image().save_png("/tmp/juice_%s.png" % name)
func _wait_chain(l, flag: String, tag: String, limit := 2400) -> void:
	var n := 0
	var saw_caption := false
	while not l.get(flag) and n < limit:
		await physics_frame
		n += 1
		var box = l.get_node("HUD/StoryLayer/ReactionBox")
		saw_caption = saw_caption or (box.visible and not box.get_node("Line").text.is_empty())
		if n % 25 == 0 and n <= 400: await _snap("%s_%03d" % [tag, n])
	check(l.get(flag), "%s finished in %d frames" % [flag, n])
	check(str(l.reaction_caption).is_empty(), "control returned after " + flag)
	check(saw_caption, "butterfly effect caption shown during " + flag)
	await frames(15)
	check(not l.get_node("HUD/StoryLayer/ReactionBox").visible, "caption clears after " + flag)
func _run():
	change_scene_to_file("res://scenes/level_1.tscn"); await frames(20)
	var l = current_scene
	l._drop_cheese()
	await _wait_chain(l, "cheese_finished", "l1cheese")
	check(l.shelf.position.distance_to(Vector2(570, 424)) < 0.5 and absf(l.shelf.rotation) < 0.01 and l.shelf.collision_layer == 1, "shelf is a bridge")
	l._drop_flowerpot()
	await _wait_chain(l, "pot_finished", "l1pot")
	var gate = l.get_node("PotChain/ExitGate")
	check(gate.collision_layer == 0 and l.log_bridge.visible and l.log_bridge.collision_layer == 1, "gate open + log bridge")
	change_scene_to_file("res://scenes/level_2.tscn"); await frames(20)
	l = current_scene
	l._start_crossing()
	await _wait_chain(l, "bridge_open", "l2bridge")
	var br = l.get_node("Crossing/Bridge")
	check(br.position.distance_to(Vector2(608, 425.5)) < 0.5 and absf(br.rotation) < 0.01 and br.collision_layer == 1, "swamp bridge down")
	check(absf(l.get_node("Terrain/TunnelRoof").position.y - 314.0) < 0.5, "roots lifted")
	l.flow = 1
	await l._guide_mouse(l.get_node("Sluice/BurrowMouse"), Vector2(1360, 410.5), true)
	await l._guide_mouse(l.get_node("Sluice/CanopyMouse"), Vector2(1374, 410.5), false)
	check(not l.boardwalk_open, "mice wait for Ginger to signal")
	l.active = l.ginger
	l.ginger.position = l.get_node("Sluice/CanopyMouse").position
	l._interact()
	await _wait_chain(l, "boardwalk_open", "l2walk")
	var w = l.get_node("Sluice/Boardwalk")
	check(w.position.distance_to(Vector2(1620, 425.5)) < 0.5 and w.collision_layer == 1, "boardwalk up")
	check(l.get_node("Sluice/CanopyMouse").position.distance_to(Vector2(1374, 410.5)) < 13.5, "canopy mouse home")
	await frames(120)
	check(get_nodes_in_group(&"story_fx").size() < 200, "effects cleaned up over time")
	change_scene_to_file("res://scenes/level_3.tscn"); await frames(20)
	l = current_scene
	l._release_wind()
	await _wait_chain(l, "first_bridge_open", "l3wind")
	print("FAILS: %d" % fails)
	quit(fails)
