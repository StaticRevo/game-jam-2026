class_name LevelHint
extends Node
## Replaces the HUD's default hint line with this level's own hints.
## The "[E] ..." prompt near objects still shows as normal.
## (Runs after the HUD each frame, so Dev 1's HUD script is untouched.)

@export var ginger_hint: String = ""
@export var human_hint: String = ""


func _ready() -> void:
	process_priority = 100


func _process(_delta: float) -> void:
	var lvl := get_tree().current_scene
	if lvl == null:
		return
	var hud = lvl.get("hud")
	var active = lvl.get("active_character")
	if hud == null or active == null:
		return
	var label = hud.get("hint")
	if label == null or String(label.text).begins_with("[E]"):
		return
	var text := ginger_hint if active.is_in_group("ginger") else human_hint
	if text != "":
		label.text = text
