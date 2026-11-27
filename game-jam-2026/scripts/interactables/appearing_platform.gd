class_name AppearingPlatform
extends ChainLink
## The rainbow: invisible and not solid until triggered, then fades in and becomes walkable.
## Give it a StaticBody2D child for the walkable part.

## How visible it is before it appears (0 = hidden, 0.15 = a faint hint).
@export var hidden_alpha: float = 0.0
@export var fade_time: float = 0.8


func _ready() -> void:
	modulate.a = hidden_alpha
	set_solid(false)


func _react() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, fade_time)
	set_solid(true)
	await tween.finished
