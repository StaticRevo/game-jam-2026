class_name StoryRecapLabel
extends Label
## Shows the "Because of you..." lines, popping in one at a time on a panel.
## Put it under a CanvasLayer. The artist's ending scene can use one on top
## of the picture.

@export var title: String = "Because of you..."
## false: only this level's lines. true: everything this game (use for the ending).
@export var show_whole_game: bool = true
## Wait this long before showing (e.g. until a title card has faded).
@export var start_delay: float = 0.0
## Seconds between each line popping in.
@export var line_delay: float = 0.9
## Seconds the box stays after the last line. 0 = stays on screen.
@export var hide_after: float = 5.0
## Centre the box at the top of the screen (turn off to place it yourself).
@export var center_top: bool = true
@export var top_margin: float = 175.0
@export var panel_color: Color = Color(0.08, 0.06, 0.12, 0.82)
@export var border_color: Color = Color(1.0, 0.65, 0.2, 1.0)


func _ready() -> void:
	visible = false
	var box := StyleBoxFlat.new()
	box.bg_color = panel_color
	box.border_color = border_color
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(10)
	add_theme_stylebox_override("normal", box)
	_show.call_deferred()


func _show() -> void:
	var lines := StoryState.recap() if show_whole_game else StoryState.level_recap()
	if lines.is_empty():
		return
	text = title
	_fit()
	visible = true
	modulate.a = 0.0
	pivot_offset = Vector2(0, 0)
	var t := create_tween()
	t.tween_interval(start_delay)
	t.tween_property(self, "modulate:a", 1.0, 0.4)
	for line in lines:
		t.tween_interval(line_delay)
		t.tween_callback(_add_line.bind(line))
	if hide_after > 0.0:
		t.tween_interval(hide_after)
		t.tween_property(self, "modulate:a", 0.0, 0.8)
		t.tween_callback(hide)


func _add_line(line: String) -> void:
	text += "\n> " + line
	_fit()
	scale = Vector2(1.04, 1.04)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.15)


func _fit() -> void:
	reset_size()  # let the panel grow to fit the text
	pivot_offset = size / 2.0
	if center_top:
		position = Vector2((get_viewport_rect().size.x - size.x) / 2.0, top_margin)
