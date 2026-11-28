extends Control

const SettingsMenu = preload("res://ui/settings_menu.gd")
const MenuSounds = preload("res://ui/menu_sounds.gd")
const WoodPanel = preload("res://ui/wood_panel.gd")

@export_file("*.tscn") var play_scene := "res://scenes/game.tscn"


func _ready() -> void:
	for button: Button in [%Play, %Settings, %Quit]:
		WoodPanel.style_button(button, true)
		button.mouse_entered.connect(_play_hover.bind(button))
	MenuSounds.bind(%Play, true)
	MenuSounds.bind(%Settings)
	%Play.pressed.connect(_play)
	%Settings.pressed.connect(_show_settings)
	%Quit.pressed.connect(_quit)
	%Play.grab_focus()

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
