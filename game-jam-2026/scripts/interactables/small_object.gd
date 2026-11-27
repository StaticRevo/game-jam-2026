extends Area2D

signal knocked_over(character: CharacterBody2D)

var is_knocked_over: bool = false

func interaction_hint() -> String:
	return "Knock over flowerpot"

func can_interact(character: CharacterBody2D) -> bool:
	return character.is_in_group(&"ginger") and not is_knocked_over

func interact(character: CharacterBody2D) -> void:
	if not can_interact(character):
		return

	is_knocked_over = true
	var direction := -1.0 if character.global_position.x > global_position.x else 1.0
	var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property($Pot, "rotation", direction * PI / 2.0, 0.25)
	tween.finished.connect(func() -> void: knocked_over.emit(character))
