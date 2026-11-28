extends Node2D

const ItemData = preload("res://scripts/items/item_data.gd")

var data: ItemData
var sprite: Sprite2D
var highlighted := false
var _phase := 0.0
var _time := 0.0
var _drop_remaining := 0.0

func _ready() -> void:
	add_to_group(&"ground_item_visual")
	_phase = fposmod(float(get_parent().get_instance_id()) * 1.618, TAU)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = data.ground_texture if data.ground_texture != null else data.texture
	sprite.region_enabled = false
	sprite.scale *= data.ground_scale
func play_drop() -> void:
	_drop_remaining = 0.27

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_drop_remaining = maxf(0.0, _drop_remaining - delta)
	var hop := sin((1.0 - _drop_remaining / 0.27) * PI) * 3.0 if _drop_remaining > 0.0 else 0.0
	sprite.position.y = -12.0 + sin(_time * 2.0 + _phase) * 0.9 - hop
	queue_redraw()

func _draw() -> void:
	if data == null:
		return
	var tint := data.color()
	draw_set_transform(Vector2(0, 0), 0.0, Vector2(1.0, 0.27))
	draw_circle(Vector2.ZERO, 8.0, Color(0.04, 0.03, 0.10, 0.38))
	draw_set_transform(Vector2.ZERO)
	if sprite != null:
		draw_circle(sprite.position, 10.0, Color(tint, data.glow_intensity * (1.0 + data.rarity * 0.12) * (0.23 if highlighted else 0.08)))
		if highlighted and data.glow_intensity > 0.0:
			var pulse := fposmod(_time * 0.85 + _phase, 1.0)
			var point := sprite.position + Vector2(cos(_phase) * 8.0, -4.0 - pulse * 9.0)
			draw_rect(Rect2(point.round(), Vector2(2, 2)), Color(tint, sin(pulse * PI) * 0.55))
