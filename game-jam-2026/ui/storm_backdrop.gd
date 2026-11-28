extends Control

@export var storm_floor := false
var elapsed := 0.0

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	elapsed += delta
	queue_redraw()

func _draw() -> void:
	if storm_floor:
		_draw_floor()
	else:
		_draw_forest()

func _draw_forest() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#52675e"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 394
	for layer in 3:
		var color: Color = [Color("#425b51"), Color("#314e44"), Color("#203b34")][layer]
		var ground := size.y * (0.67 + layer * 0.12)
		draw_rect(Rect2(0, ground, size.x, size.y - ground), color)
		for index in range(17):
			var x := (index + rng.randf()) * size.x / 16.0
			var height := rng.randf_range(0.24, 0.70) * size.y
			var foot := Vector2(x, ground + 8)
			var crown := foot + Vector2(sin(index * 1.7 + elapsed * 0.8) * 5, -height)
			var width := 5.0 + layer * 4.0
			if layer == 2 and index % 4 == 1:
				draw_line(foot, foot + Vector2(size.x * 0.085, -height * 0.23), color, width + 5.0)
				draw_line(foot + Vector2(12, -7), foot + Vector2(19, -37), color, 5)
				continue
			draw_line(foot, crown, color, width)
			for branch in 3:
				var center := crown.lerp(foot, branch * 0.14)
				var spread := width * (2.0 + branch)
				draw_colored_polygon(PackedVector2Array([center - Vector2(0, height * 0.14), center + Vector2(spread, height * 0.10), center + Vector2(-spread, height * 0.10)]), color)
	for index in 36:
		var x := rng.randf() * size.x
		var y := size.y * rng.randf_range(0.84, 1.0)
		var lean := 5.0 + sin(elapsed * 1.5 + index) * 3.0
		draw_line(Vector2(x, y), Vector2(x + lean, y - rng.randf_range(8, 24)), Color("#466448"), 2)
	for index in 15:
		var x := fposmod(rng.randf() * size.x + elapsed * (15 + index), maxf(1, size.x))
		var y := rng.randf() * size.y + sin(elapsed * 1.2 + index) * 12
		draw_rect(Rect2(x, y, 5, 2), Color("#c1b97780"))

func _draw_floor() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#271c1c"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 192
	for row in range(16):
		var height := size.y / 16.0
		var y := row * height
		var seam := size.x * rng.randf_range(0.15, 0.85)
		var wood := Color("#49312b").lightened(rng.randf_range(0.0, 0.09))
		draw_rect(Rect2(0, y, seam - 5, height - 2), wood)
		draw_rect(Rect2(seam, y, size.x - seam, height - 2), wood.darkened(0.16))
		draw_line(Vector2(0, y + 2), Vector2(seam - 8, y + 2), Color("#75523e"), 2)
		draw_polyline(PackedVector2Array([Vector2(seam - 6, y), Vector2(seam - 15, y + height * 0.55), Vector2(seam - 5, y + height)]), Color("#211919"), 3)
		draw_line(Vector2(seam + 11, y + 7), Vector2(seam + 7, y + 15), Color("#b0a396"), 2)
	for index in 5:
		var at := size * Vector2(0.12 + index * 0.18, 0.74 + 0.08 * (index % 3))
		draw_set_transform(at, 0, Vector2(1, 0.27))
		draw_circle(Vector2.ZERO, 28 + index * 5, Color("#49616b55"))
		var ripple := fposmod(elapsed * 17 + index * 6, 27.0)
		draw_arc(Vector2.ZERO, 5 + ripple, 0, TAU, 24, Color("#a9c3bf66"), 2)
	draw_set_transform(Vector2.ZERO)
