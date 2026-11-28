extends Control
## Debug: pick your choices, then jump straight to any level or the ending.
## Open scenes/debug/story_jump.tscn and press F6 (Run Current Scene).

const LINES := {
	"mice_help": ["l1_mouse", "You shared your lunch with a hungry mouse, so the swamp mice came to help you."],
	"frightened_mouse": ["l1_mouse", "The fleeing mouse knocked the spillway wide open and woke a guard in the ruins."],
	"dog_follows": ["l1_dog", "You made friends with the dog, so it followed you and held the pedal."],
	"startled_dog": ["l1_dog", "The dog bolted through the spillway gate. A flash flood swept the low trail."],
	"owl_helps": ["l2_owlet", "You lifted a lost owlet back to its branch, so its mother flipped the high switch for you in the Sky Ruins."],
	"owl_angry": ["l2_owlet", "Ginger chased a lost owlet. Its cries woke an extra guard in the Sky Ruins."],
}
const PRESETS := {
	"Kind run": {"mouse": "mice_help", "dog": "dog_follows", "owl": "owl_helps"},
	"Mixed run": {"mouse": "mice_help", "dog": "", "owl": "owl_angry"},
	"Unkind run": {"mouse": "frightened_mouse", "dog": "startled_dog", "owl": "owl_angry"},
}

var pick := {"mouse": "", "dog": "", "owl": ""}
var menus := {}
var summary: Label

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#24223a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var rows := VBoxContainer.new()
	rows.position = Vector2(40, 24)
	rows.add_theme_constant_override("separation", 8)
	add_child(rows)
	rows.add_child(_label("STORY JUMP (debug)", 24))
	rows.add_child(_label("1. Pick a preset or set each choice", 16))
	var presets := HBoxContainer.new()
	for preset_name: String in PRESETS:
		presets.add_child(_button(preset_name, _apply_preset.bind(preset_name)))
	rows.add_child(presets)
	_menu(rows, "mouse", "Level 1 mouse:", ["(none)", "mice_help", "frightened_mouse"], ["no choice", "fed (kind)", "pounced (unkind)"])
	_menu(rows, "dog", "Level 1 dog:", ["(none)", "dog_follows", "startled_dog"], ["no choice", "petted (kind)", "hissed (unkind)"])
	_menu(rows, "owl", "Level 2 owlet:", ["(none)", "owl_helps", "owl_angry"], ["no choice", "lifted (kind)", "chased (unkind)"])
	summary = _label("", 15)
	rows.add_child(summary)
	rows.add_child(_label("2. Jump to", 16))
	var jumps := HBoxContainer.new()
	jumps.add_child(_button("Level 1", _jump.bind("level_1")))
	jumps.add_child(_button("Level 2 (right version)", _jump.bind("level_2")))
	jumps.add_child(_button("Level 3", _jump.bind("level_3")))
	jumps.add_child(_button("Ending", _jump.bind("ending")))
	rows.add_child(jumps)
	_refresh()

func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	return label

func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	return button

func _menu(rows: VBoxContainer, slot: String, title: String, events: Array, names: Array) -> void:
	var row := HBoxContainer.new()
	var label := _label(title, 16)
	label.custom_minimum_size.x = 160
	row.add_child(label)
	var menu := OptionButton.new()
	for i in names.size():
		menu.add_item(names[i])
		menu.set_item_metadata(i, "" if events[i] == "(none)" else events[i])
	menu.item_selected.connect(func(index: int) -> void:
		pick[slot] = menu.get_item_metadata(index)
		_refresh())
	row.add_child(menu)
	rows.add_child(row)
	menus[slot] = menu

func _apply_preset(preset_name: String) -> void:
	pick = PRESETS[preset_name].duplicate()
	for slot: String in menus:
		var menu: OptionButton = menus[slot]
		for i in menu.item_count:
			if menu.get_item_metadata(i) == pick[slot]:
				menu.select(i)
	_refresh()

func _set_story(include_owl: bool) -> void:
	StoryState.reset_all()
	for slot in ["mouse", "dog", "owl"]:
		var event: String = pick[slot]
		if event == "" or (slot == "owl" and not include_owl):
			continue
		StoryState.set_choice(LINES[event][0], event, 1.0, LINES[event][1])

func _refresh() -> void:
	_set_story(true)
	var Home = load("res://scripts/sky_home.gd")
	summary.text = "Level 2 will be: %s     Ending will be: %s" % [_level_2_scene().get_file().get_basename(), Home.ENDINGS[Home.ending_for(Home.kindness())][0]]

func _level_2_scene() -> String:
	if pick.dog == "startled_dog":
		return "res://scenes/level_2_flash_flood.tscn"
	if pick.mouse == "frightened_mouse":
		return "res://scenes/level_2_high_water.tscn"
	return "res://scenes/level_2.tscn"

func _jump(where: String) -> void:
	match where:
		"level_1":
			StoryState.reset_all()
			get_tree().change_scene_to_file("res://scenes/level_1.tscn")
		"level_2":
			_set_story(false)
			StoryState._level_id = "level_1"
			get_tree().change_scene_to_file(_level_2_scene())
		"level_3":
			_set_story(true)
			StoryState._level_id = "level_2"
			get_tree().change_scene_to_file("res://scenes/level_3.tscn")
		"ending":
			_set_story(true)
			get_tree().change_scene_to_file("res://scenes/sky_home.tscn")
