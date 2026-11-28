extends Control

const WoodPanel = preload("res://ui/wood_panel.gd")
const StormBackdrop = preload("res://ui/storm_backdrop.gd")
const SettingsService = preload("res://ui/player_settings.gd")
const MenuSounds = preload("res://ui/menu_sounds.gd")
@onready var player_settings := SettingsService.for_tree(get_tree()) as SettingsService

signal closed

const LABELS := {&"switch_character": "Switch character", &"interact": "Interact", &"pause_game": "Pause", &"open_inventory": "Inventory"}
var binding_buttons := {}
var waiting_for: StringName
var status: Label
var back: Button
var save_failed := false

func _ready() -> void:
	var background := StormBackdrop.new()
	background.storm_floor = true
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var margin := MarginContainer.new()
	scroll.add_child(margin)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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

	var volume_row := HBoxContainer.new()
	content.add_child(volume_row)
	var volume_label := Label.new()
	volume_row.add_child(volume_label)
	var slider := HSlider.new()
	slider.custom_minimum_size.x = 100
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value = player_settings.volume
	volume_row.add_child(slider)
	volume_label.text = "Volume %d%%" % slider.value
	slider.value_changed.connect(func(value: float) -> void:
		player_settings.set_volume(value)
		volume_label.text = "Volume %d%%" % value
	)
	var fullscreen := CheckButton.new()
	fullscreen.text = "Fullscreen"
	fullscreen.button_pressed = player_settings.fullscreen
	MenuSounds.bind(fullscreen)
	fullscreen.toggled.connect(player_settings.set_fullscreen)
	content.add_child(fullscreen)
	content.add_child(HSeparator.new())
	for action in LABELS:
		var button := Button.new()
		button.custom_minimum_size.y = 34
		content.add_child(button)
		WoodPanel.style_button(button)
		MenuSounds.bind(button)
		button.pressed.connect(_begin_rebind.bind(action))
		binding_buttons[action] = button
	var reset := Button.new()
	reset.text = "Reset Controls"
	content.add_child(reset)
	WoodPanel.style_button(reset)
	MenuSounds.bind(reset)
	reset.pressed.connect(func() -> void:
		waiting_for = &""
		player_settings.reset_keys()
		status.text = "Default controls restored."
		_refresh_bindings()
	)
	status = Label.new()
	status.custom_minimum_size = Vector2(260, 42)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(status)
	back = Button.new()
	back.text = "Back"
	content.add_child(back)
	WoodPanel.style_button(back)
	MenuSounds.bind(back)
	back.pressed.connect(_close)
	_refresh_bindings()
	back.grab_focus()

func _begin_rebind(action: StringName) -> void:
	if waiting_for == action:
		waiting_for = &""
		status.text = "Rebind cancelled."
	else:
		waiting_for = action
		status.text = "Press a key or click Cancel Rebind."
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
	if waiting_for == &"" or not event is InputEventKey or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	if event.shift_pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		status.text = "Press a single key without modifiers."
		return
	if event.keycode in [KEY_NONE, KEY_TAB, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		status.text = "That key is reserved for menu navigation."
		return
	if not player_settings.rebind(waiting_for, event.keycode):
		status.text = "That key is already assigned. Try another."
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
