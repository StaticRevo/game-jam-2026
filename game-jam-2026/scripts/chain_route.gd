extends Area2D

@export_range(1, 3) var chapter := 1
@export var steps: PackedVector2Array

const Owl = preload("res://scripts/story_owl.gd")
const FAIRY = preload("res://assets/sprites/level_2/fairy.png")
const CAP = preload("res://assets/sprites/level_2/amber.png")
const ROCK = preload("res://assets/sprites/level_2/stone.png")
const BOARD = preload("res://assets/sprites/level_1/shelf.png")
const LAMP = preload("res://assets/sprites/level_2/lantern.png")
const EXIT_SIGN = preload("res://assets/sprites/level_2/exit_sign.png")
const COLORS := [Color("#c18c67"), Color("#9ccaab"), Color("#b6b9e0")]
const ROUTES := ["Roof walk", "Fairy trail", "Bell tower"]
const ACTIONS := ["Cross the fallen shelf", "Tap the glowing cap", "Ring the little bell"]
const FIRST := [
	"That loose shelf creaked underfoot!",
	"Just a tap. Look at the golden dust coming out of that mushroom!",
	"That little bell has a big voice. It startled the owl on the tower scale!"
]
const SECOND := [
	"Look! The creak startled the owl on the garden post.",
	"The dust woke a fairy! She's carrying it to the first mushroom bud.",
	"There goes the owl! With its perch empty, the stone on the other side drops."
]
const THIRD := [
	"Its weight tipped the beam! The roof boards are falling into place.",
	"One cap opens and dusts the next. They're growing a path over the swamp!",
	"The falling stone pulled the lift rope. The old sky steps are coming up!"
]

var started := false
var opened := false
var trigger_art: Sprite2D
var creature: Sprite2D
var relay: Sprite2D
var tether: Line2D
var marker: Sprite2D
var landing := Area2D.new()
var ledges: Array[StaticBody2D] = []
var glints: Array[Polygon2D] = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 1
	_shape(self, Vector2(0,-14), Vector2(16,24))
	trigger_art = _sprite([BOARD,CAP,LAMP][chapter-1], Vector2(0,-14), 0.85)
	if chapter == 2:
		creature = _sprite(FAIRY, Vector2(18,-62), 0.9)
	elif chapter == 3:
		creature = Owl.new()
		creature.hide()
		add_child(creature)
	relay = _sprite([BOARD,CAP,ROCK][chapter-1], steps[0]+Vector2(12,-47), 0.7)
	# Give the bird a perch and the mechanisms visible supports.
	_line([Vector2(-8,0), Vector2(-8,-72), Vector2(25,-72)], Color("#695545"), 4)
	_line([Vector2(-8,-43), Vector2(17,-72)], Color("#907555"), 2)
	if creature:
		creature.position = Vector2(18,-81)
	if chapter == 1:
		trigger_art.hide()
		remove_from_group("interactable")
		_line([Vector2(37,-34), relay.position+Vector2(0,5)], Color("#766153"), 4)
	elif chapter == 2:
		_line([Vector2(51,0), relay.position+Vector2(0,6)], Color("#54705a"), 3)
	else:
		_line([Vector2(-8,-31),Vector2(0,-31),Vector2(0,-21)], Color("#d8be88"), 2)
		_line([Vector2(18,-71),Vector2(18,-87),Vector2(50,-87)], Color("#ab8b66"), 3)
		tether = _line([Vector2(50,-87),relay.position], Color("#d4bd8f"), 2)
	_sign(self, ROUTES[chapter-1], Vector2(0,-104))
	for point in steps:
		var ledge := StaticBody2D.new()
		ledge.position = point
		ledge.collision_layer = 0
		ledge.collision_mask = 0
		add_child(ledge)
		_shape(ledge, Vector2(0,4), Vector2(46,8)).one_way_collision = true
		_make_ledge(ledge)
		ledge.hide()
		ledges.append(ledge)
	add_child(landing)
	landing.collision_layer = 0
	landing.collision_mask = 2
	landing.position = steps[-1]
	_shape(landing, Vector2(0,-16), Vector2(30,32))
	marker = _sprite(EXIT_SIGN, steps[-1]+Vector2(8,-14), 0.85)
	marker.hide()
	if chapter == 2:
		for i in 7:
			var spark := _poly(self, PackedVector2Array([Vector2(-1,0), Vector2(0,-2), Vector2(1,0), Vector2(0,2)]), Color("#ffdc86"))
			spark.position = trigger_art.position
			spark.hide()
			glints.append(spark)

