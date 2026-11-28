extends Area2D
## Simple lever used by Developer 1's demo course in game.tscn.
## (Developer 2's chain lever is lever.gd / lever.tscn; this one keeps the old
## "Area2D + mechanism" setup working after the merge.)
## Human only. Pulling it flips the Handle, then opens the mechanism:
## if the mechanism is a ChainLink it is triggered, otherwise it slides up and stops blocking.

@export var mechanism: NodePath
@export var open_offset: Vector2 = Vector2(0, -60)
@export var hint_text: String = "Pull lever"

var is_pulled: bool = false


func _ready() -> void:
	add_to_group("interactable")


func can_interact(character: Node) -> bool:
	return character.is_in_group("human") and not is_pulled


func interaction_hint() -> String:
	return hint_text


func interact(character: Node) -> void:
	if not can_interact(character):
		return
	is_pulled = true
	var tween := create_tween()
	var handle := get_node_or_null("Handle") as Node2D
	if handle != null:
		tween.tween_property(handle, "rotation", -handle.rotation, 0.2)
	await tween.finished if handle != null else get_tree().process_frame
	var target := get_node_or_null(mechanism)
	if target == null:
		return
	if target.has_method("trigger"):
		target.trigger()
		return
	if target is Node2D:
		var open := create_tween()
		open.tween_property(target, "position", target.position + open_offset, 0.5) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await open.finished
		for shape in target.find_children("*", "CollisionShape2D", true, false):
			shape.set_deferred("disabled", true)
