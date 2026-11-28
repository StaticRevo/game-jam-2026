extends Control

const LEAVES := preload("res://assets/AssetsChris/pvfx-foundry-thirteen-spritesheets/effects/ambient/falling-leaves/strict/grid/sprite-sheet.png")
const DUST := preload("res://assets/AssetsChris/pvfx-foundry-thirteen-spritesheets/effects/ambient/dust-motes/lit/grid/sprite-sheet.png")
const FIREFLIES := preload("res://assets/AssetsChris/pvfx-foundry-thirteen-spritesheets/effects/ambient/fireflies/lit/grid/sprite-sheet.png")
const LEAF_SHADER := preload("res://ui/menu_green_leaves.gdshader")
const ForestLoop := preload("res://ui/forest_loop.gd")
const LEAF_REGIONS := [
	Rect2(28, 24, 6, 6),
	Rect2(29, 53, 6, 6),
	Rect2(77, 54, 6, 6),
	Rect2(121, 94, 6, 6),
]

@export_range(0, 30) var leaf_count := 14
@export_range(0, 20) var dust_count := 8
@export_range(0, 20) var firefly_count := 9

var _leaf_textures: Array[AtlasTexture] = []
var _ambient_bounds := Vector2.ZERO
@onready var _forest := get_parent() as ForestLoop


func _ready() -> void:
	visibility_changed.connect(_sync_visibility)
	_sync_visibility()
	_forest.resized.connect(_update_ambient_bounds)
	_update_ambient_bounds()
	var green_leaves := ShaderMaterial.new()
	green_leaves.shader = LEAF_SHADER
	for region in LEAF_REGIONS:
		_leaf_textures.append(_atlas(LEAVES, region))
	for index in leaf_count:
		var leaf := Sprite2D.new()
		leaf.material = green_leaves
		add_child(leaf)
		_fall(leaf, randf_range(0.06, 0.97))

	var dust_frames := _frames(DUST, Vector2i(96, 96), 32)
	for index in dust_count:
		_spawn_patch(dust_frames, false, index)
	var firefly_frames := _frames(FIREFLIES, Vector2i(96, 64), 40)
	for index in firefly_count:
		_spawn_patch(firefly_frames, true, index)


func _sync_visibility() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED


func _update_ambient_bounds() -> void:
	_ambient_bounds = _forest.ambient_vertical_bounds()


func _atlas(sheet: Texture2D, region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = sheet
	texture.region = region
	texture.filter_clip = true
	return texture


func _frames(sheet: Texture2D, cell: Vector2i, count: int) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.set_animation_speed(&"default", 12.5)
	for index in count:
		var origin := Vector2i(index % 8, floori(index / 8.0)) * cell
		frames.add_frame(&"default", _atlas(sheet, Rect2(Vector2(origin), Vector2(cell))))
	return frames


func _fall(leaf: Sprite2D, start: float = 0.0) -> void:
	leaf.texture = _leaf_textures.pick_random()
	leaf.scale = Vector2.ONE * randf_range(1.25, 2.6)
	var opacity := randf_range(0.72, 0.97)
	var radius := leaf.texture.get_size().length() * leaf.scale.x * 0.5
	var spawn_x := randf()
	var sway := randf_range(18.0, 50.0)
	var drift := randf_range(-95.0, 95.0)
	var phase := randf_range(0.0, TAU)
	var duration := randf_range(12.0, 21.0)
	var place := func(progress: float) -> void:
		var swing := sin(phase + progress * TAU * 3.0)
		var end_y := _ambient_bounds.y - radius - 2.0
		leaf.position = Vector2(size.x * spawn_x + sway * swing + drift * progress, lerpf(-22.0, end_y, progress)).round()
		leaf.rotation = swing * 0.85 + progress * 2.5
		leaf.modulate.a = opacity * (1.0 - smoothstep(0.84, 1.0, progress))

	place.call(start)
	var motion := create_tween()
	motion.tween_method(place, start, 1.0, duration * (1.0 - start))
	motion.tween_interval(randf_range(0.0, 1.4))
	motion.tween_callback(_fall.bind(leaf))


func _spawn_patch(frames: SpriteFrames, fireflies: bool, index: int) -> void:
	var patch := AnimatedSprite2D.new()
	patch.sprite_frames = frames
	add_child(patch)
	_drift_patch(patch, fireflies, index % 2 == 0, randf_range(0.19, 0.75))


func _drift_patch(patch: AnimatedSprite2D, fireflies: bool, left_side: bool, start: float = 0.0) -> void:
	var x := randf_range(0.04, 0.47)
	var anchor_x := x if left_side else 1.0 - x
	var height := randf_range(0.24, 0.88) if fireflies else randf_range(0.02, 0.21)
	var drift_x := randf_range(-48.0, 48.0)
	var drift_y := randf_range(-0.13, 0.04) if fireflies else randf_range(0.22, 0.42)
	var opacity := randf_range(0.65, 0.95) if fireflies else randf_range(0.26, 0.48)
	var duration := randf_range(9.0, 18.0)
	patch.scale = Vector2.ONE * randf_range(1.45, 2.5)
	patch.flip_h = randf() < 0.5
	patch.play(&"default", randf_range(0.8, 1.15))
	patch.set_frame_and_progress(randi_range(0, patch.sprite_frames.get_frame_count(&"default") - 1), randf())
	var half_height := patch.sprite_frames.get_frame_texture(&"default", 0).get_height() * patch.scale.y * 0.5
	var place := func(progress: float) -> void:
		var y := lerpf(_ambient_bounds.x, _ambient_bounds.y, height + drift_y * progress)
		patch.position = Vector2(size.x * anchor_x + drift_x * progress, minf(y, _ambient_bounds.y - half_height - 2.0)).round()
		patch.modulate.a = opacity * smoothstep(0.0, 0.18, progress) * (1.0 - smoothstep(0.74, 1.0, progress))

	place.call(start)
	var motion := create_tween()
	motion.tween_method(place, start, 1.0, duration * (1.0 - start))
	motion.tween_callback(_drift_patch.bind(patch, fireflies, not left_side))
