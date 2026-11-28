class_name StoryNudge
extends ChainLink
## A chain link that changes the story's chances when it fires.
## Put it in a chain (add it to another link's next_links) or give it an
## InteractionZone child. No code needed: set it up in the Inspector.
##
## "Who does it matters": set ginger_amount / human_amount to give a
## different effect depending on which character did the action.
## Rewind-safe: rewinding (T) to before it fired takes the choice back.

@export var event: String = "kitten_helps"
## Used when nobody in particular did it (or the matching amount below is 0).
@export_range(-1.0, 1.0, 0.05) var amount: float = 0.2
@export_range(-1.0, 1.0, 0.05) var ginger_amount: float = 0.0
@export_range(-1.0, 1.0, 0.05) var human_amount: float = 0.0
## Line for the "Because of you..." recap. Empty = not shown.
@export var recap_line: String = ""
@export var ginger_recap_line: String = ""
@export var human_recap_line: String = ""
## Little butterfly that flutters off so the player knows it mattered.
@export var show_butterfly: bool = true

## Who did it: &"ginger", &"human" or &"" (remembered for rewind).
var actor: StringName = &""


func rewind_properties() -> Array:
	return super() + [&"actor"]


func restore_rewind_state(state: Array) -> void:
	super(state)
	_sync_choice()


func _reaction_steps() -> Array:
	actor = StoryState.last_actor
	return [Sequence.step(0.0, [], _apply_choice)]


func _apply_choice() -> void:
	StoryState.clear_choice(_choice_id())  # a re-used (not one-shot) link replaces its old choice
	_sync_choice()
	if show_butterfly:
		ButterflySignal.spawn(self)


## Makes StoryState match whether this link has fired (used after rewinds too).
func _sync_choice() -> void:
	var id := _choice_id()
	if not has_fired:
		StoryState.clear_choice(id)
		return
	var a := amount
	var line := recap_line
	if actor == &"ginger" and ginger_amount != 0.0:
		a = ginger_amount
		if ginger_recap_line != "": line = ginger_recap_line
	elif actor == &"human" and human_amount != 0.0:
		a = human_amount
		if human_recap_line != "": line = human_recap_line
	if not StoryState.has_choice(id):
		StoryState.set_choice(id, event, a, line)


func _choice_id() -> String:
	var scene := get_tree().current_scene if is_inside_tree() else null
	var where := String(scene.scene_file_path) + ":" if scene else ""
	return where + String(scene.get_path_to(self) if scene else name)


## Helper for subclasses: a track with an explicit start value, so steps that
## move the same property one after another chain up correctly.
static func track_from(target: Object, property: NodePath, from: Variant, to: Variant, duration: float,
		transition := Tween.TRANS_LINEAR, ease_type := Tween.EASE_IN_OUT) -> Dictionary:
	var t := Sequence.track(target, property, to, duration, transition, ease_type)
	t.from = from
	return t
