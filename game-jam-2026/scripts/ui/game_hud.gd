extends CanvasLayer

const GameMenu = preload("res://ui/game_menu.gd")
const SettingsService = preload("res://ui/player_settings.gd")
const PlayableCharacter = preload("res://scripts/characters/playable_character.gd")

@onready var ginger_health: ProgressBar = %GingerHealth
@onready var human_health: ProgressBar = %HumanHealth
@onready var stamina: ProgressBar = %Stamina
@onready var stamina_title: Label = %StaminaTitle
@onready var stats_panel: PanelContainer = %StatsPanel
@onready var stats_title: Label = %StatsTitle
@onready var stats_values: Label = %StatsValues
@onready var inventory: VBoxContainer = %Inventory
@onready var inventory_items: Label = %InventoryItems
@onready var hint: Label = %Hint

@onready var rewind_button: Button = %RewindButton
@onready var rewind_bar: ProgressBar = %RewindBar
@onready var rewind_tint: ColorRect = %RewindTint

@onready var death_notice: PanelContainer = %DeathNotice
@onready var death_notice_text: Label = %DeathNoticeText
@onready var game_over: Control = %GameOver
var _notice_tween: Tween
@onready var _rewind_lock_icon := _create_lock_icon()

func _ready() -> void:
	var game := get_parent()
	if game.has_method(&"restart_level"):
		var menu := GameMenu.new()
		menu.game = game
		$Screen.add_child(menu)

func _create_lock_icon() -> ImageTexture:
	var pixels := [
		"00111100", "01100110", "01100110", "11111111",
		"11100111", "11100111", "11111111", "11111111",
	]
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for y in pixels.size():
		for x in pixels[y].length():
			if pixels[y][x] == "1":
				image.fill_rect(Rect2i(x * 2, y * 2, 2, 2), Color(0.71, 0.75, 0.8))
	return ImageTexture.create_from_image(image)

func show_death_notice(character_name: String) -> void:
	if _notice_tween != null:
		_notice_tween.kill()
	death_notice_text.text = "%s has died!\nRewind unavailable: Both characters must be alive." % character_name
	death_notice.modulate.a = 0.0
	death_notice.show()
	_notice_tween = create_tween()
	_notice_tween.tween_property(death_notice, "modulate:a", 1.0, 0.15)
	_notice_tween.tween_interval(2.3)
	_notice_tween.tween_property(death_notice, "modulate:a", 0.0, 0.25)
	_notice_tween.tween_callback(death_notice.hide)

func show_game_over() -> void:
	stats_panel.hide()
	game_over.show()

func update_rewind(history: float, reversing: bool, locked := false) -> void:
	rewind_bar.value = history
	rewind_tint.visible = reversing
	rewind_button.disabled = locked
	rewind_button.icon = _rewind_lock_icon if locked else null
	if locked:
		rewind_button.text = "Rewind locked"
		rewind_button.tooltip_text = "Both characters must be alive"
	elif reversing:
		rewind_button.text = "Rewinding %.1fs" % history
	else:
		rewind_button.text = "Hold %s to rewind" % _rewind_key()
	if reversing:
		hint.text = "Rewinding time"

func _rewind_key() -> String:
	for event in InputMap.action_get_events(&"rewind"):
		if event is InputEventKey:
			return OS.get_keycode_string(event.physical_keycode if event.physical_keycode != 0 else event.keycode)
	return "rewind"

func _unhandled_key_input(event: InputEvent) -> void:
	if not game_over.visible and event.is_action_pressed(&"toggle_stats"):
		stats_panel.visible = not stats_panel.visible
		get_viewport().set_input_as_handled()

func update_status(ginger: PlayableCharacter, human: PlayableCharacter, active: PlayableCharacter) -> void:
	ginger_health.max_value = ginger.max_health
	ginger_health.value = ginger.health
	human_health.max_value = human.max_health
	human_health.value = human.health
	if active == null:
		stamina.value = 0.0
		hint.text = ""
		return

	stamina.max_value = active.max_stamina
	stamina.value = active.stamina
	var human_active := active == human
	stamina_title.text = "Soldier stamina" if human_active else "Ginger stamina"
	if stats_panel.visible:
		stats_title.text = "Soldier stats" if human_active else "Ginger stats"
		stats_values.text = "Health  %d / %d\nStamina  %d / %d\nMove speed  %d px/s\nJump speed  %d px/s" % [
			active.health, active.max_health, active.stamina, active.max_stamina,
			active.move_speed, active.jump_speed,
		]
		inventory.visible = human_active
		var entries := human.inventory.duplicate()
		if human.combat.equipped_weapon != null:
			entries.push_front("Equipped: " + human.combat.equipped_weapon.data.weapon_name)
		inventory_items.text = "Empty" if entries.is_empty() else "\n".join(entries)

	var settings := SettingsService.for_tree(get_tree()) as SettingsService
	var use_key := settings.key_label(&"interact")
	var switch_key := settings.key_label(&"switch_character")
	var inventory_key := settings.key_label(&"open_inventory")
	var pause_key := settings.key_label(&"pause_game")
	$Screen/Guide/Rows/Controls.text = "%s / %s  Move     %s  Jump     %s  Boost     %s  Switch     %s  Interact     %s  Attack     %s  Drop     %s  Inventory     %s  Pause     %s  Stats     %s  Restart" % [
		settings.key_label(&"move_left"), settings.key_label(&"move_right"), settings.key_label(&"jump"), settings.key_label(&"speed_boost"),
		switch_key, use_key, settings.key_label(&"attack"), settings.key_label(&"drop_weapon"), inventory_key, pause_key,
		settings.key_label(&"toggle_stats"), settings.key_label(&"restart"),
	]
	var target := active.get_interaction_target()
	if target != null:
		var action: String = target.interaction_hint() if target.has_method(&"interaction_hint") else "Interact"
		hint.text = "[%s]  %s" % [use_key, action]
	elif human_active:
		hint.text = "Walk into the crate to push it. Look for the lever and the supply pickup."
	else:
		hint.text = "Try the flowerpot, or jump onto the ledge to the right."
