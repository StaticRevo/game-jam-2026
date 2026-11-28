extends Control

const CharacterScale = preload("res://scripts/characters/campaign_character_scale.gd")
const Storm = preload("res://scripts/cinematics/tornado.gd")
const OPENING_RUN_TIME := 2.35
const AFTERMATH_WALK_TIME := 3.0
const HUMAN_STOP := 0.55
const GINGER_STOP := 0.665
const RUN_START := Vector2(0.265, 0.375)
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
var _house_feet := Vector2.ZERO
var _shake := Vector2.ZERO
var _camera_center := Vector2.ZERO
var _pan_x := 0.0
var _presented_pan_x := INF
var _bracing := false
var _scene_zoom := 1.0
var _human_offset := Vector2.ZERO
var _ginger_offset := Vector2.ZERO
var _caption_tween: Tween
var human: AnimatedSprite2D
var ginger: AnimatedSprite2D
@onready var opening = $Opening
@onready var tornado: Storm = $Tornado
@onready var cottage = $Cottage
@onready var ground: Sprite2D = $Ground
@onready var soil: ColorRect = $Ground/Soil
@onready var caption: PanelContainer = $Caption
@onready var next_button: Button = $Caption/Margin/Rows/Actions/Continue

func _ready() -> void:
	human = _story_sprite(HUMAN)
	ginger = _story_sprite(GINGER)
	var damaged = opening.composite.get_node("BrokenHouse")
	cottage.wreck = damaged.get_node("Tile").texture
	damaged.hide()
	opening.composite.get_node("GroundTrim").hide()
	_human_offset = human.position
	_ginger_offset = ginger.position
	$Caption/Margin/Rows/Actions/Skip.pressed.connect(_start_chapter)
	next_button.pressed.connect(_advance)
	next_button.disabled = true
	resized.connect(update_backgrounds)
	caption.resized.connect(update_backgrounds)
	_show_line()
	update_backgrounds()
	_present_frame()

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
	if leaving or next_button.disabled or beat == 1:
		return
	if beat == 2:
		_start_chapter()
		return
	beat = 1
	beat_time = 0.0
	next_button.disabled = true
	next_button.text = "Storm approaching"
	$Caption/Margin/Rows/Actions/Skip.grab_focus()
	human.flip_h = true
	ginger.flip_h = true
	_show_line()

func _enter_aftermath() -> void:
	beat = 2
	beat_time = 0.0
	_bracing = false
	human.play(&"walk")
	ginger.play(&"run")
	next_button.disabled = false
	next_button.text = "Begin Chapter 1"
	next_button.grab_focus()
	_show_line()

func update_backgrounds() -> void:
	$Caption/Margin/Rows/Actions.vertical = size.x < 480.0
	_footing = maxf(size.y * 0.42, minf(size.y * 0.72, caption.position.y - 12.0))
	_scene_zoom = maxf(0.1, 2.0 * minf(size.x / 1152.0, size.y / 648.0))

	var house = opening.composite.get_node("BrokenHouse")
	_house_feet = Vector2(size.x * 0.32, _footing).round()
	_camera_center = house.world_anchor + (size * 0.5 - _house_feet) / _scene_zoom
	_presented_pan_x = INF
	_update_opening_camera()
	ground.position.y = _house_feet.y
	ground.scale = Vector2(1.0, 1.25) * _scene_zoom
	ground.region_rect.size.x = ceilf(size.x / _scene_zoom) + 64.0
	# Continue the tile's solid bottom row past the viewport edge, including camera shake.
	soil.size = Vector2(ground.region_rect.size.x, ceilf((size.y - ground.position.y) / ground.scale.y) - soil.position.y + 4.0)

func _update_opening_camera() -> void:
	if _presented_pan_x == _pan_x:
		return
	_presented_pan_x = _pan_x
	var center := _camera_center - Vector2(_pan_x / _scene_zoom, 0.0)
	opening.present(center, Vector2.ONE * _scene_zoom, size, 1.0)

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
	tornado.stop_audio()
	next_button.disabled = true
	$Caption/Margin/Rows/Actions/Skip.disabled = true
	await create_tween().tween_property($Caption, "modulate:a", 0.0, 0.18).finished
	get_tree().change_scene_to_file("res://scenes/level_1.tscn")

func _unhandled_key_input(event: InputEvent) -> void:
	if not leaving and event.is_action_pressed(&"restart") and not event.is_echo():
		get_viewport().set_input_as_handled()
		tornado.stop_audio()
		get_tree().reload_current_scene()

