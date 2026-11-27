class_name ButterflySignal
extends Node2D
## A tiny butterfly that flutters up and fades out. Placeholder art for the
## artist to replace (swap the polygons for a Sprite2D/AnimatedSprite2D).

const COLOR := Color(1.0, 0.65, 0.2)


static func spawn(at: Node2D) -> void:
	if at == null or not at.is_inside_tree():
		return
	var b := ButterflySignal.new()
	b.global_position = at.global_position + Vector2(0, -12)
	b.z_index = 50
	at.get_tree().current_scene.add_child(b)


func _ready() -> void:
	for side in [-1, 1]:
		var wing := Polygon2D.new()
		wing.polygon = PackedVector2Array([Vector2.ZERO, Vector2(5 * side, -4), Vector2(4 * side, 3)])
		wing.color = COLOR
		add_child(wing)
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "position", position + Vector2(randf_range(-20, 20), -48), 1.4).set_trans(Tween.TRANS_SINE)
	t.tween_property(self, "modulate:a", 0.0, 1.4).set_delay(0.3)
	var flap := create_tween().set_loops(6)
	flap.tween_property(self, "scale:x", 0.3, 0.1)
	flap.tween_property(self, "scale:x", 1.0, 0.1)
	t.chain().tween_callback(queue_free)
