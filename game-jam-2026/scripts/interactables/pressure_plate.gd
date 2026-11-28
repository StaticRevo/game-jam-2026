class_name PressurePlate
extends ChainLink
## Triggers when something heavy enough lands on it.
## Needs an Area2D child called "Detector" (with a CollisionShape2D).
## Optional child "Plate" (the visual) sinks a little when pressed.

## Bodies in any of these groups press the plate.
@export var pressed_by_groups: Array[StringName] = [&"pushable", &"human"]
@export var sink_distance: float = 4.0


const Life = preload("res://scripts/characters/character_life.gd")
const Contacts = preload("res://scripts/rewind/rewind_contacts.gd")
var _contacts := Contacts.new()

func _ready() -> void:
	var detector := get_node_or_null("Detector") as Area2D
	if detector == null:
		push_warning("%s: PressurePlate needs an Area2D child called Detector" % name)
		return
	detector.set_collision_mask_value(1, true)


func rewind_properties() -> Array:
	return super.rewind_properties() + [&"_contacts:contacts"]

func _physics_process(delta: float) -> void:
	var detector := get_node_or_null("Detector") as Area2D
	if detector != null and not Rewind.blocks_contacts(self):
		for body in _contacts.entered(detector):
			_body_entered(body)
	super._physics_process(delta)

func _body_entered(body: Node2D) -> void:
	if not Life.is_alive(body):
		return
	for group in pressed_by_groups:
		if body.is_in_group(group):
			trigger()
			return


func _reaction_steps() -> Array:
	var plate := get_node_or_null("Plate") as Node2D
	if plate == null:
		return []
	return [Sequence.step(0.1, [Sequence.track(plate, ^"position:y", plate.position.y + sink_distance, 0.1)])]