func _shape(parent: Node, offset: Vector2, extent: Vector2) -> CollisionShape2D:
	var collider := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = extent
	collider.shape = rectangle
	collider.position = offset
	parent.add_child(collider)
	return collider

func _sprite(texture: Texture2D, at: Vector2, factor: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = at
	sprite.scale = Vector2.ONE * factor
	add_child(sprite)
	return sprite

func _poly(parent: Node, points: PackedVector2Array, tint: Color) -> Polygon2D:
	var piece := Polygon2D.new()
	piece.polygon = points
	piece.color = tint
	parent.add_child(piece)
	return piece

func _line(points: PackedVector2Array, tint: Color, width_pixels: float) -> Line2D:
	var line := Line2D.new()
	line.points = points
	line.width = width_pixels
	line.default_color = tint
	add_child(line)
	move_child(line, 0)
	return line

func _lower_weight(height: float) -> void:
	relay.position.y = height
	tether.set_point_position(1, relay.position)

func _sign(parent: Node, caption: String, at: Vector2) -> void:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color("#202334"))
	parent.add_child(label)
	label.position = at - Vector2(label.get_minimum_size().x / 2,0)

func _make_ledge(ledge: StaticBody2D) -> void:
	var tint: Color = COLORS[chapter-1]
	if chapter == 1:
		_poly(ledge, PackedVector2Array([Vector2(-23,0), Vector2(23,0), Vector2(20,7), Vector2(12,7), Vector2(10,5), Vector2(-19,7)]), tint.darkened(0.35))
		_poly(ledge, PackedVector2Array([Vector2(-23,0), Vector2(23,0), Vector2(22,3), Vector2(-22,3)]), tint)
		for x in [-16,14]:
			_poly(ledge, PackedVector2Array([Vector2(x,1), Vector2(x+2,1), Vector2(x+2,3), Vector2(x,3)]), Color("#554751"))
	elif chapter == 2:
		_poly(ledge, PackedVector2Array([Vector2(-4,5), Vector2(4,5), Vector2(2,19), Vector2(-2,22)]), Color("#90a488"))
		_poly(ledge, PackedVector2Array([Vector2(-23,2), Vector2(-17,0), Vector2(17,0), Vector2(23,2), Vector2(22,7), Vector2(13,9), Vector2(-13,9), Vector2(-22,6)]), Color("#9881b0"))
		for x in [-15,-4,12]:
			_poly(ledge, PackedVector2Array([Vector2(x,2), Vector2(x+4,2), Vector2(x+3,4), Vector2(x,4)]), Color("#ffe2a5"))
	else:
		_poly(ledge, PackedVector2Array([Vector2(-23,0), Vector2(23,0), Vector2(20,9), Vector2(9,10), Vector2(3,17), Vector2(-3,11), Vector2(-17,9)]), tint.darkened(0.32))
		_poly(ledge, PackedVector2Array([Vector2(-23,0), Vector2(23,0), Vector2(20,3), Vector2(-20,3)]), tint)
		_poly(ledge, PackedVector2Array([Vector2(-2,5), Vector2(0,3), Vector2(2,5), Vector2(0,8)]), Color("#ffe8a4"))

func can_interact(actor: Node2D) -> bool:
	return chapter != 1 and not started and get_parent().can_shop() and actor == get_parent().get("active")

func interaction_hint() -> String:
	return ACTIONS[chapter-1]

func destination_hint() -> String:
	return "Follow the %s to the arrow." % ROUTES[chapter-1].to_lower()

func on_trail(actor: Node2D) -> bool:
	var local := to_local(actor.global_position)
	return opened and local.x >= 0 and local.y < -39

