extends "res://scripts/story/level_2_choices.gd"
## Level 3 (Sky Ruins) reacts to the owlet choice from Level 2:
##   "owl_helps": the owlet's mother nests on the tower bell. Ring it any time
##                and she wakes the old mill: stepping stones and skybridge rise
##                without the switches (a shortcut).
##   "owl_angry": an extra guard patrols near the start.
## At the exit, the "Because of you..." card shows the whole game's story.
## level_3.gd adds this node itself (named StoryChoices).

const GUARD := "Encounter/RuinsGuard1"

var perched_owl: Sprite2D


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
	if StoryState.happens("owl_helps"):
		level.set("owl_bell", true)
		_perch_owl()
	if StoryState.happens("owl_helps") or StoryState.happens("owl_angry"):
		_opening_level_3.call_deferred()


func _opening_level_3() -> void:
	await level.get_tree().create_timer(0.6).timeout
	if not is_instance_valid(level):
		return
	var was_silent: bool = level.get("silent_reactions")
	level.set("silent_reactions", true)  # no caption box: the shot speaks for itself
	if StoryState.happens("owl_helps") and perched_owl != null:
		await _memory(perched_owl, _owl_icon())
	elif StoryState.happens("owl_angry"):
		var extra := level.get_node_or_null("Encounter/AngryOwlGuard") as Node2D
		if extra != null:
			await _memory(extra, _owl_icon())
	level.set("reaction_caption", "")
	level.set("reaction_focus", null)
	await level.get_tree().process_frame
	level.set("silent_reactions", was_silent)


## The owlet's mother waits on top of the tower bell.
func _perch_owl() -> void:
	var bell := level.get_node("Machines/Bell") as Node2D
	perched_owl = preload("res://scripts/story_owl.gd").new()
	perched_owl.name = "BellOwl"
	perched_owl.z_index = 4
	level.get_node("Machines").add_child(perched_owl)
	perched_owl.position = bell.position + Vector2(0, -30)


## Ringing the bell: the mother owl takes off and circles over the water.
func owl_answers_bell() -> void:
	if perched_owl == null:
		return
	StoryFX.exclaim(perched_owl, 22.0)
	perched_owl.set_flying(true)
	var start := perched_owl.position
	var fly := level.create_tween()
	fly.tween_method(func(t: float) -> void:
		perched_owl.position = start + Vector2(140.0 * t, -60.0 * sin(t * PI) - 40.0 * t)
		perched_owl.flip_h = false
	, 0.0, 1.0, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await fly.finished
	# Job done: she heads home over the ruins.
	var leave := level.create_tween()
	leave.tween_property(perched_owl, "position", perched_owl.position + Vector2(420, -260), 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	leave.tween_callback(perched_owl.queue_free)


func missed_lines() -> Array[String]:
	var out := super()
	if not StoryState.happens("owl_helps"):
		out.append("What if you had helped the lost owlet?")
	return out


func prompt_for(_actor: Node2D) -> Dictionary:
	return {}
