extends Control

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
var _footing := 0.0
var _scene_zoom := 1.0
var _human_offset := Vector2.ZERO
var _ginger_offset := Vector2.ZERO
var _caption_tween: Tween
var human: AnimatedSprite2D
var ginger: AnimatedSprite2D
@onready var opening = $Opening
@onready var ground: Sprite2D = $Ground
@onready var caption: PanelContainer = $Caption
@onready var next_button: Button = $Caption/Margin/Rows/Actions/Continue

func _ready() -> void:
	human = _story_sprite(HUMAN)
	ginger = _story_sprite(GINGER)
	_human_offset = human.position
	_ginger_offset = ginger.position
	$Caption/Margin/Rows/Actions/Skip.pressed.connect(_start_chapter)
	next_button.pressed.connect(_advance)
	next_button.grab_focus()
	resized.connect(update_backgrounds)
	caption.resized.connect(update_backgrounds)
	_show_line()
	update_backgrounds()
	_position_actors()

func _story_sprite(source: PackedScene) -> AnimatedSprite2D:
	var character := source.instantiate()
	var sprite: AnimatedSprite2D = character.get_node("AnimatedSprite2D").duplicate()
	character.free()
	add_child(sprite)
	move_child(sprite, caption.get_index())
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

func update_backgrounds() -> void:
	$Caption/Margin/Rows/Actions.vertical = size.x < 480.0
	_footing = maxf(size.y * 0.42, minf(size.y * 0.72, caption.position.y - 12.0))
	_scene_zoom = maxf(0.1, 2.0 * minf(size.x / 1152.0, size.y / 648.0))

	var house = opening.composite.get_node("BrokenHouse")
	var house_feet := Vector2(size.x * 0.32, _footing).round()
	var camera_center: Vector2 = house.world_anchor + (size * 0.5 - house_feet) / _scene_zoom
	opening.present(camera_center, Vector2.ONE * _scene_zoom, size, 1.0)
	ground.position.y = house_feet.y
	ground.scale = Vector2(1.0, 1.25) * _scene_zoom
	ground.region_rect.size.x = ceilf(size.x / _scene_zoom)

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
	beat_time += delta
	_position_actors()
	var light := smoothstep(0.0, 1.4, beat_time) if beat == 2 else 0.0
	var tint := Color("#8894aa").lerp(Color.WHITE, light)
	opening.display.modulate = tint
	ground.modulate = tint
	queue_redraw()

func _position_actors() -> void:
	var distance := minf(beat_time / 7.0, 1.0) * 0.17 if beat == 2 else 0.0
	var human_scale := _scene_zoom * 1.50
	var ginger_scale := _scene_zoom * 1.85
	human.scale = Vector2.ONE * human_scale
	ginger.scale = Vector2.ONE * ginger_scale
	var human_feet := Vector2(size.x * (0.55 - distance), ground.position.y)
	var ginger_feet := Vector2(size.x * (0.63 - distance), ground.position.y)
	human.position = (human_feet + _human_offset * human_scale).round()
	ginger.position = (ginger_feet + _ginger_offset * ginger_scale).round()


func _draw() -> void:
	if beat != 1:
		return
	for i in 26:
		var x := fposmod(i * 109.0 + beat_time * 560.0, size.x + 35.0)
		var y := fposmod(i * 59.0 - beat_time * 42.0, maxf(1.0, _footing))
		draw_line(Vector2(x - 24, y + 6), Vector2(x, y), Color("#d1ded882"), 2)
