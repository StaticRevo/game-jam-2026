extends Area2D

const Rewind = preload("res://scripts/rewind/rewind_manager.gd")
const Sequence = preload("res://scripts/rewind/rewind_sequence.gd")
var _fall := Sequence.new()

signal knocked_over(character: CharacterBody2D)

var is_knocked_over: bool = false

func interaction_hint() -> String:
	return "Knock over flowerpot"

func can_interact(character: CharacterBody2D) -> bool:
	return character.is_in_group(&"ginger") and not is_knocked_over

func interact(character: CharacterBody2D) -> void:
	if Rewind.blocks_events(self) or not can_interact(character):
		return

	is_knocked_over = true
	var direction := -1.0 if character.global_position.x > global_position.x else 1.0
	_fall.start([Sequence.step(0.25, [
		Sequence.track($Pot, ^"rotation", direction * PI / 2.0, 0.25, Tween.TRANS_QUAD),
	], Callable(), knocked_over.emit.bind(character))])

func _physics_process(delta: float) -> void:
	_fall.advance(delta)

func rewind_properties() -> Array:
	return [&"is_knocked_over"]

func capture_rewind_state() -> Array:
	return _fall.capture()

func restore_rewind_state(state: Array) -> void:
	_fall.restore(state)
