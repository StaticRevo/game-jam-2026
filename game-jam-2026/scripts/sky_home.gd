extends Control

const HUMAN = preload("res://scenes/characters/soldier.tscn")
const GINGER = preload("res://scenes/characters/cat.tscn")
const ARRIVAL := 4.5
const DOG = preload("res://assets/sprites/level_1/dog.png")
const MOUSE = preload("res://assets/sprites/level_1/mouse.png")
const OWL = preload("res://scripts/story_owl.gd")

## Three endings, decided by everything you did in the whole game.
const ENDINGS := {
	"full": ["Ending 1 of 3: A Full House", "Everyone you were kind to found their way here too. The house was small, but it was full, and nobody was cold that night."],
	"home": ["Ending 2 of 3: Home", "Ginger curled up on the doorstep. The roof held, the floor was dry, and there was room for two. We were home."],
	"empty": ["Ending 3 of 3: An Empty House", "The roof leaked and the garden was trampled. Ginger kept looking back down the path, as if waiting for someone. We were home, but it felt empty."],
}

var elapsed := 0.0
var human: AnimatedSprite2D
var ginger: AnimatedSprite2D
var ending := "home"
var guests: Array[Node2D] = []
var guest_spots: Array[Vector2] = []

## Kind choices minus unkind ones, across Levels 1 and 2.
static func kindness() -> int:
	var score := 0
	for event in ["mice_help", "dog_follows", "owl_helps"]:
		if StoryState.happens(event):
			score += 1
	for event in ["frightened_mouse", "startled_dog", "owl_angry"]:
		if StoryState.happens(event):
			score -= 1
	return score

static func ending_for(score: int) -> String:
	if score >= 2:
		return "full"
	if score < 0:
		return "empty"
	return "home"

func _ready() -> void:
	human = walking_sprite(HUMAN, "walk")
	ginger = walking_sprite(GINGER, "run")
	ending = ending_for(kindness())
	# The animals you helped are already waiting at the house.
	if StoryState.happens("dog_follows"):
		_add_guest(_still(DOG), Vector2(-52, -10))
	if StoryState.happens("mice_help"):
		_add_guest(_still(MOUSE), Vector2(82, -6))
	if StoryState.happens("owl_helps"):
		var owl: Sprite2D = OWL.new()
		_add_guest(owl, Vector2(40, -96))
	$Caption/Margin/Rows/Continue.pressed.connect(_return_to_title)

func walking_sprite(source: PackedScene, animation_name: StringName) -> AnimatedSprite2D:
	var actor := source.instantiate()
	var sprite := actor.get_node("AnimatedSprite2D").duplicate() as AnimatedSprite2D
	actor.free()
	add_child(sprite)
	move_child(sprite, 0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.play(animation_name)
	return sprite

func _still(texture: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return sprite

func _add_guest(guest: Node2D, spot: Vector2) -> void:
	add_child(guest)
	move_child(guest, 0)
	guests.append(guest)
	guest_spots.append(spot)

func _return_to_title() -> void:
	get_tree().change_scene_to_file("res://ui/main_menu.tscn")

func _process(delta: float) -> void:
	elapsed += delta
	var progress := clampf(elapsed / ARRIVAL, 0, 1)
	var unit := minf(size.x / 480, size.y / 270)
	var doorstep := Vector2(size.x * 0.62, size.y * 0.64)
	human.scale = Vector2.ONE * unit * 1.6
	ginger.scale = Vector2.ONE * unit
	human.position = doorstep + Vector2(lerpf(-191, -13, progress), -12) * unit
	ginger.position = doorstep + Vector2(lerpf(-164, 4, minf(progress * 1.12, 1)), -11) * unit
	for i in guests.size():
		var guest := guests[i]
		var bob := sin(elapsed * 3.0 + i) * (1.5 if i % 2 == 0 else 0.0)
		guest.position = doorstep + (guest_spots[i] + Vector2(0, bob)) * unit
		guest.scale = Vector2.ONE * unit * (0.06 if guest is OWL else 0.75)
		guest.modulate.a = clampf(elapsed - 0.5, 0.0, 1.0)
	if progress >= 1 and not $Caption/Margin/Rows/Continue.visible:
		human.play("idle")
		ginger.play("idle")
		$Caption/Margin/Rows/Story.text = "%s\n%s" % ENDINGS[ending]
		$Caption/Margin/Rows/Continue.show()
		$Caption/Margin/Rows/Continue.grab_focus()
	queue_redraw()

func _draw() -> void:
	var sky := {"full": Color("#7a7fb0"), "home": Color("#686e99"), "empty": Color("#3f4259")}[ending] as Color
	draw_rect(Rect2(Vector2.ZERO, size), sky)
	if ending == "empty":
		for i in 40:
			var rx := fposmod(i * 37.0 + elapsed * 40.0, size.x)
			var ry := fposmod(i * 53.0 + elapsed * 260.0, size.y)
			draw_line(Vector2(rx, ry), Vector2(rx - 3, ry + 12), Color(0.75, 0.8, 0.95, 0.35), 1.0)
	var unit := minf(size.x / 480, size.y / 270)
	draw_set_transform(Vector2(size.x * 0.62, size.y * 0.64), 0, Vector2.ONE * unit)
	draw_circle(Vector2(-105,-96), 22, Color("#ffe1ac"))
	for i in 12:
		var x := fposmod(i * 61.0 + elapsed * 2, 590) - 345
		var y := -105 + i * 23 % 140
		draw_rect(Rect2(x,y,49,3), Color("#bbadbb"))
		draw_rect(Rect2(x+8,y-3,24,3), Color("#bbadbb"))
	for i in 5:
		var x := -205 + i * 45
		draw_rect(Rect2(x,-26,8,26), Color("#767588"))
		draw_rect(Rect2(x-2,-29,12,4), Color("#919099"))
	draw_colored_polygon(PackedVector2Array([Vector2(-221,0), Vector2(133,0), Vector2(101,26), Vector2(68,30), Vector2(38,60), Vector2(5,39), Vector2(-89,29), Vector2(-124,39), Vector2(-181,21)]),Color("#4a455e"))
	draw_rect(Rect2(-221,-2,354,5),Color("#9eae7d"))
	draw_rect(Rect2(-14,-52,87,50),Color("#ba9171"))
	draw_rect(Rect2(51,-78,10,27),Color("#75586a"))
	draw_colored_polygon(PackedVector2Array([Vector2(-24,-49), Vector2(27,-88), Vector2(83,-49)]),Color("#613f55"))
	draw_line(Vector2(-24,-49), Vector2(27,-88), Color("#e8ab90"),3)
	draw_rect(Rect2(-1,-31,16,29),Color("#463b4c"))
	draw_rect(Rect2(35,-35,21,18), Color("#2c2836") if ending == "empty" else Color("#ffe4a0"))
	if ending == "empty":
		draw_line(Vector2(8,-70), Vector2(30,-60), Color("#2c2836"), 3)  # hole in the roof
	draw_line(Vector2(45,-35),Vector2(45,-17),Color("#986c63"),2)
	draw_line(Vector2(35,-26),Vector2(56,-26),Color("#986c63"),2)
	for i in (0 if ending == "empty" else 4):
		var rise := fposmod(elapsed * 7 + i * 6, 24)
		draw_rect(Rect2(53+rise*0.36,-80-rise,4,3),Color(0.94,0.84,0.82,0.55-rise/60))
