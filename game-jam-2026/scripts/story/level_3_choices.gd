extends "res://scripts/story/level_2_choices.gd"
## Level 3 (Sky Ruins) reacts to the owlet choice from Level 2:
##   "owl_helps": the owlet's mother perches on the high switch and flips it
##                for you (with the fed mice doing the low one, a kind run
##                only needs the dial, the pedal and the bell).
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
		await _owl_flips_switch()
	elif StoryState.happens("owl_angry"):
		var extra := level.get_node_or_null("Encounter/AngryOwlGuard") as Node2D
		if extra != null:
			await _memory(extra, _owl_icon())
	level.set("reaction_caption", "")
	level.set("reaction_focus", null)
	await level.get_tree().process_frame
	level.set("silent_reactions", was_silent)


## The owlet's mother waits beside the high switch on the ledge.
func _perch_owl() -> void:
	var pin := level.get_node("Machines/LoftPin") as Node2D
	perched_owl = preload("res://scripts/story_owl.gd").new()
	perched_owl.name = "SwitchOwl"
	perched_owl.z_index = 4
	level.get_node("Machines").add_child(perched_owl)
	perched_owl.position = pin.position + Vector2(18, -6)
	perched_owl.flip_h = true


## She hops onto the switch, pulls it down, then flies home.
func _owl_flips_switch() -> void:
	var pin := level.get_node("Machines/LoftPin") as Node2D
	level.set("reaction_caption", "memory")
	level.set("reaction_focus", pin)
	perched_owl.set_flying(true)
	var hop := level.create_tween()
	hop.tween_property(perched_owl, "position", pin.position + Vector2(0, -14), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	hop.tween_property(perched_owl, "position", pin.position + Vector2(0, -6), 0.15).set_ease(Tween.EASE_IN)
	await hop.finished
	ReactionJuice.squash(level, pin)
	StoryFX.sparkles(pin, 6)
	level.set("loft_pin", true)
	pin.modulate = Color("#91e5b9")
	await level.get_tree().create_timer(0.4).timeout
	var leave := level.create_tween()
	leave.tween_property(perched_owl, "position", perched_owl.position + Vector2(380, -240), 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	leave.tween_callback(perched_owl.queue_free)
	await level.get_tree().create_timer(0.5).timeout


func missed_lines() -> Array[String]:
	var out := super()
	if not StoryState.happens("owl_helps"):
		out.append("What if you had helped the lost owlet?")
	return out


func prompt_for(_actor: Node2D) -> Dictionary:
	return {}
