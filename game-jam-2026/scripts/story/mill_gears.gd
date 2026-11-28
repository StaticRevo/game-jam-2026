extends Node2D
## Level 3 mill gears: a big gear and a small pinion whose teeth really mesh.
## They sit on a bracket, spin up smoothly when the switches turn on, rush
## while the skybridge is being hauled up, then settle to a slow idle.

const BIG_TEETH := 12
const SMALL_TEETH := 8
const BIG_PITCH := 29.5
const SMALL_PITCH := BIG_PITCH * SMALL_TEETH / BIG_TEETH
const TOOTH_DEPTH := 3.6

var level: Node
var big: Node2D
var small: Node2D
var mesh_dir := 0.0
var angle := 0.0
var speed := 0.0
var clunk := 0.0
var _last_bridge_y := 0.0
var _was_powered := 0

func setup(owner_level: Node) -> void:
	level = owner_level
	big = level.get_node("Machines/Gears")
	small = level.get_node("Machines/Pinion")
	mesh_dir = (small.position - big.position).angle()
	small.position = big.position + Vector2.from_angle(mesh_dir) * (BIG_PITCH + SMALL_PITCH + 0.8)
	_style(big, BIG_TEETH, BIG_PITCH)
	_style(small, SMALL_TEETH, SMALL_PITCH)
	_add_bracket()
	_last_bridge_y = level.get_node("Machines/SecondBridge").position.y
	_apply()

func _process(delta: float) -> void:
	if level == null:
		return
	var powered := int(level.ground_pin) + int(level.loft_pin)
	if powered > _was_powered:
		clunk = 1.0  # a switch just engaged: the gears jolt before turning
	_was_powered = powered
	var bridge_y: float = level.get_node("Machines/SecondBridge").position.y
	var hauling := not is_equal_approx(bridge_y, _last_bridge_y)
	_last_bridge_y = bridge_y
	var target: float = [0.0, 0.7, 1.3][powered]
	if hauling:
		target = 4.2
	elif level.second_bridge_open:
		target = 0.35
	speed = lerpf(speed, target, 1.0 - exp(-2.5 * delta))
	angle += speed * delta
	clunk = maxf(clunk - delta * 2.2, 0.0)
	_apply()

func _apply() -> void:
	var jolt := sin(clunk * 18.0) * 0.06 * clunk
	big.rotation = angle + jolt
	# Keep a pinion gap facing every big-gear tooth at the contact point.
	var ratio := float(BIG_TEETH) / SMALL_TEETH
	small.rotation = mesh_dir + PI - PI / SMALL_TEETH - ratio * (big.rotation - mesh_dir)
	var squash := 1.0 + 0.04 * clunk
	big.scale = Vector2(squash, squash)
	small.scale = Vector2(squash, squash)

func _style(gear: Node2D, teeth: int, pitch: float) -> void:
	var tip := pitch + TOOTH_DEPTH
	var root := pitch - TOOTH_DEPTH
	var half := PI / teeth
	var outline := PackedVector2Array()
	for k in teeth:
		var c := k * TAU / teeth
		outline.append(Vector2.from_angle(c - half * 0.62) * root)
		outline.append(Vector2.from_angle(c - half * 0.34) * tip)
		outline.append(Vector2.from_angle(c + half * 0.34) * tip)
		outline.append(Vector2.from_angle(c + half * 0.62) * root)
		outline.append(Vector2.from_angle(c + half) * root)
	var body := gear.get_node("Teeth") as Polygon2D
	body.polygon = outline
	# Darker rim inside the teeth gives the gear some depth.
	var rim := Polygon2D.new()
	rim.color = body.color.darkened(0.25)
	rim.polygon = _circle(root - 4.0, 24)
	gear.add_child(rim)
	gear.move_child(rim, 1)
	var face := Polygon2D.new()
	face.color = body.color
	face.polygon = _circle(root - 6.0, 24)
	gear.add_child(face)
	gear.move_child(face, 2)
	# Four spokes instead of one flat bar.
	var spoke := gear.get_node("Spoke") as Polygon2D
	var arm := root - 5.0
	var w := maxf(2.0, pitch * 0.1)
	spoke.polygon = PackedVector2Array([
		Vector2(-w, -arm), Vector2(w, -arm), Vector2(w, -w), Vector2(arm, -w),
		Vector2(arm, w), Vector2(w, w), Vector2(w, arm), Vector2(-w, arm),
		Vector2(-w, w), Vector2(-arm, w), Vector2(-arm, -w), Vector2(-w, -w)])
	gear.move_child(spoke, gear.get_child_count() - 1)
	var hub := gear.get_node("Hub") as Polygon2D
	hub.polygon = _circle(pitch * 0.24, 16)
	gear.move_child(hub, gear.get_child_count() - 1)
	var bolt := Polygon2D.new()
	bolt.color = spoke.color
	bolt.polygon = _circle(pitch * 0.09, 10)
	gear.add_child(bolt)

func _add_bracket() -> void:
	# A dark iron bracket ties both axles together and down to the floor,
	# so the gears are mounted on something instead of floating.
	var bracket := Polygon2D.new()
	bracket.name = "GearBracket"
	bracket.color = Color(0.2, 0.13, 0.18, 1)
	var a := big.position
	var b := small.position
	var n := (b - a).normalized().orthogonal() * 5.0
	bracket.polygon = PackedVector2Array([a + n, b + n, b - n, a - n])
	var post := Polygon2D.new()
	post.color = bracket.color
	post.polygon = PackedVector2Array([a + Vector2(-4, 0), a + Vector2(4, 0), a + Vector2(7, 78), a + Vector2(-7, 78)])
	var machines := big.get_parent()
	machines.add_child(post)
	machines.add_child(bracket)
	machines.move_child(post, big.get_index())
	machines.move_child(bracket, big.get_index())

static func _circle(r: float, points: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points:
		out.append(Vector2.from_angle(i * TAU / points) * r)
	return out
