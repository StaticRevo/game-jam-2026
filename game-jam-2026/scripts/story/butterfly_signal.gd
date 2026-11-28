class_name ButterflySignal
extends StoryEffect
## A small butterfly that flutters up and away when a choice changes the story.
## Placeholder art: the artist can swap the polygons for a sprite.
## Rewinds with time (see StoryEffect).

const COLORS := [Color(1.0, 0.65, 0.2), Color(0.55, 0.8, 1.0), Color(1.0, 0.5, 0.75), Color(0.75, 0.6, 1.0)]

var _start := Vector2.ZERO
var _drift := 1.0
var _wings: Node2D


static func spawn(at: Node2D) -> void:
	if at == null or not at.is_inside_tree():
		return
	var b := ButterflySignal.new()
	b._start = at.global_position + Vector2(0, -14)
	b.position = b._start
	b.z_index = 50
	StoryEffect.spawn_effect(at, b)


func _ready() -> void:
	lifetime = 1.8
	_drift = [-1.0, 1.0].pick_random()
	var col: Color = COLORS.pick_random()
	_wings = Node2D.new()
	add_child(_wings)
	for side in [-1, 1]:
		_wing(PackedVector2Array([Vector2(0, -1), Vector2(6 * side, -6), Vector2(7 * side, -1), Vector2(1 * side, 0)]), col)
		_wing(PackedVector2Array([Vector2(0, 0), Vector2(5 * side, 1), Vector2(4 * side, 5), Vector2(1 * side, 2)]), col.darkened(0.2))
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([Vector2(-0.7, -3), Vector2(0.7, -3), Vector2(0.7, 3), Vector2(-0.7, 3)])
	body.color = Color(0.15, 0.1, 0.1)
	add_child(body)
	_show_at(0.0)


func _wing(points: PackedVector2Array, col: Color) -> void:
	var w := Polygon2D.new()
	w.polygon = points
	w.color = col
	_wings.add_child(w)


func _show_at(t: float) -> void:
	var k := t / lifetime
	var pop := minf(t / 0.25, 1.0)
	scale = Vector2.ONE * lerpf(0.2, 1.0, ease(pop, 0.4))
	_wings.scale.x = 0.25 + 0.75 * absf(sin(t * 18.0))  # flap
	position = _start + Vector2(_drift * 30.0 * k + sin(t * 5.0) * 6.0, -60.0 * k + sin(t * 9.0) * 2.0)
	rotation = sin(t * 5.0) * 0.25
	modulate.a = clampf(1.0 - (k - 0.6) / 0.4, 0.0, 1.0)
