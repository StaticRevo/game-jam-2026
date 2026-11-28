extends Control

const WoodPanel = preload("res://ui/wood_panel.gd")
const StormBackdrop = preload("res://ui/storm_backdrop.gd")
const InventoryMenu = preload("res://ui/inventory_menu.gd")
const SettingsMenu = preload("res://ui/settings_menu.gd")
const MenuSounds = preload("res://ui/menu_sounds.gd")

var game: Node
var _overlay: Control

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _exit_tree() -> void:
	if _overlay != null:
		get_tree().paused = false

func _unhandled_key_input(event: InputEvent) -> void:
	var rewind = game.get("rewind")
	if event.is_echo() or (rewind != null and (rewind.is_rewinding or (game.get("hud") != null and game.hud.game_over.visible))):
		return
	if _overlay is SettingsMenu:
		return
	if _overlay == null and game.has_method(&"can_open_game_menu") and not game.can_open_game_menu():
		return
	if event.is_action_pressed(&"pause_game"):
		get_viewport().set_input_as_handled()
		if _overlay != null:
			_close()
		else:
			_show_pause()

func _open(panel: Control) -> void:
	if _overlay != null:
		_overlay.hide()
		_overlay.queue_free()
	var rewind = game.get("rewind")
	if rewind != null:
		rewind.button_held = false
	get_tree().paused = true
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay = panel
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _close() -> void:
	if _overlay == null:
		return
	_overlay.hide()
	_overlay.queue_free()
	_overlay = null
	get_viewport().gui_release_focus()
	get_tree().paused = false

func show_potion_shop() -> void:
	if _overlay != null or not game.can_shop() or game.active.get_interaction_target() != game.get_node("CatMerchant"):
		return
	var shop := preload("res://ui/potion_shop.gd").new()
	shop.wallet = game.human
	shop.drinker = game.active
	_open(shop)
	shop.closed.connect(_close)

func _show_inventory() -> void:
	var inventory := InventoryMenu.new()
	inventory.live_character = game.human
	_open(inventory)
	inventory.closed.connect(_close)
	inventory.close_button.grab_focus()

func _show_pause() -> void:
	var center := CenterContainer.new()
	_open(center)
	var shade := StormBackdrop.new()
	shade.storm_floor = true
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	move_child(shade, 0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.visibility_changed.connect(func() -> void:
		if not center.visible:
			shade.queue_free()
	)
	var panel := WoodPanel.new()
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	panel.add_child(rows)
	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = &"HeadingLabel"
	title.add_theme_color_override("font_color", WoodPanel.GOLD)
	rows.add_child(title)
	var resume := _button(rows, "Resume", _close)
	_button(rows, "Settings", _show_settings)
	_button(rows, "Restart Level", func() -> void:
		_close()
		game.restart_level()
	)
	_button(rows, "Title Screen", func() -> void:
		_close()
		get_tree().change_scene_to_file("res://ui/main_menu.tscn")
	)
	resume.grab_focus()

func _show_settings() -> void:
	var settings := SettingsMenu.new()
	_open(settings)
	settings.closed.connect(_show_pause)

func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(260, 40)
	WoodPanel.style_button(button)
	parent.add_child(button)
	MenuSounds.bind(button)
	button.pressed.connect(action)
	return button
