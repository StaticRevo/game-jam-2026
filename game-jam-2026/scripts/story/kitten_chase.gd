class_name KittenChase
extends Node2D
## In a later level: when the player comes close, the kitten you fed dashes
## at the mouse and the mouse runs off. Put the kitten and a "Mouse" child
## (just art, not a real enemy) under this node, inside a StoryConditional.

@export var trigger_distance: float = 120.0
@export var chase_distance: float = 90.0

var _done := false
@onready var kitten: Node2D = $Kitten
@onready var mouse: Node2D = $Mouse
@onready var info: CanvasItem = get_node_or_null("Info")


func _ready() -> void:
	if info: info.hide()


func _physics_process(_delta: float) -> void:
	if _done:
		return
	for c in get_tree().get_nodes_in_group("playable_character"):
		if InteractionZone.is_active_character(c) and c.global_position.distance_to(mouse.global_position) < trigger_distance:
			_done = true
			_chase()
			return


func _chase() -> void:
	StoryFX.hop(kitten, 6.0, 1)
	var t := create_tween().set_parallel(true)
	t.tween_property(kitten, "position", kitten.position + Vector2(chase_distance, 0), 0.7).set_delay(0.25)
	t.tween_property(mouse, "position", mouse.position + Vector2(chase_distance + 120, 0), 0.9).set_delay(0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(mouse, "modulate:a", 0.0, 0.4).set_delay(0.8)
	if info:
		info.modulate.a = 0.0
		info.show()
		t.tween_property(info, "modulate:a", 1.0, 0.4).set_delay(0.9)
	await t.finished
	mouse.hide()
	StoryFX.hearts(kitten, 2)
