extends Control

const WoodPanel = preload("res://ui/wood_panel.gd")
const StormBackdrop = preload("res://ui/storm_backdrop.gd")
const InventoryMenu = preload("res://ui/inventory_menu.gd")
const SettingsMenu = preload("res://ui/settings_menu.gd")
const MenuSounds = preload("res://ui/menu_sounds.gd")
const PAUSE_MUSIC = preload("res://assets/AssetsChris/Music/Pause Menu music.ogg")
const WATER_DROP = preload("res://assets/AssetsChris/Music/water_drop_synthetic.wav")

var game: Node
var _overlay: Control
var _showing_death := false
var _pause_music: AudioStreamPlayer
var _water_drop: AudioStreamPlayer
var _drop_timer: Timer

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _exit_tree() -> void:
	if _overlay != null:
		get_tree().paused = false

func _unhandled_key_input(event: InputEvent) -> void:
	var rewind = game.get("rewind")
	if _showing_death or event.is_echo() or (rewind != null and (rewind.is_rewinding or (game.get("hud") != null and game.hud.game_over.visible))):
		return
	if _overlay is SettingsMenu:
		return
	if _overlay == null and game.has_method(&"can_open_game_menu") and not game.can_open_game_menu():
		return
	if event.is_action_pressed(&"pause_game"):
		get_viewport().set_input_as_handled()
		if _overlay != null:
			_close()
		elif not game.has_method(&"collapse_controls") or not game.collapse_controls():
			_show_pause()

func _open(panel: Control) -> void:
	if game.has_method(&"collapse_controls"):
		game.collapse_controls()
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
	_stop_pause_audio()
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
	_start_pause_audio()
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

func _start_pause_audio() -> void:
	if _pause_music == null:
		_pause_music = AudioStreamPlayer.new()
		_pause_music.name = "PauseMusic"
		_pause_music.stream = PAUSE_MUSIC
		_pause_music.volume_db = -16.0
		add_child(_pause_music)
		_water_drop = AudioStreamPlayer.new()
		_water_drop.name = "WaterDrop"
		_water_drop.stream = WATER_DROP
		_water_drop.volume_db = -23.0
		add_child(_water_drop)
		_drop_timer = Timer.new()
		_drop_timer.name = "WaterDropTimer"
		_drop_timer.one_shot = true
		add_child(_drop_timer)
		_drop_timer.timeout.connect(_play_water_drop)
	if not _pause_music.playing:
		_pause_music.play()
		_drop_timer.start(randf_range(2.0, 5.0))

func _play_water_drop() -> void:
	_water_drop.pitch_scale = randf_range(0.9, 1.1)
	_water_drop.play()
	_drop_timer.start(randf_range(3.0, 9.0))

func _stop_pause_audio() -> void:
	if _pause_music == null:
		return
	_pause_music.stop()
	_water_drop.stop()
	_drop_timer.stop()

func show_death_screen(checkpoint_name: String, retry: Callable) -> void:
	_stop_pause_audio()
	_showing_death = true
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.04, 0.07, 0.78)
	_open(shade)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := WoodPanel.new()
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	panel.add_child(rows)

	var title := Label.new()
	title.text = "Partner down"
	title.theme_type_variation = &"HeadingLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title)

	var checkpoint := Label.new()
	checkpoint.text = checkpoint_name
	checkpoint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(checkpoint)

	var restart := _button(rows, "Restart from Checkpoint", func() -> void:
		retry.call()
		_showing_death = false
		_close()
	)
	_button(rows, "Main Menu", func() -> void:
		_showing_death = false
		_close()
		get_tree().change_scene_to_file("res://ui/main_menu.tscn")
	)
	restart.grab_focus()

func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(260, 40)
	WoodPanel.style_button(button)
	parent.add_child(button)
	MenuSounds.bind(button)
	button.pressed.connect(action)
	return button
