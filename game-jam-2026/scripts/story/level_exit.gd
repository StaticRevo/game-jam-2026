class_name LevelExit
extends Area2D
## Walk into this to go to the next level.

@export_file("*.tscn") var next_scene: String = ""
## Only the character the player is controlling can use the exit.
@export var active_character_only: bool = true

var _used := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if _used or next_scene == "" or not body.is_in_group("playable_character"):
		return
	if active_character_only and not InteractionZone.is_active_character(body):
		return
	_used = true
	get_tree().change_scene_to_file.call_deferred(next_scene)
