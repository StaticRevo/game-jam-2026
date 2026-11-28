extends Node2D
## Level 3 wind rotor: a little windmill instead of a lone cog.
## When Ginger releases the wedge, gusts of wind (the old blue bar) blow
## out of the wall vent into the sails, the windmill spins up, and its
## rope winds in to lift the first bridge.

const STREAKS := 6
const SAIL := Color(0.93, 0.86, 0.72, 1)
const SPAR := Color(0.33, 0.19, 0.25, 1)
const WIND := Color(0.75, 0.9, 0.95, 1)

var level: Node
var rotor: Node2D
var ribbon: Polygon2D
var bridge: Node2D
var rope: Line2D
var streaks: Array[Line2D] = []
var speed := 0.0
var t := 0.0

func setup(owner_level: Node) -> void:
	level = owner_level
	rotor = level.get_node("Machines/WindRotor")
	ribbon = level.get_node("Machines/WindRibbon")
	bridge = level.get_node("Machines/FirstBridge")
	_build_windmill()
	# The blue bar is now an invisible marker; the gusts show the wind instead.
	ribbon.self_modulate.a = 0.0
	var machines := rotor.get_parent()
	rope = Line2D.new()
	rope.name = "RotorRope"
	rope.width = 2.0
	rope.default_color = Color(0.45, 0.3, 0.22, 1)
	machines.add_child(rope)
	machines.move_child(rope, rotor.get_index())
	for i in STREAKS:
		var s := Line2D.new()
		s.width = 2.0
		s.default_color = WIND
		s.begin_cap_mode = Line2D.LINE_CAP_ROUND
		s.end_cap_mode = Line2D.LINE_CAP_ROUND
		s.visible = false
		machines.add_child(s)
		streaks.append(s)
	_update_rope()

func _process(delta: float) -> void:
	if level == null:
		return
	t += delta
	var windy := ribbon.visible
	speed = lerpf(speed, 3.2 if windy else 0.0, 1.0 - exp(-1.8 * delta))
	rotor.rotation += speed * delta
	_update_rope()
	for i in STREAKS:
		var s := streaks[i]
		s.visible = windy
		if not windy:
			continue
		# Each gust travels from the vent by the wedge up into the lower sails.
		var p := fmod(t * 0.9 + float(i) / STREAKS, 1.0)
		var start := Vector2(400, 408 - (i % 3) * 7)
		var goal := rotor.position + Vector2(-8 + (i % 3) * 10, 30 + (i % 2) * 8)
		var head := start.lerp(goal, p)
		var dir := (goal - start).normalized()
		var wave := dir.orthogonal() * sin(t * 9.0 + i * 1.7) * 2.5
		s.points = PackedVector2Array([head - dir * 22.0, head - dir * 11.0 + wave, head])
		s.modulate.a = sin(p * PI) * 0.85

func _update_rope() -> void:
	# Rope runs from the hub down to the bridge's left end.
	var top := rotor.position
	var bottom := bridge.position + Vector2(-6, -6)
	rope.points = PackedVector2Array([top, bottom])

func _build_windmill() -> void:
	rotor.get_node("Teeth").hide()
	rotor.get_node("Spoke").hide()
	for k in 4:
		var arm := Node2D.new()
		arm.rotation = k * TAU / 4
		var spar := Polygon2D.new()
		spar.color = SPAR
		spar.polygon = PackedVector2Array([Vector2(0, -2), Vector2(46, -2), Vector2(46, 2), Vector2(0, 2)])
		var sail := Polygon2D.new()
		sail.color = SAIL if k % 2 == 0 else SAIL.darkened(0.12)
		sail.polygon = PackedVector2Array([Vector2(12, 2), Vector2(44, 2), Vector2(44, 15), Vector2(16, 11)])
		arm.add_child(sail)
		arm.add_child(spar)
		rotor.add_child(arm)
	var hub := rotor.get_node("Hub") as Polygon2D
	var ring := PackedVector2Array()
	for i in 14:
		ring.append(Vector2.from_angle(i * TAU / 14) * 7.0)
	hub.polygon = ring
	rotor.move_child(hub, rotor.get_child_count() - 1)
