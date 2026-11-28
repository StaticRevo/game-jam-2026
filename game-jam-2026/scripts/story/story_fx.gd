class_name StoryFX
extends RefCounted
## Little reusable effects for story moments (hearts, shards, hops).


## A few hearts float up from a node.
static func hearts(at: Node2D, count: int = 3) -> void:
	for i in count:
		var h := Polygon2D.new()
		h.polygon = PackedVector2Array([Vector2(0, 3), Vector2(-3, 0), Vector2(-3, -1.5), Vector2(-1.5, -3), Vector2(0, -1.5), Vector2(1.5, -3), Vector2(3, -1.5), Vector2(3, 0)])
		h.color = Color(1.0, 0.4, 0.55)
		h.z_index = 40
		at.get_tree().current_scene.add_child(h)
		h.global_position = at.global_position + Vector2(randf_range(-6, 6), -14)
		var t := h.create_tween().set_parallel(true)
		t.tween_property(h, "global_position", h.global_position + Vector2(randf_range(-10, 10), -26), 0.9).set_delay(i * 0.15)
		t.tween_property(h, "modulate:a", 0.0, 0.5).set_delay(0.45 + i * 0.15)
		t.chain().tween_callback(h.queue_free)


## Small pieces fly out, like something smashing.
static func shards(at: Node2D, col: Color, count: int = 6) -> void:
	for i in count:
		var s := Polygon2D.new()
		s.polygon = PackedVector2Array([Vector2(-2, -1), Vector2(2, -2), Vector2(1, 2)])
		s.color = col
		at.get_tree().current_scene.add_child(s)
		s.global_position = at.global_position
		var dir := Vector2(randf_range(-1, 1), randf_range(-1.2, -0.3)).normalized()
		var t := s.create_tween().set_parallel(true)
		t.tween_property(s, "global_position", s.global_position + dir * randf_range(14, 26) + Vector2(0, 10), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(s, "rotation", randf_range(-6, 6), 0.45)
		t.tween_property(s, "modulate:a", 0.0, 0.3).set_delay(0.35)
		t.chain().tween_callback(s.queue_free)


## A happy little hop. Returns the tween so you can await it.
static func hop(node: Node2D, height: float = 8.0, times: int = 2) -> Tween:
	var base := node.position
	var t := node.create_tween()
	for i in times:
		t.tween_property(node, "position", base + Vector2(0, -height), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(node, "position", base, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return t


## Shake the current camera a little (for smashes and bangs).
static func shake(from: Node, strength: float = 3.0, time: float = 0.25) -> void:
	var cam := from.get_viewport().get_camera_2d()
	if cam == null:
		return
	var t := cam.create_tween()
	var steps := 6
	for i in steps:
		var k := 1.0 - float(i) / steps
		t.tween_property(cam, "offset", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * k, time / steps)
	t.tween_property(cam, "offset", Vector2.ZERO, time / steps)
