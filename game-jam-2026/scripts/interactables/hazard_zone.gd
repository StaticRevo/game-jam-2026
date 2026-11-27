class_name HazardZone
extends Area2D
## Water, swamp, pits, thorns: kills each playable character that enters.
## Add a CollisionShape2D covering the water (and one under the whole level
## as a safety net for falling off the map).

const Life = preload("res://scripts/characters/character_life.gd")
const RestartLevel = preload("res://scripts/interactables/level_restart.gd")

const Rewind = preload("res://scripts/rewind/rewind_manager.gd")

signal character_fell(body: Node2D)

## Which characters it affects.
@export var affects_human: bool = true
@export var affects_ginger: bool = true
## Restart delay for legacy debug stand-ins without the character death API.
@export var restart_delay: float = 0.4

var _triggered: bool = false
var _remaining := 0.0


const Contacts = preload("res://scripts/rewind/rewind_contacts.gd")
var _contacts := Contacts.new()

func _ready() -> void:
	set_collision_mask_value(1, true)


func _on_body_entered(body: Node2D) -> void:
	if Rewind.blocks_events(self) or not Life.is_alive(body):
		return
	var hit := (affects_human and body.is_in_group("human")) or (affects_ginger and body.is_in_group("ginger"))
	if not hit:
		return
	if body.has_method(&"die"):
		body.die()
		character_fell.emit(body)
	elif not _triggered:
		_triggered = true
		character_fell.emit(body)
		_remaining = restart_delay

func _physics_process(delta: float) -> void:
	if not Rewind.blocks_contacts(self):
		for body in _contacts.entered(self):
			_on_body_entered(body)
	if not _triggered or Rewind.blocks_events(self):
		return
	_remaining -= delta
	if _remaining <= 0.0:
		RestartLevel.restart(get_tree())

func rewind_properties() -> Array:
	return [&"_contacts:contacts", &"_triggered", &"_remaining"]
