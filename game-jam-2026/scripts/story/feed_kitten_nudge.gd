class_name FeedKittenNudge
extends StoryNudge
## StoryNudge for the hungry kitten. Before: it breathes and says "Mew?" when
## you come close. When fed: hearts and a happy hop, then it trots off
## (it "follows you" to the next level).

@export var leave_offset: Vector2 = Vector2(140, 0)
@export var leave_time: float = 1.4
@export var bubble_text: String = "Mew?"
@export var bubble_distance: float = 70.0

var _t := 0.0
var _bubble: Label
var _fed := false
@onready var _body: Node2D = get_node_or_null("Body")


func _ready() -> void:
	_bubble = Label.new()
	_bubble.text = bubble_text
	_bubble.add_theme_font_size_override("font_size", 8)
	_bubble.position = Vector2(-10, -28)
	_bubble.modulate.a = 0.0
	add_child(_bubble)


func _process(delta: float) -> void:
	_t += delta
	if _body and not _fed:
		_body.scale.y = 1.0 + sin(_t * 3.0) * 0.06  # breathing
	var near := false
	if not _fed:
		for c in get_tree().get_nodes_in_group("playable_character"):
			if InteractionZone.is_active_character(c) and c.global_position.distance_to(global_position) < bubble_distance:
				near = true
	_bubble.modulate.a = move_toward(_bubble.modulate.a, 1.0 if near else 0.0, delta * 4.0)
	_bubble.position.y = -28 + sin(_t * 4.0) * 1.5


func _react() -> void:
	_fed = true
	super()
	if _body: _body.scale.y = 1.0
	StoryFX.hearts(self)
	await StoryFX.hop(self).finished
	var info := get_node_or_null("Info")
	if info: info.hide()
	if _body and leave_offset.x != 0.0:
		_body.scale.x = signf(leave_offset.x)
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "position", position + leave_offset, leave_time)
	t.tween_property(self, "modulate:a", 0.0, 0.5).set_delay(leave_time - 0.5)
	await t.finished
	hide()
