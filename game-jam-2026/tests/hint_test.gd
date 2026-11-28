extends SceneTree
## Less hand-holding: only the goal shows until the player is stuck.
var fails := 0
func check(c, m):
	print(("PASS " if c else "FAIL ") + m)
	if not c: fails += 1
func frames(n):
	for i in n: await physics_frame
func _initialize(): _run.call_deferred()
func _run():
	for p in ["res://scenes/level_1.tscn"]:
		change_scene_to_file(p); await frames(30)
		var l = current_scene
		var card: Label = l.get_node("HUD/Card/Rows/Objective")
		check(card.text == l.level_goal, "%s shows only the goal: %s" % [p.get_file(), card.text])
		l._hint_since -= 50.0
		await frames(3)
		check(card.text.begins_with("Hint: "), "after being stuck a hint shows: " + card.text)
		var shown := 0
		for label in l.find_children("*", "Label", true, false):
			if label.get_parent().name in ["Wayfinding", "Scenery", "Sluice"] and label.visible: shown += 1
		check(shown <= 1, "name labels hidden (%d visible)" % shown)
	print("FAILS: %d" % fails)
	quit(fails)
