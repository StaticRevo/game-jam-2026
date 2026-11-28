class_name FeedKittenNudge
extends StoryNudge
## StoryNudge for the hungry kitten. Before: it breathes and says "Mew?" when
## you come close. When fed: hearts and a happy hop, then it trots off
## (it "follows you" to the next level). Rewind-safe.

@export var leave_offset: Vector2 = Vector2(140, 0)
@export var leave_time: float = 1.4
@export var bubble_text: String = "Mew?"
@export var bubble_distance: float = 70.0

var _t := 0.0
var _bubble: Label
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
	if _body:
		_body.scale.y = 1.0 if has_fired else 1.0 + sin(_t * 3.0) * 0.06  # breathing
	var near := false
	if not has_fired:
		for c in get_tree().get_nodes_in_group("playable_character"):
			if InteractionZone.is_active_character(c) and c.global_position.distance_to(global_position) < bubble_distance:
				near = true
	_bubble.modulate.a = move_toward(_bubble.modulate.a, 1.0 if near else 0.0, delta * 4.0)
	_bubble.position.y = -28 + sin(_t * 4.0) * 1.5


func _reaction_steps() -> Array:
	var steps := super()
	var base := position
	var up := base + Vector2(0, -8)
	var away := base + leave_offset
	steps.append(Sequence.step(0.0, [], func(): StoryFX.hearts(self)))
	for i in 2:
		steps.append(Sequence.step(0.12, [track_from(self, ^"position", base, up, 0.12, Tween.TRANS_QUAD, Tween.EASE_OUT)]))
		steps.append(Sequence.step(0.12, [track_from(self, ^"position", up, base, 0.12, Tween.TRANS_QUAD, Tween.EASE_IN)]))
	steps.append(Sequence.step(0.0, [], _face_away))
	steps.append(Sequence.step(leave_time, [
		track_from(self, ^"position", base, away, leave_time),
		track_from(self, ^"modulate:a", 1.0, 0.0, leave_time, Tween.TRANS_QUAD, Tween.EASE_IN),
	], Callable(), hide))
	return steps


func _face_away() -> void:
	var info := get_node_or_null("Info")
	if info: info.hide()
	if _body and leave_offset.x != 0.0:
		_body.scale.x = signf(leave_offset.x)
