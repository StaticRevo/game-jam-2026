extends Node

const CONFIG_PATH := "user://settings.cfg"
const PENDING_SETTINGS := &"_pending_player_settings"
const WINDOW_SIZES := [
	Vector2i(960, 540), Vector2i(1152, 648), Vector2i(1280, 720),
	Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440),
]
# Negative values represent mouse buttons. Existing positive key codes still load.
const DEFAULT_KEYS := {
	&"move_left": KEY_A, &"move_right": KEY_D, &"jump": KEY_SPACE,
	&"speed_boost": KEY_SHIFT, &"switch_character": KEY_Q, &"interact": KEY_E,
	&"attack": -MOUSE_BUTTON_LEFT, &"drop_weapon": KEY_G, &"rewind": KEY_T,
	&"open_inventory": KEY_I, &"toggle_stats": KEY_TAB, &"pause_game": KEY_ESCAPE,
	&"restart": KEY_R,
}
var keys: Dictionary = DEFAULT_KEYS.duplicate()
var face_mouse := false
var volume := 100.0
var fullscreen := false
var resolution := Vector2i(1152, 648)
var initialized := false

static func for_tree(tree: SceneTree) -> Node:
	var settings := tree.root.get_node_or_null("PlayerSettings")
	if settings == null:
		# An editor session opened before the autoload was added may omit it.
		if tree.has_meta(PENDING_SETTINGS):
			return tree.get_meta(PENDING_SETTINGS)
		var settings_script := load("res://ui/player_settings.gd") as Script
		settings = settings_script.new()
		settings.name = "PlayerSettings"
		settings._initialize_settings()
		tree.set_meta(PENDING_SETTINGS, settings)
		tree.root.add_child.call_deferred(settings)
	return settings

func _ready() -> void:
	if get_tree().has_meta(PENDING_SETTINGS):
		get_tree().remove_meta(PENDING_SETTINGS)
	_initialize_settings()

func _initialize_settings() -> void:
	if initialized:
		return
	initialized = true
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) == OK:
		face_mouse = bool(config.get_value("controls", "face_mouse", false))
		volume = clampf(float(config.get_value("audio", "volume", 100.0)), 0, 100)
		fullscreen = bool(config.get_value("display", "fullscreen", false))
		var stored_size: Variant = config.get_value("display", "resolution", resolution)
		if stored_size in WINDOW_SIZES:
			resolution = stored_size
		var stored := {}
		for action in DEFAULT_KEYS:
			var key := int(config.get_value("keys", action, DEFAULT_KEYS[action]))
			if action == &"open_inventory" and not config.has_section_key("keys", action):
				for fallback in [KEY_I, KEY_B, KEY_J, KEY_K]:
					if not stored.values().has(fallback):
						key = fallback
						break
			if not _can_assign(action, key) or stored.values().has(key):
				stored.clear()
				break
			stored[action] = key
		if not stored.is_empty():
			keys = stored
	for action in keys:
		_apply_key(action)
	_apply_volume()
	_apply_display()

func key_label(action: StringName) -> String:
	var key: int = keys[action]
	if key < 0:
		var binding := InputEventMouseButton.new()
		binding.button_index = -key
		return binding.as_text()
	return OS.get_keycode_string(key)

func _can_assign(action: StringName, key: int) -> bool:
	if key < 0:
		return action == &"attack" and -key in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]
	if key == KEY_NONE:
		return false
	if key == KEY_LEFT or key == KEY_RIGHT:
		# Campaign actors also support the matching arrow as an alternate.
		return action == (&"move_left" if key == KEY_LEFT else &"move_right")
	if key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_TAB, KEY_UP, KEY_DOWN]:
		return action != &"pause_game" and action != &"open_inventory"
	return true

func rebind(action: StringName, key: int) -> bool:
	if not _can_assign(action, key) or (key != keys[action] and keys.values().has(key)):
		return false
	keys[action] = key
	_apply_key(action)
	return true

func reset_keys() -> void:
	keys = DEFAULT_KEYS.duplicate()
	face_mouse = false
	for action in keys:
		_apply_key(action)

func _apply_key(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventKey or existing is InputEventMouseButton:
			InputMap.action_erase_event(action, existing)
	var code: int = keys[action]
	if code < 0:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = -code
		InputMap.action_add_event(action, mouse)
	else:
		var binding := InputEventKey.new()
		binding.keycode = code
		InputMap.action_add_event(action, binding)

func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 100.0)
	_apply_volume()

func _apply_volume() -> void:
	AudioServer.set_bus_mute(0, is_zero_approx(volume))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume / 100.0, 0.001)))

func set_fullscreen(value: bool) -> void:
	fullscreen = value
	_apply_display()

func set_resolution(value: Vector2i) -> void:
	if value in WINDOW_SIZES:
		resolution = value
		_apply_display()

func _apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	# Set the window size after the display mode change has been processed.
	_apply_window_size.call_deferred()

func _apply_window_size() -> void:
	if fullscreen or DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var available := Vector2i(maxi(usable.size.x - 32, 1), maxi(usable.size.y - 64, 1))
	var fit := minf(1.0, minf(float(available.x) / resolution.x, float(available.y) / resolution.y))
	var window_size := Vector2i(Vector2(resolution) * fit)
	DisplayServer.window_set_size(window_size)
	DisplayServer.window_set_position(usable.position + (usable.size - window_size) / 2)

func save() -> Error:
	var config := ConfigFile.new()
	config.set_value("controls", "face_mouse", face_mouse)
	config.set_value("audio", "volume", volume)
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "resolution", resolution)
	for action in keys:
		config.set_value("keys", action, keys[action])
	return config.save(CONFIG_PATH)
