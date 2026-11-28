extends CanvasLayer
## Staged in the 480 x 270 coordinate space of the swamp ending artwork.

const PERCHES := [Vector2(400, 249), Vector2(421, 213), Vector2(405, 176),
	Vector2(430, 138), Vector2(419, 100), Vector2(439, 63)]
var stage := Node2D.new()
var shade := ColorRect.new()
var camera_y := 264.0

func play(level: Node) -> void:
	name = "TreeClimb"
	layer = 75
	var matte := ColorRect.new()
	matte.color = Color.BLACK
	add_child(matte)
	matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(stage)
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tile: Sprite2D = level.get_node("ForestParallax/Destination/Display/RenderViewport/Composite/EndingTree/Tile")
	var sheet := (tile.texture as AtlasTexture).atlas
	for strip in 10:
		var plane := Sprite2D.new()
		plane.centered = false
		plane.texture = sheet
		plane.region_enabled = true
		plane.region_rect = Rect2(0, strip * 270, 480, 270)
		stage.add_child(plane)
	for ledge: Vector2 in PERCHES.slice(1):
		var bark := Polygon2D.new()
		bark.position = ledge
		bark.polygon = PackedVector2Array([Vector2(-13,-2),Vector2(4,0),Vector2(25,-3),Vector2(48,-13),Vector2(48,-5),Vector2(22,2),Vector2(5,4),Vector2(-9,1)])
		bark.color = Color("#62453b")
		stage.add_child(bark)
	var human := _actor(level.human.sprite, "Human", Vector2(378, 249), 13)
	var cat := _actor(level.ginger.sprite, "Ginger", PERCHES[0], 9)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color.BLACK
	get_viewport().size_changed.connect(_frame)
	_frame()
	var film := create_tween()
	film.tween_property(shade, "color:a", 0.0, 0.45)
	film.tween_interval(0.35)
	for i in range(1, PERCHES.size()):
		var perch: Vector2 = PERCHES[i]
		var last: Vector2 = PERCHES[i - 1]
		var human_start := Vector2(378,249) if i == 1 else last + Vector2(15,-1)
		film.tween_method(_leap.bind(cat, last, perch), 0.0, 1.0, 0.58)
		film.parallel().tween_method(_leap.bind(human, human_start, perch + Vector2(15,-1)), 0.0, 1.0, 0.76).set_delay(0.32)
		film.parallel().tween_method(_pan, last.y + 15, perch.y + 15, 1.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		film.tween_interval(0.12)
	film.tween_interval(0.65)
	film.tween_property(shade, "color:a", 1.0, 0.55)
	await film.finished

func _actor(source: AnimatedSprite2D, actor_name: String, feet: Vector2, foot_offset: int) -> AnimatedSprite2D:
	var actor := AnimatedSprite2D.new()
	actor.name = actor_name
	actor.sprite_frames = source.sprite_frames
	actor.offset.y = -foot_offset
	actor.position = feet
	stage.add_child(actor)
	actor.play(&"idle")
	return actor

func _leap(t: float, actor: AnimatedSprite2D, start: Vector2, end: Vector2) -> void:
	var cat := actor.name == &"Ginger"
	actor.flip_h = end.x < start.x
	actor.play(&"idle" if t >= 1.0 else &"jump")
	actor.position = start.lerp(end, t)
	actor.position.y -= sin(t * PI) * (14.0 if cat else 6.0)

func _pan(bottom: float) -> void:
	camera_y = bottom
	_frame()

func _frame() -> void:
	var viewport := get_viewport().get_visible_rect().size
	var zoom := maxf(viewport.x / 295.0, viewport.y / 155.0)
	stage.scale = Vector2.ONE * zoom
	stage.position = Vector2(viewport.x - 480.0 * zoom, minf(0.0, viewport.y - camera_y * zoom))