func _process(delta: float) -> void:
	if leaving:
		return
	beat_time += delta
	if beat == 0 and beat_time >= OPENING_RUN_TIME and next_button.disabled:
		human.play(&"idle")
		ginger.play(&"idle")
		next_button.disabled = false
		next_button.grab_focus()
	if beat == 1:
		if beat_time >= Storm.DURATION:
			_enter_aftermath()
		elif beat_time >= 2.6 and beat_time < 3.45 and human.animation == &"idle":
			human.play(&"walk", -0.8, true)
			ginger.play(&"run", -0.6, true)
		elif beat_time >= 3.45 and beat_time < 6.1 and not _bracing:
			_bracing = true
			next_button.text = "Taking shelter"
			for actor in [human, ginger]:
				actor.play(&"jump")
				actor.set_frame_and_progress(0, 0.0)
				actor.pause()
		elif beat_time >= 6.1 and _bracing:
			_bracing = false
			human.play(&"idle")
			ginger.play(&"idle")
	elif beat == 2 and beat_time >= AFTERMATH_WALK_TIME and human.animation == &"walk":
		human.play(&"idle")
		ginger.play(&"idle")
	_present_frame()

func _present_frame() -> void:
	var clock := beat_time if beat == 1 else (Storm.DURATION if beat == 2 else -1.0)
	var gust := tornado.intensity(clock)
	var impact := smoothstep(3.25, 4.35, clock) * (1.0 - smoothstep(5.0, 6.45, clock))
	_shake = (Vector2(sin(clock * 31.0) * 1.7, sin(clock * 43.0) * 1.1) * impact * _scene_zoom).round()
	var opening_progress := smoothstep(0.0, OPENING_RUN_TIME, beat_time) if beat == 0 else 1.0
	_pan_x = roundf(22.0 * _scene_zoom * (1.0 - opening_progress))
	_update_opening_camera()
	opening.offset = _shake
	ground.position = Vector2(_pan_x - 32.0 * _scene_zoom, _house_feet.y) + _shake
	var night := Color("#8795ad").lerp(Color("#515973"), gust * 0.78)
	var tint := night.lerp(Color.WHITE, smoothstep(0.0, 1.55, beat_time) if beat == 2 else 0.0)
	opening.display.modulate = tint
	ground.modulate = tint
	cottage.modulate = tint
	human.modulate = tint.lerp(Color.WHITE, 0.22)
	ginger.modulate = human.modulate
	for layer_name in ["Pines", "Canopy"]:
		var foliage = opening.composite.get_node_or_null(layer_name)
		if foliage != null:
			for tile in foliage.get_children():
				if tile is Sprite2D:
					tile.skew = sin(clock * 5.2) * gust * 0.032
	var at := _house_feet + Vector2(_pan_x, 0) + _shake
	cottage.present(clock, at, _scene_zoom, tornado.funnel_at(clock, size, at, _scene_zoom), beat == 2)
	tornado.present(clock, size, at, _scene_zoom)
	_position_actors()

func _position_actors() -> void:
	var walk := smoothstep(0.0, AFTERMATH_WALK_TIME, beat_time) if beat == 2 else 0.0
	var retreat := 0.028 * smoothstep(2.6, 3.45, beat_time) if beat == 1 else 0.0
	var human_scale := _scene_zoom * 1.50 * CharacterScale.visual_factor(false)
	var ginger_scale := _scene_zoom * 1.85 * CharacterScale.visual_factor(true)
	human.scale = Vector2.ONE * human_scale
	ginger.scale = Vector2.ONE * ginger_scale

	var human_x := HUMAN_STOP - 0.17 * walk + retreat
	var ginger_x := GINGER_STOP - 0.17 * walk + retreat
	if beat == 0:
		var run := smoothstep(0.0, OPENING_RUN_TIME, beat_time)
		human_x = lerpf(RUN_START.x, HUMAN_STOP, run)
		ginger_x = lerpf(RUN_START.y, GINGER_STOP, run)
		if beat_time < OPENING_RUN_TIME:
			_stride_frame(human, &"run", (human_x - RUN_START.x) * size.x, 24.0)
			_stride_frame(ginger, &"run", (ginger_x - RUN_START.y) * size.x, 19.0)
	elif beat == 2 and beat_time < AFTERMATH_WALK_TIME:
		_stride_frame(human, &"walk", 0.17 * walk * size.x, 20.0)
		_stride_frame(ginger, &"run", 0.17 * walk * size.x, 19.0)
	var camera_offset := Vector2(_pan_x, 0.0) + _shake
	var human_feet := Vector2(size.x * human_x, _footing) + camera_offset
	var ginger_feet := Vector2(size.x * ginger_x, _footing) + camera_offset
	human.position = (human_feet + _human_offset * human_scale).round()
	ginger.position = (ginger_feet + _ginger_offset * ginger_scale).round()

func _stride_frame(actor: AnimatedSprite2D, clip: StringName, distance: float, stride_pixels: float) -> void:
	if actor.animation != clip:
		actor.play(clip)
	if actor.is_playing():
		actor.pause()
	var frame_count := actor.sprite_frames.get_frame_count(clip)
	var phase := fposmod(distance / (stride_pixels * actor.scale.x), 1.0) * frame_count
	actor.set_frame_and_progress(floori(phase), fposmod(phase, 1.0))
