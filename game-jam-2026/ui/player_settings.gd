extends Node

const CONFIG_PATH := "user://settings.cfg"
const PENDING_SETTINGS := &"_pending_player_settings"
const DEFAULT_KEYS := {&"switch_character": KEY_Q, &"interact": KEY_E, &"pause_game": KEY_ESCAPE, &"open_inventory": KEY_I}
const GAMEPLAY_ACTIONS := [&"move_left", &"move_right", &"jump", &"restart", &"speed_boost", &"toggle_stats", &"rewind", &"drop_weapon"]
var keys: Dictionary = DEFAULT_KEYS.duplicate()
var volume := 100.0
var fullscreen := false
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
		volume = clampf(float(config.get_value("audio", "volume", 100.0)), 0, 100)
		fullscreen = bool(config.get_value("display", "fullscreen", false))
		var stored := {}
		for action in DEFAULT_KEYS:
			var key := int(config.get_value("keys", action, DEFAULT_KEYS[action]))
			if action == &"open_inventory" and not config.has_section_key("keys", action):
				for fallback in [KEY_I, KEY_B, KEY_J, KEY_K]:
					if not stored.values().has(fallback):
						key = fallback
						break
			if key <= 0 or stored.values().has(key) or _used_by_gameplay(key):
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
	return OS.get_keycode_string(keys[action])

func rebind(action: StringName, key: int) -> bool:
	if _used_by_gameplay(key) or (key != keys[action] and keys.values().has(key)):
		return false
	keys[action] = key
	_apply_key(action)
	return true

func _used_by_gameplay(key: int) -> bool:
	if key == KEY_F or (key >= KEY_1 and key <= KEY_9):
		return true
	for action in GAMEPLAY_ACTIONS:
		if not InputMap.has_action(action):
			continue
		for binding in InputMap.action_get_events(action):
			if binding is InputEventKey:
				var mapped: Key = binding.physical_keycode
				if mapped != KEY_NONE and DisplayServer.get_name() != "headless":
					mapped = DisplayServer.keyboard_get_keycode_from_physical(mapped)
				if key == binding.keycode or key == binding.physical_keycode or key == mapped:
					return true
	return false

func reset_keys() -> void:
	keys = DEFAULT_KEYS.duplicate()
	for action in keys:
		_apply_key(action)

func _apply_key(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventKey:
			InputMap.action_erase_event(action, existing)
	var binding := InputEventKey.new()
	binding.keycode = keys[action]
	InputMap.action_add_event(action, binding)

func set_volume(value: float) -> void:
	volume = value
	_apply_volume()

func _apply_volume() -> void:
	AudioServer.set_bus_mute(0, is_zero_approx(volume))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume / 100.0, 0.001)))

func set_fullscreen(value: bool) -> void:
	fullscreen = value
	_apply_display()

func _apply_display() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		)

func save() -> Error:
	var config := ConfigFile.new()
	config.set_value("audio", "volume", volume)
	config.set_value("display", "fullscreen", fullscreen)
	for action in keys:
		config.set_value("keys", action, keys[action])
	return config.save(CONFIG_PATH)
