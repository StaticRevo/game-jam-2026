extends PanelContainer

var _key := Label.new()
var _caption := Label.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override(&"panel", _style(Color("#33241be8"), Color("#a88356"), 4))
	modulate.a = 0.0
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 6)
	add_child(row)
	var keycap := PanelContainer.new()
	keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keycap.add_theme_stylebox_override(&"panel", _style(Color("#5d432b"), Color("#d3ad71"), 3))
	row.add_child(keycap)
	keycap.add_child(_key)
	row.add_child(_caption)
	for label in [_key, _caption]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.theme_type_variation = &"HeadingLabel"
		label.add_theme_font_size_override(&"font_size", 8)

func _style(fill: Color, edge: Color, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	for side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
		style.set_content_margin(side, padding)
	return style

func update_prompt(delta: float, target: Node2D, label: String, allowed: bool) -> void:
	var show_prompt := allowed and is_instance_valid(target) and not label.is_empty()
	modulate.a = 0.0 if not allowed else move_toward(modulate.a, 1.0 if show_prompt else 0.0, delta * 13.0)
	visible = modulate.a > 0.0
	if not show_prompt:
		return
	_key.text = interaction_key()
	_caption.text = label
	reset_size()
	var viewport := get_viewport().get_visible_rect().size
	var origin := target.get_global_transform_with_canvas() * Vector2(0, -38)
	position = (origin - Vector2(size.x * 0.5, size.y)).clamp(Vector2(8, 8), (viewport - size - Vector2(8, 8)).max(Vector2(8, 8)))

static func interaction_key() -> String:
	for event in InputMap.action_get_events(&"interact"):
		if event is InputEventKey:
			return OS.get_keycode_string(event.keycode if event.keycode != KEY_NONE else event.physical_keycode)
	return "E"
