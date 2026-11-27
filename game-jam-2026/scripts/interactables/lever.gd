extends Area2D

signal operated(character: CharacterBody2D)

@export var mechanism: StaticBody2D

var is_operated: bool = false

func interaction_hint() -> String:
	return "Pull lever"

func can_interact(character: CharacterBody2D) -> bool:
	return character.is_in_group(&"human") and not is_operated

func interact(character: CharacterBody2D) -> void:
	if not can_interact(character):
		return

	is_operated = true
	$Handle.rotation = PI / 4.0
	if is_instance_valid(mechanism):
		mechanism.process_mode = Node.PROCESS_MODE_DISABLED
		mechanism.hide()
	operated.emit(character)
