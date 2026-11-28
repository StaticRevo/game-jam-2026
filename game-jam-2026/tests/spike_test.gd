extends SceneTree
## Spikes hurt the player and push them back; enough hits kill.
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
	var spikes: Node2D = l.get_node("Platforming/Spikes1")
	var h = l.human
	var before: float = h.health
	h.global_position = spikes.global_position + Vector2(0, -12)
	await frames(10)
	check(h.health < before, "spikes hurt (%.0f -> %.0f)" % [before, h.health])
	check(absf(h.global_position.x - spikes.global_position.x) > 20, "pushed off the spikes")
	print("FAILS: %d" % fails)
	quit(fails)
