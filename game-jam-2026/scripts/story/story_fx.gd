class_name StoryFX
extends RefCounted
## Little reusable effects for story moments (hearts, shards, hops, shake).
## Hearts, shards and butterflies rewind with time (see StoryEffect).

const GROUP := &"story_fx"

static var HEART := PackedVector2Array([Vector2(0, 3), Vector2(-3, 0), Vector2(-3, -1.5), Vector2(-1.5, -3), Vector2(0, -1.5), Vector2(1.5, -3), Vector2(3, -1.5), Vector2(3, 0)])
static var SHARD := PackedVector2Array([Vector2(-2, -1), Vector2(2, -2), Vector2(1, 2)])


## A few hearts float up from a node.
static func hearts(at: Node2D, count: int = 3) -> void:
	for i in count:
		var h := _Particle.new()
		h.setup(HEART, Color(1.0, 0.4, 0.55), at.global_position + Vector2(randf_range(-6, 6), -14),
			Vector2(randf_range(-10, 10), -26), 0.0, i * 0.15, 0.9, Tween.TRANS_LINEAR)
		h.z_index = 40
		StoryEffect.spawn_effect(at, h)


## Small pieces fly out, like something smashing.
static func shards(at: Node2D, col: Color, count: int = 6) -> void:
	for i in count:
		var dir := Vector2(randf_range(-1, 1), randf_range(-1.2, -0.3)).normalized()
		var s := _Particle.new()
		s.setup(SHARD, col, at.global_position, dir * randf_range(14, 26) + Vector2(0, 10),
			randf_range(-6, 6), 0.0, 0.45, Tween.TRANS_QUAD)
		StoryEffect.spawn_effect(at, s)


## A happy little hop. Returns the tween so you can await it.
static func hop(node: Node2D, height: float = 8.0, times: int = 2) -> Tween:
	var base := node.position
	var t := node.create_tween()
	for i in times:
		t.tween_property(node, "position", base + Vector2(0, -height), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(node, "position", base, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return t


## Shake the current camera a little (for smashes and bangs).
## The shake stops if the player starts rewinding.
static func shake(from: Node, strength: float = 3.0, time: float = 0.25) -> void:
	var cam := from.get_viewport().get_camera_2d()
	if cam == null:
		return
	var s := _Shake.new()
	s.cam = cam
	s.strength = strength
	s.lifetime = time
	from.get_tree().current_scene.add_child(s)


## One heart or shard: moves by `travel`, spins by `spin`, fades near the end.
class _Particle extends StoryEffect:
	var start: Vector2
	var travel: Vector2
	var spin := 0.0
	var delay := 0.0
	var move_time := 0.5
	var trans := Tween.TRANS_LINEAR

	func setup(points: PackedVector2Array, col: Color, from: Vector2, by: Vector2, turn: float, wait: float, dur: float, transition: int) -> void:
		var p := Polygon2D.new()
		p.polygon = points
		p.color = col
		add_child(p)
		start = from; travel = by; spin = turn; delay = wait; move_time = dur; trans = transition
		lifetime = wait + dur
		position = from
		modulate.a = 0.0

	func _show_at(t: float) -> void:
		var k := clampf((t - delay) / move_time, 0.0, 1.0)
		var eased: float = Tween.interpolate_value(0.0, 1.0, k, 1.0, trans, Tween.EASE_OUT)
		position = start + travel * eased
		rotation = spin * k
		modulate.a = 0.0 if t < delay else clampf((1.0 - k) / 0.4, 0.0, 1.0)


## Camera shake that stops cleanly on rewind.
class _Shake extends Node:
	var cam: Camera2D
	var strength := 3.0
	var lifetime := 0.25
	var age := 0.0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(delta: float) -> void:
		var m := get_tree().get_first_node_in_group(&"rewind_manager")
		var rewinding: bool = m != null and m.get("is_rewinding")
		age += delta
		if not is_instance_valid(cam):
			queue_free(); return
		if rewinding or age >= lifetime:
			cam.offset = Vector2.ZERO
			queue_free(); return
		if get_tree().paused:
			return
		var k := 1.0 - age / lifetime
		cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * k
