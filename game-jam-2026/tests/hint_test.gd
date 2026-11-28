extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, description: String) -> void:
	print(("PASS " if condition else "FAIL ") + description)
	if not condition:
		failures += 1

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _run() -> void:
	change_scene_to_file("res://scenes/level_1.tscn")
	await scene_changed
	await _frames(8)
	var level = current_scene
	var objective := level.get_node("HUD/Card/Rows/Objective") as Label
	var help := level.get_node("HUD/Card/Rows/Help") as Button
	var controls := level.get_node("HUD/Card/Rows/Controls") as Label
	var card := level.get_node("HUD/Card") as PanelContainer
	_check(objective.text.contains("first crate"), "the first objective directs the player to the crate")
	var collapsed_height := card.size.y
	help.button_pressed = true
	await _frames(6)
	_check(controls.visible and help.text == "Hide controls" and card.size.y > collapsed_height, "controls expand and update the label")
	var back := InputEventKey.new()
	back.keycode = KEY_ESCAPE
	back.pressed = true
	Input.parse_input_event(back)
	await _frames(6)
	_check(not paused and not controls.visible and not help.button_pressed, "Back collapses the panel first")
	_check(help.text == "Show controls" and is_equal_approx(card.size.y, collapsed_height), "the collapsed card takes up its original space")
	help.button_pressed = true
	level._set_gameplay_hud(false)
	level._set_gameplay_hud(true)
	_check(not controls.visible and not help.button_pressed and help.text == "Show controls", "reopening the HUD starts collapsed")
	print("FAILS: %d" % failures)
	quit(failures)
