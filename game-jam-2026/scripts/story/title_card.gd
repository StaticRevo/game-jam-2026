class_name TitleCard
extends CanvasLayer
## A story card at the start of a scene: black screen, title and a few lines,
## then it fades away. Leave lines empty for a short level-name banner.

@export var title: String = "The Lost Whiskers"
@export_multiline var lines: String = ""
## How long the card stays before fading.
@export var hold_time: float = 3.0
@export var fade_time: float = 0.8
## true: full black screen. false: just a banner over the game.
@export var full_screen: bool = true

var _bg: ColorRect
var _box: VBoxContainer


func _ready() -> void:
	layer = 20
	_bg = ColorRect.new()
	_bg.color = Color(0.03, 0.02, 0.06, 1.0 if full_screen else 0.0)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_box = VBoxContainer.new()
	_box.set_anchors_preset(Control.PRESET_FULL_RECT if full_screen else Control.PRESET_CENTER_TOP)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 14)
	if not full_screen:
		_box.position.y = 150
		_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_box)
	_label(title, 32, Color(1.0, 0.7, 0.3))
	if lines != "":
		_label(lines, 14, Color(0.92, 0.9, 1.0))
	_box.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_box, "modulate:a", 1.0, 0.6)
	t.tween_interval(hold_time)
	t.tween_property(_box, "modulate:a", 0.0, fade_time)
	if full_screen:
		t.parallel().tween_property(_bg, "color:a", 0.0, fade_time)
	t.tween_callback(queue_free)


func _label(text: String, size: int, col: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	_box.add_child(l)
