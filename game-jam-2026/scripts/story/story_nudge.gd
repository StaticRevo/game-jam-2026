class_name StoryNudge
extends ChainLink
## A chain link that changes the story's chances when it fires.
## Put it in a chain (add it to another link's next_links) or give it an
## InteractionZone child. No code needed: set it up in the Inspector.
##
## "Who does it matters": set ginger_amount / human_amount to give a
## different effect depending on which character did the action.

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


func _react() -> void:
	var a := amount
	var line := recap_line
	if StoryState.last_actor == &"ginger" and ginger_amount != 0.0:
		a = ginger_amount
		if ginger_recap_line != "": line = ginger_recap_line
	elif StoryState.last_actor == &"human" and human_amount != 0.0:
		a = human_amount
		if human_recap_line != "": line = human_recap_line
	StoryState.nudge(event, a, line)
	if show_butterfly:
		ButterflySignal.spawn(self)
