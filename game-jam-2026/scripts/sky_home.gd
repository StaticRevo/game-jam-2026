extends Control

const HUMAN = preload("res://scenes/characters/soldier.tscn")
const GINGER = preload("res://scenes/characters/cat.tscn")
const ARRIVAL := 4.5
var elapsed := 0.0
var human: AnimatedSprite2D
var ginger: AnimatedSprite2D

func _ready() -> void:
	human = walking_sprite(HUMAN, "walk")
	ginger = walking_sprite(GINGER, "run")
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
	if progress >= 1 and not $Caption/Margin/Rows/Continue.visible:
		human.play("idle")
		ginger.play("idle")
		$Caption/Margin/Rows/Story.text = "Ginger curled up on the doorstep. The roof held, the floor was dry, and there was room for two. We were home."
		$Caption/Margin/Rows/Continue.show()
		$Caption/Margin/Rows/Continue.grab_focus()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#686e99"))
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
	draw_rect(Rect2(35,-35,21,18), Color("#ffe4a0"))
	draw_line(Vector2(45,-35),Vector2(45,-17),Color("#986c63"),2)
	draw_line(Vector2(35,-26),Vector2(56,-26),Color("#986c63"),2)
	for i in 4:
		var rise := fposmod(elapsed * 7 + i * 6, 24)
		draw_rect(Rect2(53+rise*0.36,-80-rise,4,3),Color(0.94,0.84,0.82,0.55-rise/60))
