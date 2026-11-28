extends "res://scripts/story/level_2_choices.gd"
## Level 3 (Sky Ruins) reacts to the owlet choice from Level 2:
##   "owl_helps": the owlet's mother swoops in and carries off the first guard.
##   "owl_angry": an extra guard patrols near the start.
## At the exit, the "Because of you..." card shows the whole game's story.
## level_3.gd adds this node itself (named StoryChoices).

const GUARD := "Encounter/RuinsGuard1"


func _ready() -> void:
	level.ready.connect(_apply_level_3, CONNECT_ONE_SHOT)


func _apply_level_3() -> void:
	if StoryState.happens("owl_angry"):
		var guard := level.get_node_or_null(GUARD)
		if guard != null:
			var extra: Node2D = guard.duplicate()
			extra.name = "AngryOwlGuard"
			extra.position = guard.position + Vector2(-130, 0)
			guard.get_parent().add_child(extra)
	if StoryState.happens("owl_helps") or StoryState.happens("owl_angry"):
		_opening_level_3.call_deferred()


func _opening_level_3() -> void:
	await level.get_tree().create_timer(0.6).timeout
	if not is_instance_valid(level):
		return
	var was_silent: bool = level.get("silent_reactions")
	level.set("silent_reactions", true)  # no caption box: the shot speaks for itself
	if StoryState.happens("owl_helps"):
		var guard := level.get_node_or_null(GUARD) as Node2D
		if guard != null:
			await _memory(guard, _owl_icon())
			await _owl_carries_off(guard)
	elif StoryState.happens("owl_angry"):
		var extra := level.get_node_or_null("Encounter/AngryOwlGuard") as Node2D
		if extra != null:
			await _memory(extra, _owl_icon())
	level.set("reaction_caption", "")
	level.set("reaction_focus", null)
	await level.get_tree().process_frame
	level.set("silent_reactions", was_silent)


## The mother owl dives, grabs the guard and flies off with it.
func _owl_carries_off(guard: Node2D) -> void:
	level.set("reaction_caption", "memory")
	level.set("reaction_focus", guard)
	guard.process_mode = Node.PROCESS_MODE_DISABLED
	var owl: Sprite2D = preload("res://scripts/story_owl.gd").new()
	owl.z_index = 5
	level.add_child(owl)
	owl.enter_from_offscreen(guard.global_position.y - 120.0, false)
	var start := owl.global_position
	var grab := guard.global_position + Vector2(0, -22)
	var dive := owl.create_tween()
	dive.tween_method(func(t: float) -> void:
		owl.global_position = start.bezier_interpolate(start + Vector2(60, 10), grab + Vector2(-60, -50), grab, t)
	, 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await dive.finished
	ReactionJuice.hitstop(level, 0.08)
	StoryFX.shards(guard, Color(0.55, 0.38, 0.22), 6)
	StoryFX.shake(level, 2.0, 0.2)
	var lift_from := owl.global_position
	var guard_offset := guard.global_position - lift_from
	var gone := lift_from + Vector2(260, -300)
	var away := owl.create_tween()
	away.tween_method(func(t: float) -> void:
		owl.global_position = lift_from.bezier_interpolate(lift_from + Vector2(30, -40), gone + Vector2(-120, 60), gone, t)
		guard.global_position = owl.global_position + guard_offset
		guard.rotation = sin(t * 9.0) * 0.25
	, 0.0, 1.0, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await away.finished
	guard.queue_free()
	owl.queue_free()


func missed_lines() -> Array[String]:
	var out := super()
	if not StoryState.happens("owl_helps"):
		out.append("What if you had helped the lost owlet?")
	return out


func prompt_for(_actor: Node2D) -> Dictionary:
	return {}
