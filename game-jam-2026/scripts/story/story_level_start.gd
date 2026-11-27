class_name StoryLevelStart
extends Node
## Put ONE of these in every level. It tells StoryState a level has started,
## so restarting the level undoes that attempt's choices.

@export var level_id: String = "level_1"
## Tick this only on the very first level/menu to start a fresh game.
@export var new_game: bool = false


func _enter_tree() -> void:
	if new_game and not _is_restart():
		StoryState.reset_all()
	StoryState.begin_level(level_id)


func _is_restart() -> bool:
	return StoryState._level_id == level_id