func at_exit(actor: CharacterBody2D) -> bool:
	if not opened or not actor.is_on_floor() or not landing.overlaps_body(actor):
		return false
	var offset := actor.global_position - landing.global_position
	return absf(offset.x) < 20 and offset.y < 0

func wake_roof_owl(owl: Sprite2D, shelf: Node2D) -> void:
	if started or chapter != 1:
		return
	started = true
	var level := get_parent()
	await level.present_reaction(FIRST[0], shelf)
	owl.hide()
	await level.present_reaction(SECOND[0], shelf)
	owl.z_index = 5
	owl.enter_from_offscreen(shelf.global_position.y - 74.0, false)
	var origin := owl.global_position
	var perch := relay.global_position + Vector2(0,-16)
	var flight: Tween = level.reaction_tween()
	flight.tween_method(func(t: float) -> void:
		owl.global_position = origin.bezier_interpolate(origin + Vector2(36,-76), perch + Vector2(-42,-64), perch, t)
	, 0.0, 1.0, 1.65)
	await flight.finished
	owl.set_flying(false)
	await level.present_reaction(THIRD[0], owl)
	var tip: Tween = level.reaction_tween()
	tip.tween_property(relay, "rotation", 0.20, 0.45)
	await tip.finished
	await _open_walkway(level)

func interact(actor: Node2D) -> void:
	if not can_interact(actor):
		return
	started = true
	var level := get_parent()
	await level.present_reaction(FIRST[chapter-1], trigger_art)
	var cue: Tween = level.reaction_tween()
	if chapter == 2:
		cue.set_parallel()
		for i in glints.size():
			glints[i].show()
			cue.tween_property(glints[i], "position", creature.position + Vector2(i*3-9, -absi(3-i)*2), 0.6)
	else:
		cue.tween_property(trigger_art, "rotation", -0.55, 0.18)
		cue.tween_property(trigger_art, "rotation", 0.18, 0.22)
		cue.tween_property(trigger_art, "rotation", 0.0, 0.16)
	await cue.finished
	var flight: Tween
	if chapter == 3:
		await level.present_reaction(SECOND[2], self)
		var perch := creature.position
		creature.enter_from_offscreen(to_global(perch).y - 40.0, false)
		flight = level.reaction_tween()
		flight.tween_property(creature, "position", perch + Vector2(18,-28), 0.85)
		flight.tween_property(creature, "position", relay.position + Vector2(50,-44), 0.5)
	else:
		await level.present_reaction(SECOND[1], creature)
		flight = level.reaction_tween()
		flight.tween_property(creature, "position", creature.position + Vector2(18,-28), 0.35)
		flight.tween_property(creature, "position", relay.position + Vector2(0,-10), 0.5)
	await flight.finished
	if chapter == 3:
		creature.hide()
	for spark in glints:
		spark.hide()
	await level.present_reaction(THIRD[chapter-1], relay)
	var release: Tween = level.reaction_tween()
	if chapter == 3:
		release.tween_method(_lower_weight, relay.position.y, -14.0, 0.6)
	else:
		release.tween_property(relay, "scale", Vector2.ONE, 0.4)
	await release.finished
	await _open_walkway(level)

func _open_walkway(level: Node) -> void:
	for i in ledges.size():
		var ledge := ledges[i]
		level.set("reaction_focus", ledge)
		ledge.show()
		# Move only artwork while the walkway unfolds. Enable collision at the final pose.
		var reveal: Tween = level.reaction_tween().set_parallel()
		for child in ledge.get_children():
			if child is Polygon2D:
				if chapter == 1:
					child.rotation = -0.95
					reveal.tween_property(child, "rotation", 0.0, 0.19)
				elif chapter == 2:
					child.scale = Vector2(0.16,0.3)
					reveal.tween_property(child, "scale", Vector2.ONE, 0.19)
				else:
					child.position.y = 22
					reveal.tween_property(child, "position:y", 0.0, 0.19)
		await reveal.finished
		ledge.collision_layer = 1
	marker.show()
	opened = true
	level.set("reaction_focus", null)
	level.set("reaction_caption", "")
