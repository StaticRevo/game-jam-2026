class_name HazardZone
extends Area2D
## Water, swamp, pits, thorns: if a character falls in, the level restarts.
## Add a CollisionShape2D covering the water (and one under the whole level
## as a safety net for falling off the map).

const RestartLevel = preload("res://scripts/interactables/level_restart.gd")

signal character_fell(body: Node2D)

## Which characters it affects.
@export var affects_human: bool = true
@export var affects_ginger: bool = true
## Short pause before restarting, so the player sees the splash.
@export var restart_delay: float = 0.4

var _triggered: bool = false


func _ready() -> void:
	set_collision_mask_value(1, true)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _triggered:
		return
	var hit := (affects_human and body.is_in_group("human")) or (affects_ginger and body.is_in_group("ginger"))
	if not hit:
		return
	_triggered = true
	character_fell.emit(body)
	if restart_delay > 0.0:
		await get_tree().create_timer(restart_delay).timeout
	RestartLevel.restart(get_tree())
