extends Control

const SettingsMenu = preload("res://ui/settings_menu.gd")
const MenuSounds = preload("res://ui/menu_sounds.gd")
const WoodPanel = preload("res://ui/wood_panel.gd")

@export_file("*.tscn") var play_scene := "res://scenes/game.tscn"


func _ready() -> void:
	resized.connect(_fit_menu)
	_fit_menu()
	for button: Button in [%Play, %Settings, %Quit]:
		WoodPanel.style_button(button, true)
		button.mouse_entered.connect(_play_hover.bind(button))
	MenuSounds.bind(%Play, true)
	MenuSounds.bind(%Settings)
	%Play.pressed.connect(_play)
	%Settings.pressed.connect(_show_settings)
	%Quit.pressed.connect(_quit)
	%Play.grab_focus()

func _fit_menu() -> void:
	var title := %Title as TextureRect
	var aspect := title.texture.get_width() / float(title.texture.get_height())
	var button_height := clampf(floorf(size.y * 0.10), 32.0, 48.0)
	for button: Button in [%Play, %Settings, %Quit]:
		button.custom_minimum_size = Vector2(clampf(size.x - 80.0, 140.0, 288.0), button_height)
	var available_height := maxf(32.0, size.y - (3.0 * button_height + 116.0))
	var title_width := floorf(minf(560.0, minf(size.x * 0.86, available_height * aspect)))
	title.custom_minimum_size = Vector2(title_width, ceilf(title_width / aspect))

func _play_hover(button: Button) -> void:
	if not button.disabled:
		$HoverSound.play()

func _show_settings() -> void:
	$Center.hide()
	$Forest.hide()
	var settings := SettingsMenu.new()
	add_child(settings)
	settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings.closed.connect(func() -> void:
		settings.queue_free()
		$Forest.show()
		$Center.show()
		%Settings.grab_focus()
	)


func _play() -> void:
	var result := get_tree().change_scene_to_file(play_scene)
	if result != OK:
		push_error("Could not open the play scene: %s" % play_scene)


func _quit() -> void:
	%Play.disabled = true
	%Settings.disabled = true
	%Quit.disabled = true
	var sound := MenuSounds.play(get_tree(), true)
	await sound.finished
	get_tree().quit()
