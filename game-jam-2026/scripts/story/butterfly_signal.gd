class_name ButterflySignal
extends Node2D
## A small butterfly that flutters up and away when a choice changes the story.
## Placeholder art: the artist can swap the polygons for a sprite.

const COLORS := [Color(1.0, 0.65, 0.2), Color(0.55, 0.8, 1.0), Color(1.0, 0.5, 0.75), Color(0.75, 0.6, 1.0)]
const LIFETIME := 1.8

var _age := 0.0
var _start := Vector2.ZERO
var _drift := 1.0
var _wings: Node2D


static func spawn(at: Node2D) -> void:
	if at == null or not at.is_inside_tree():
		return
	var b := ButterflySignal.new()
	b.global_position = at.global_position + Vector2(0, -14)
	b.z_index = 50
	at.get_tree().current_scene.add_child(b)


func _ready() -> void:
	_start = position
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
	scale = Vector2(0.2, 0.2)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _wing(points: PackedVector2Array, col: Color) -> void:
	var w := Polygon2D.new()
	w.polygon = points
	w.color = col
	_wings.add_child(w)


func _process(delta: float) -> void:
	_age += delta
	var k := _age / LIFETIME
	_wings.scale.x = 0.25 + 0.75 * absf(sin(_age * 18.0))  # flap
	position = _start + Vector2(_drift * 30.0 * k + sin(_age * 5.0) * 6.0, -60.0 * k + sin(_age * 9.0) * 2.0)
	rotation = sin(_age * 5.0) * 0.25
	modulate.a = clampf(1.0 - (k - 0.6) / 0.4, 0.0, 1.0)
	if _age >= LIFETIME:
		queue_free()
