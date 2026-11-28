extends PanelContainer

const GOLD := Color("#ffe1ad")
@export var title_board := false

func _ready() -> void:
	var wood := StyleBoxFlat.new()
	wood.bg_color = Color("#493126")
	wood.border_color = Color("#a67a50")
	wood.set_border_width_all(3)
	wood.shadow_color = Color("#100b09b0")
	wood.shadow_size = 8
	if title_board:
		wood.bg_color = Color("#865237")
		wood.border_color = Color("#bb8455")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		wood.set_content_margin(side, 24 if title_board else 14)
	add_theme_stylebox_override("panel", wood)

func _draw() -> void:
	for y in range(26, int(size.y) - 4, 26):
		draw_line(Vector2(3, y), Vector2(size.x - 3, y), Color("#2b1c16"), 2)
		draw_line(Vector2(3, y + 2), Vector2(size.x - 3, y + 2), Color("#604232"), 1)
	for x in [8.0, size.x - 8.0]:
		for y in [8.0, size.y - 8.0]:
			draw_rect(Rect2(x - 2, y - 2, 4, 4), Color("#a8a095"))
			draw_line(Vector2(x - 1, y + 1), Vector2(x + 1, y - 1), Color("#56483d"), 1)

static func style_button(button: Button, title_board := false) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#2a1c17")
		style.border_color = Color("#926345")
		style.set_border_width_all(2)
		if title_board:
			style.bg_color = Color("#533526")
			style.border_color = Color("#69432e")
		match state:
			"hover", "pressed":
				style.bg_color = Color("#533527")
				style.border_color = Color("#d3a36a")
				if title_board and state == "hover":
					style.bg_color = Color("#72492d")
					style.border_color = GOLD
					style.shadow_color = Color("#ffd28077")
					style.shadow_size = 6
			"disabled":
				style.bg_color = Color("#372824")
			"focus":
				style.bg_color = Color.TRANSPARENT
				style.border_color = GOLD
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			style.set_content_margin(side, 8)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", GOLD)
