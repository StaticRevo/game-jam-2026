extends Node2D

const HOUSE = preload("res://assets/background/House.png")
# Use the wall foundations as the ground contact so the doorstep sits in the grass.
const HOUSE_FEET := Vector2(42, 79)
const ROOF_HINGE := Vector2(42, 46)
const ART_SCALE := 1.38
const STRIKE := 4.1

# Source pixels along the lower edge of the roof on the flattened sprite.
const ROOF_LEFT := [Vector2(0, 0), Vector2(42, 0), Vector2(42, 43), Vector2(39, 43), Vector2(13, 65), Vector2(0, 65)]
const ROOF_RIGHT := [Vector2(42, 0), Vector2(82, 0), Vector2(82, 65), Vector2(71, 65), Vector2(45, 43), Vector2(42, 43)]
const WALLS := [Vector2(0, 65), Vector2(13, 65), Vector2(39, 43), Vector2(45, 43), Vector2(71, 65), Vector2(82, 65), Vector2(82, 96), Vector2(0, 96)]

var wreck: Texture2D
var _clock := -1.0
var _unit := 1.0
var _funnel := Vector2.ZERO
var _after := false

func present(time: float, at: Vector2, unit: float, funnel: Vector2, aftermath: bool) -> void:
	position = at.round()
	_clock = time
	_unit = unit
	_funnel = (funnel - position) / unit
	_after = aftermath
	queue_redraw()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _unit)
	var damage := 1.0 if _after else smoothstep(STRIKE + 0.34, STRIKE + 1.8, _clock)
	if _clock < STRIKE and not _after:
		draw_texture_rect(HOUSE, Rect2(-HOUSE_FEET * ART_SCALE, HOUSE.get_size() * ART_SCALE), false)
	elif damage < 1.0:
		_draw_house_piece(WALLS, HOUSE_FEET, 1.0 - damage)
	if damage > 0.0 and wreck != null:
		draw_texture_rect(wreck, Rect2(-50, -91, 101, 94), false, Color(1, 1, 1, damage))
	if _clock >= STRIKE and not _after:
		_draw_roof(ROOF_LEFT, -1.0, STRIKE)
		_draw_roof(ROOF_RIGHT, 1.0, STRIKE + 0.32)
		_draw_debris()
	draw_set_transform(Vector2.ZERO)

func _draw_house_piece(source: PackedVector2Array, pivot: Vector2, opacity: float) -> void:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for pixel in source:
		points.append((pixel - pivot) * ART_SCALE)
		uvs.append(pixel / HOUSE.get_size())
	draw_polygon(points, PackedColorArray([Color(1, 1, 1, opacity)]), uvs, HOUSE)

func _draw_roof(source: PackedVector2Array, side: float, release: float) -> void:
	var flight := smoothstep(release, release + 1.28, _clock)
	if flight >= 1.0:
		return
	var hinge := (ROOF_HINGE - HOUSE_FEET) * ART_SCALE
	var lift := sin(flight * PI * 0.68) * 67
	var destination := _funnel.lerp(Vector2.ZERO, 0.32) + Vector2(0, -48)
	var at := hinge.lerp(destination, flight) + Vector2(side * flight * 13.0, -lift)
	draw_set_transform(at * _unit, side * flight * 2.45, Vector2.ONE * _unit)
	_draw_house_piece(source, ROOF_HINGE, 1.0 - smoothstep(0.72, 1.0, flight))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _unit)

func _draw_debris() -> void:
	for i in 23:
		var age := _clock - STRIKE - i * 0.035
		if age < 0.0 or age >= 1.6:
			continue
		var progress := age / 1.6
		var start := Vector2(float((i * 19) % 84) - 42.0, -float(14 + (i * 7) % 65))
		var spiral := Vector2(cos(i + age * 10.0) * 17.0, sin(i + age * 10.0) * 9.0) * progress
		var at := start.lerp(_funnel + Vector2(0, -30), progress) + spiral + Vector2(0, -35.0 * sin(progress * PI))
		draw_set_transform((at * _unit).round(), age * (2.5 + i % 3) * (-1 if i % 2 == 0 else 1), Vector2.ONE * _unit)
		draw_rect(Rect2(-4, -1, 5 + i % 6, 2 + i % 2), Color(0.62, 0.42, 0.27, 1.0 - smoothstep(0.68, 1.0, progress)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _unit)
	for i in 20:
		var dust := clampf((_clock - STRIKE - i * 0.045) / 2.7, 0.0, 1.0)
		if dust <= 0.0 or dust >= 1.0:
			continue
		var at := Vector2(float(i * 17 % 75) - 37.0 - dust * (34.0 + i), -3.0 - sin(dust * PI) * (12.0 + i % 6 * 4.0))
		var size := 3.0 + 7.0 * dust
		draw_rect(Rect2(at.round(), Vector2(roundf(size * 1.7), roundf(size * 0.66))), Color(0.63, 0.53, 0.43, sin(dust * PI) * 0.26))
