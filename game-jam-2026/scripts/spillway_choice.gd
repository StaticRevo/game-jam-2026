extends ColorRect

signal decided(path: String)
const PATHS := ["res://scenes/level_2.tscn", "res://scenes/level_2_high_water.tscn", "res://scenes/level_2_flash_flood.tscn"]
const ACTS := ["Wedge the gate shut", "Lift the gate one notch", "Pull the gate free"]
const EFFECTS := [
	"The log holds. Two shallow pools spill across Deepwood Swamp.",
	"High Water is the hardest route. Four pools cover the trail, the platforms are narrow, and the mushrooms ask for seven notes.",
	"Flash Flood fills three hollows. The mushrooms ask for five notes, and a guard flees to dry ground."
]
var selected := -1
var flow := 0.0
var clock := 0.0
var line := Label.new()
var actions := VBoxContainer.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("#17212c")
	var box := VBoxContainer.new()
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.anchor_left = 0.12
	box.anchor_right = 0.88
	box.anchor_top = 0.45
	box.anchor_bottom = 0.98
	box.add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "The garden spillway"
	title.theme_type_variation = &"HeadingLabel"
	box.add_child(title)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.text = "A log is wedged in the old water gate. The stream beyond it runs straight into Deepwood Swamp."
	box.add_child(line)
	box.add_child(actions)
	for i in ACTS.size():
		var button := Button.new()
		button.text = ACTS[i]
		button.pressed.connect(choose.bind(i))
		actions.add_child(button)
	actions.get_child(0).grab_focus()

func choose(which: int) -> void:
	if selected >= 0:
		return
	selected = which
	actions.hide()
	line.text = EFFECTS[which]
	var motion := create_tween()
	motion.tween_property(self,"flow",1.0,1.25)
	motion.tween_interval(3.0)
	await motion.finished
	decided.emit(PATHS[which])

func _process(delta: float) -> void:
	clock += delta
	queue_redraw()

func _draw() -> void:
	var unit := minf(size.x / 360.0, size.y / 215.0)
	draw_set_transform(Vector2(size.x * 0.5, size.y * 0.34), 0, Vector2.ONE * unit)
	draw_circle(Vector2(90,-37),13,Color("#ead59d"))
	for i in 12:
		var x := -162 + i * 29
		var h := 19 + i * 7 % 28
		draw_colored_polygon(PackedVector2Array([Vector2(x-13,1),Vector2(x,-h),Vector2(x+13,1)]),Color("#365350"))
	draw_rect(Rect2(-160,0,320,15),Color("#514349"))
	draw_rect(Rect2(-160,-11,138,17),Color("#4d9298"))
	var strength := [0.0, 0.5, 1.0][maxi(0,selected)] as float
	var rise := strength * flow
	draw_rect(Rect2(-20,6-rise*14,180,4+rise*14),Color("#72b5ad"))
	for i in 11:
		var x := fposmod(i*17+clock*(8+rise*36),180)-20
		draw_line(Vector2(x,8-rise*14),Vector2(x+5,8-rise*14),Color("#b4d8c5"),1)
	draw_rect(Rect2(-28,-32,4,44),Color("#976f51"))
	draw_rect(Rect2(-12,-32,4,44),Color("#976f51"))
	draw_rect(Rect2(-30,-33,24,4),Color("#c09564"))
	draw_rect(Rect2(-24,-19-rise*19,12,27),Color("#ba8659"))
	draw_set_transform(Vector2(size.x*0.5,size.y*0.34)+Vector2(-33+rise*87,2-rise*9)*unit, -0.25+rise*1.8, Vector2.ONE*unit)
	draw_rect(Rect2(-10,-3,20,6),Color("#d4ab73"))
