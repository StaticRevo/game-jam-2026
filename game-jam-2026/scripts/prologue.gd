extends "res://ui/storm_backdrop.gd"

const HUMAN = preload("res://scenes/characters/soldier.tscn")
const GINGER = preload("res://scenes/characters/cat.tscn")
const STORY := [
	"Ginger woke me scratching at the door. I scooped her up and ran outside, still wearing my slippers.",
	"We watched the wind peel the roof off our cottage. Through the kitchen window I could see the shelves tipping, one after another.",
	"By morning the walls were still standing, but we couldn't live there anymore. Ginger slipped back into the wrecked kitchen. The way out was through the garden. Beyond it, we'd have to find a new home."
]

var beat := 0
var beat_time := 0.0
var leaving := false
var _caption_tween: Tween
var human: AnimatedSprite2D
var ginger: AnimatedSprite2D
@onready var next_button: Button = $Caption/Margin/Rows/Actions/Continue

func _ready() -> void:
	human = _story_sprite(HUMAN)
	ginger = _story_sprite(GINGER)
	$Caption/Margin/Rows/Actions/Skip.pressed.connect(_start_chapter)
	next_button.pressed.connect(_advance)
	next_button.grab_focus()
	resized.connect(_fit_caption)
	_fit_caption()
	_show_line()

func _story_sprite(source: PackedScene) -> AnimatedSprite2D:
	var character := source.instantiate()
	var sprite: AnimatedSprite2D = character.get_node("AnimatedSprite2D").duplicate()
	character.free()
	add_child(sprite)
	move_child(sprite, 0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.play("idle")
	return sprite

func _advance() -> void:
	if leaving:
		return
	if beat == STORY.size() - 1:
		_start_chapter()
		return
	beat += 1
	beat_time = 0.0
	_show_line()
	if beat == 2:
		human.flip_h = true
		ginger.flip_h = true
		human.play("walk")
		ginger.play("run")
		next_button.text = "Begin Chapter 1"

func _fit_caption() -> void:
	$Caption/Margin/Rows/Actions.vertical = size.x < 480.0

func _show_line() -> void:
	var story := $Caption/Margin/Rows/Story as Label
	story.text = STORY[beat]
	if _caption_tween != null:
		_caption_tween.kill()
	story.modulate.a = 0.0
	_caption_tween = create_tween()
	_caption_tween.tween_property(story, "modulate:a", 1.0, 0.18)

func _start_chapter() -> void:
	if leaving:
		return
	leaving = true
	next_button.disabled = true
	$Caption/Margin/Rows/Actions/Skip.disabled = true
	await create_tween().tween_property($Caption, "modulate:a", 0.0, 0.18).finished
	get_tree().change_scene_to_file("res://scenes/level_1.tscn")

func _process(delta: float) -> void:
	super._process(delta)
	beat_time += delta
	var distance := minf(beat_time / 7.0, 1.0) * 0.17 if beat == 2 else 0.0
	human.position = size * Vector2(0.53 - distance, 0.65)
	ginger.position = size * Vector2(0.59 - distance, 0.67)
	var unit := minf(size.x / 480.0, size.y / 270.0)
	human.scale = Vector2.ONE * unit * 1.5
	ginger.scale = Vector2.ONE * unit

func _draw() -> void:
	super._draw()
	var unit := minf(size.x / 480.0, size.y / 270.0)
	var footing := size * Vector2(0.33, 0.66)
	draw_rect(Rect2(footing + Vector2(-50, -1) * unit, Vector2(100, 7) * unit), Color("#777078"))
	var gust := smoothstep(0.0, 3.2, beat_time) if beat == 1 else 0.0
	draw_set_transform(footing, 0.0, Vector2.ONE * unit)
	draw_rect(Rect2(-45,-50,90,50), Color("#aa7961"))
	for y in range(-45,0,8):
		draw_line(Vector2(-45,y), Vector2(45,y), Color("#875d54"), 1.5)
	draw_rect(Rect2(9,-32,18,32),Color("#59424b"))
	draw_rect(Rect2(-31,-32,20,18),Color("#f2c68e"))
	draw_line(Vector2(-21,-32),Vector2(-21,-14),Color("#72514d"),2)
	draw_line(Vector2(-31,-23),Vector2(-11,-23),Color("#72514d"),2)
	if beat > 0:
		draw_polyline(PackedVector2Array([Vector2(-2,-50),Vector2(-7,-38),Vector2(-3,-31),Vector2(-9,-20)]),Color("#664754"),2)
	if beat < 2 and gust < 1.0:
		var displacement := Vector2(size.x * 0.78 * gust, -size.y * 0.88 * gust)
		draw_set_transform(footing + displacement, -0.5 * gust, Vector2.ONE * unit)
		draw_rect(Rect2(21,-80,10,32), Color("#694957"))
		draw_colored_polygon(PackedVector2Array([Vector2(-54,-47), Vector2(-4,-84), Vector2(53,-47)]),Color("#593c50"))
		draw_line(Vector2(-53,-46),Vector2(-4,-82),Color("#c17c73"),3)
	draw_set_transform(Vector2.ZERO)
	if beat == 1:
		for i in 26:
			var x := fposmod(i * 109.0 + elapsed * 560.0, size.x + 35.0)
			var y := fposmod(i * 59.0 - elapsed * 42.0, size.y * 0.7)
			draw_line(Vector2(x-24,y+6), Vector2(x,y),Color("#d1ded882"),2)
