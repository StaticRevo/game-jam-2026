extends Area2D

const Rewind = preload("res://scripts/rewind/rewind_manager.gd")

signal operated(character: CharacterBody2D)

@export var mechanism: StaticBody2D
var is_operated := false

func rewind_properties() -> Array:
	return [&"is_operated"]

func _ready() -> void:
	if mechanism != null:
		var manager := Rewind.find_in(self)
		if manager != null:
			manager.register(mechanism, [&"process_mode"])

func interaction_hint() -> String:
	return "Pull lever"

func can_interact(character: CharacterBody2D) -> bool:
	return character.is_in_group(&"human") and not is_operated

func interact(character: CharacterBody2D) -> void:
	if Rewind.blocks_events(self) or not can_interact(character):
		return
	is_operated = true
	$Handle.rotation = PI / 4.0
	if mechanism != null:
		mechanism.process_mode = Node.PROCESS_MODE_DISABLED
		mechanism.hide()
	operated.emit(character)
