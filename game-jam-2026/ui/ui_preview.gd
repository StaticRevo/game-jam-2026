extends Control

const SettingsService = preload("res://ui/player_settings.gd")
@onready var player_settings := SettingsService.for_tree(get_tree()) as SettingsService

const SettingsMenu = preload("res://ui/settings_menu.gd")
const WoodPanel = preload("res://ui/wood_panel.gd")
const MenuSounds = preload("res://ui/menu_sounds.gd")
const InventoryMenu = preload("res://ui/inventory_menu.gd")

enum Screen { ROOM, PAUSE, SETTINGS, INVENTORY }
var screen := Screen.ROOM
var ginger_active := false
var crate_moved := false
var door_open := false
var inventory := InventoryMenu.new()
@onready var inventory_button: Button = $InventoryButton
@onready var items := $Menu/Panel/Margin/Items

func _ready() -> void:
	for child in items.get_children():
		if child is Button:
			WoodPanel.style_button(child)
	items.get_node("Title").add_theme_color_override("font_color", WoodPanel.GOLD)
	add_child(inventory)
	inventory.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inventory.closed.connect(_toggle_inventory)
	MenuSounds.bind(inventory_button)
	inventory_button.pressed.connect(_toggle_inventory)
	MenuSounds.bind(items.get_node("Primary"))
	MenuSounds.bind(items.get_node("Restart"), true)
	MenuSounds.bind(items.get_node("Settings"))
	MenuSounds.bind(items.get_node("SaveAndExit"), true)
	items.get_node("Primary").pressed.connect(_primary)
	items.get_node("Restart").pressed.connect(_restart)
	items.get_node("Settings").pressed.connect(_show_settings)
	items.get_node("SaveAndExit").pressed.connect(_save_and_exit)
	resized.connect(_refresh)
	_refresh()

func _primary() -> void:
	screen = Screen.ROOM
	_refresh()

func _restart() -> void:
	inventory.reset_inventory()
	ginger_active = false
	crate_moved = false
	door_open = false
	screen = Screen.ROOM
	_refresh()

func _toggle_inventory() -> void:
	screen = Screen.ROOM if screen == Screen.INVENTORY else Screen.INVENTORY
	_refresh()
	if screen == Screen.INVENTORY:
		inventory.close_button.grab_focus()
	else:
		inventory_button.grab_focus()

func _show_settings() -> void:
	screen = Screen.SETTINGS
	_refresh()
	var settings := SettingsMenu.new()
	add_child(settings)
	settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings.closed.connect(func() -> void:
		settings.queue_free()
		screen = Screen.PAUSE
		_refresh()
		items.get_node("Settings").grab_focus()
	)

func _save_and_exit() -> void:
	# Save integration can run here before changing scenes.
	var result := get_tree().change_scene_to_file("res://ui/main_menu.tscn")
	if result != OK:
		push_error("Could not return to the main menu: %s" % error_string(result))

func _unhandled_key_input(event: InputEvent) -> void:
	if screen == Screen.SETTINGS or not event is InputEventKey or not event.pressed or event.echo:
		return
	if (screen == Screen.ROOM or screen == Screen.INVENTORY) and event.is_action_pressed("open_inventory"):
		get_viewport().set_input_as_handled()
		_toggle_inventory()
		return
	if screen == Screen.INVENTORY:
		if event.is_action_pressed("pause_game"):
			get_viewport().set_input_as_handled()
			_toggle_inventory()
		return
	if event.is_action_pressed("pause_game"):
		screen = Screen.PAUSE if screen == Screen.ROOM else Screen.ROOM
	elif screen == Screen.ROOM and event.is_action_pressed("switch_character"):
		ginger_active = not ginger_active
	elif screen == Screen.ROOM and event.is_action_pressed("interact"):
		if ginger_active and crate_moved:
			door_open = true
		elif not ginger_active:
			crate_moved = true
	else:
		return
	get_viewport().set_input_as_handled()
	_refresh()

func _refresh() -> void:
	if items == null:
		return
	$HUD.visible = screen == Screen.ROOM
	inventory.visible = screen == Screen.INVENTORY
	inventory_button.visible = screen == Screen.ROOM
	inventory_button.text = "[%s] Inventory" % player_settings.key_label(&"open_inventory")
	inventory_button.tooltip_text = "Main hand: %s" % inventory.get_main_hand().get("name", "Empty")
	$Menu.visible = screen == Screen.PAUSE
	$StormFloor.visible = screen == Screen.PAUSE
	if screen == Screen.ROOM:
		var use_key := player_settings.key_label(&"interact")
		var switch_key := player_settings.key_label(&"switch_character")
		var prompt := "%s  Push crate" % use_key
		if door_open:
			prompt = "Door open"
		elif crate_moved:
			prompt = "%s  Nudge spool" % use_key if ginger_active else "%s  Switch to Ginger" % switch_key
		elif ginger_active:
			prompt = "%s  Switch to Human" % switch_key
		$HUD.set_active_character(ginger_active)
		$HUD.show_prompt(prompt, size * Vector2(0.35, 0.72))
	if $Menu.visible:
		items.get_node("Primary").grab_focus()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#282c39"))
	var floor_y := size.y * 0.68
	draw_rect(Rect2(0, floor_y, size.x, size.y - floor_y), Color("#493c39"))
	var door := Rect2(size.x * 0.74, floor_y - 110, 60, 110)
	draw_rect(door, Color("#a8baa0") if door_open else Color("#775344"))
	var crate := Rect2(size.x * (0.25 if crate_moved else 0.39), floor_y - 45, 45, 45)
	draw_rect(crate, Color("#bb8559"))
	draw_line(crate.position, crate.end, Color("#695043"), 4)
	var spool := Vector2(size.x * 0.60, floor_y - (8 if door_open else 42))
	draw_line(spool, door.position + Vector2(12, 62), Color("#db8470"), 2)
	draw_circle(spool, 9, Color("#e89378"))
