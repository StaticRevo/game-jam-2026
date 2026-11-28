extends Control

const WoodPanel = preload("res://ui/wood_panel.gd")
const StormBackdrop = preload("res://ui/storm_backdrop.gd")
const SettingsService = preload("res://ui/player_settings.gd")
const MenuSounds = preload("res://ui/menu_sounds.gd")
@onready var player_settings := SettingsService.for_tree(get_tree()) as SettingsService

signal closed

const LABELS := {
	&"move_left": "Move left", &"move_right": "Move right", &"jump": "Jump",
	&"speed_boost": "Boost", &"switch_character": "Switch character", &"interact": "Interact",
	&"attack": "Attack", &"drop_weapon": "Drop weapon", &"rewind": "Rewind",
	&"open_inventory": "Inventory", &"toggle_stats": "Stats", &"pause_game": "Pause",
	&"restart": "Restart level",
}
var binding_buttons := {}
var waiting_for: StringName
var status: Label
var back: Button
var save_failed := false

func _ready() -> void:
	var background := StormBackdrop.new()
	background.storm_floor = true
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	var center := CenterContainer.new()
	margin.add_child(center)
	var panel := WoodPanel.new()
	center.add_child(panel)
	var content := VBoxContainer.new()
	panel.add_child(content)
	content.add_theme_constant_override("separation", 12)
	var title := Label.new()
	title.text = "Settings"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", WoodPanel.GOLD)
	title.add_theme_font_size_override("font_size", 32)
	content.add_child(title)

	var tabs := TabContainer.new()
	tabs.name = "Pages"
	tabs.tab_alignment = TabBar.ALIGNMENT_CENTER
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(tabs)
	_build_graphics(_add_page(tabs, "Graphics"))
	_build_volume(_add_page(tabs, "Volume"))
	_build_keybinds(_add_page(tabs, "Keybinds"))

	# Keep this row in the layout on every tab, including when empty.
	status = Label.new()
	status.custom_minimum_size.y = 40
	status.max_lines_visible = 2
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	content.add_child(status)
	tabs.tab_changed.connect(func(_tab: int) -> void:
		waiting_for = &""
		if not save_failed:
			status.text = ""
		_refresh_bindings()
	)
	resized.connect(_fit_panel.bind(panel))
	_fit_panel(panel)

	back = Button.new()
	back.text = "Back"
	content.add_child(back)
	WoodPanel.style_button(back)
	MenuSounds.bind(back)
	back.pressed.connect(_close)
	_refresh_bindings()
	back.grab_focus()

func _fit_panel(panel: Control) -> void:
	panel.custom_minimum_size = Vector2(clampf(size.x - 48.0, 300.0, 600.0), clampf(size.y - 48.0, 240.0, 620.0))

func _add_page(tabs: TabContainer, page_name: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = page_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.follow_focus = true
	tabs.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	scroll.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	margin.add_child(page)
	return page

func _build_graphics(page: VBoxContainer) -> void:
	var fullscreen := CheckButton.new()
	fullscreen.text = "Fullscreen"
	fullscreen.button_pressed = player_settings.fullscreen
	page.add_child(fullscreen)
	MenuSounds.bind(fullscreen)

	var resolution := OptionButton.new()
	for size_option: Vector2i in SettingsService.WINDOW_SIZES:
		resolution.add_item("%d × %d" % [size_option.x, size_option.y])
	resolution.select(SettingsService.WINDOW_SIZES.find(player_settings.resolution))
	resolution.disabled = player_settings.fullscreen
	var label := Label.new()
	label.text = "Window resolution"
	page.add_child(label)
	page.add_child(resolution)
	var hint := Label.new()
	hint.text = "Fullscreen uses your display’s resolution. Window sizes are limited to the available screen area."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(hint)
	fullscreen.toggled.connect(func(enabled: bool) -> void:
		player_settings.set_fullscreen(enabled)
		resolution.disabled = enabled
	)
	resolution.item_selected.connect(func(index: int) -> void:
		player_settings.set_resolution(SettingsService.WINDOW_SIZES[index])
	)

func _build_volume(page: VBoxContainer) -> void:
	var volume_label := Label.new()
	page.add_child(volume_label)
	var slider := HSlider.new()
	slider.custom_minimum_size.y = 28
	slider.value = player_settings.volume
	page.add_child(slider)
	volume_label.text = "Master volume  %d%%" % slider.value
	slider.value_changed.connect(func(value: float) -> void:
		player_settings.set_volume(value)
		volume_label.text = "Master volume  %d%%" % value
	)

func _build_keybinds(page: VBoxContainer) -> void:
	var label := Label.new()
	label.text = "Character facing"
	page.add_child(label)
	var facing := OptionButton.new()
	facing.name = "CharacterFacing"
	facing.add_item("Keyboard movement")
	facing.add_item("Mouse cursor")
	facing.select(int(player_settings.face_mouse))
	page.add_child(facing)
	facing.item_selected.connect(func(index: int) -> void:
		player_settings.face_mouse = index == 1
	)
	for action in LABELS:
		var button := Button.new()
		button.custom_minimum_size.y = 34
		page.add_child(button)
		WoodPanel.style_button(button)
		MenuSounds.bind(button)
		button.pressed.connect(_begin_rebind.bind(action))
		binding_buttons[action] = button
	var reset := Button.new()
	reset.text = "Reset Controls"
	page.add_child(reset)
	WoodPanel.style_button(reset)
	MenuSounds.bind(reset)
	reset.pressed.connect(func() -> void:
		waiting_for = &""
		player_settings.reset_keys()
		facing.select(int(player_settings.face_mouse))
		status.text = "Default controls restored."
		_refresh_bindings()
	)

func _begin_rebind(action: StringName) -> void:
	if waiting_for == action:
		waiting_for = &""
		status.text = "Rebind cancelled."
	else:
		waiting_for = action
		status.text = "Press a key or click Cancel Rebind."
		if action == &"attack":
			status.text = "Press a key, or click an empty area with the mouse button you want to bind."
	_refresh_bindings()

func _refresh_bindings() -> void:
	for action in binding_buttons:
		var button: Button = binding_buttons[action]
		button.disabled = waiting_for != &"" and waiting_for != action
		var key := player_settings.key_label(action)
		button.text = "%s   %s" % [LABELS[action], key]
		if waiting_for == action:
			button.text = "Cancel Rebind"
	back.disabled = waiting_for != &""

func _input(event: InputEvent) -> void:
	if waiting_for == &"" or not event.is_pressed() or event.is_echo():
		return
	var key := 0
	if event is InputEventKey:
		key = event.keycode
		if (event.shift_pressed and key != KEY_SHIFT) or (event.ctrl_pressed and key != KEY_CTRL) or (event.alt_pressed and key != KEY_ALT) or (event.meta_pressed and key != KEY_META):
			get_viewport().set_input_as_handled()
			status.text = "Press a single key without modifiers."
			return
	elif event is InputEventMouseButton and waiting_for == &"attack":
		var hovered := get_viewport().gui_get_hovered_control()
		if hovered is BaseButton or hovered is TabBar:
			return
		key = -event.button_index
	else:
		return
	get_viewport().set_input_as_handled()
	if not player_settings.rebind(waiting_for, key):
		status.text = "That binding is in use or reserved. Try another."
		return
	waiting_for = &""
	status.text = "Binding updated."
	_refresh_bindings()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	if not save_failed and player_settings.save() != OK:
		status.text = "Settings could not be saved. Changes apply for this session."
		back.text = "Back Anyway"
		save_failed = true
		return
	closed.emit()
