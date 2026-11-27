extends Control

const SettingsMenu = preload("res://ui/settings_menu.gd")

@export_file("*.tscn") var play_scene := "res://ui/ui_preview.tscn"


func _ready() -> void:
	%Play.pressed.connect(_play)
	%Settings.pressed.connect(_show_settings)
	%Quit.pressed.connect(get_tree().quit)
	%Play.grab_focus()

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
