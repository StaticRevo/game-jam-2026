extends Sprite2D

const SHEET = preload("res://assets/sprites/level_1/owl_sheet.png")
var flying := false
var elapsed := 0.0

func _ready() -> void:
	texture = SHEET
	hframes = 4
	vframes = 2
	scale = Vector2.ONE * 0.085
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func set_flying(value: bool) -> void:
	flying = value
	elapsed = 0.0

func enter_from_offscreen(world_y: float, from_right: bool) -> void:
	var viewport_bounds := get_viewport_rect()
	var canvas := get_viewport().get_canvas_transform()
	var half_width := canvas.basis_xform(Vector2(get_rect().size.x * absf(global_scale.x) * 0.5, 0)).length()
	var margin := half_width + 8.0
	var screen_x := viewport_bounds.end.x + margin if from_right else viewport_bounds.position.x - margin
	var screen_y := (canvas * Vector2(0, world_y)).y
	screen_y = clampf(screen_y, viewport_bounds.position.y + viewport_bounds.size.y * 0.2, viewport_bounds.get_center().y)
	global_position = canvas.affine_inverse() * Vector2(screen_x, screen_y)
	flip_h = from_right
	set_flying(true)
	show()

func _process(delta: float) -> void:
	elapsed += delta
	frame = 4 + floori(elapsed * 8) % 4 if flying else floori(elapsed * 2.5) % 4
