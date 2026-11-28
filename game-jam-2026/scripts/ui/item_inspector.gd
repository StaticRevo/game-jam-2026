extends CanvasLayer

const ItemData = preload("res://scripts/items/item_data.gd")
const WeaponData = preload("res://scripts/combat/weapon_data.gd")
const Rewind = preload("res://scripts/rewind/rewind_manager.gd")
const COIN_SOUND = preload("res://assets/sounds/coin.wav")
const Consumable = preload("res://scripts/items/consumable_data.gd")
const Prompt = preload("res://scripts/ui/interaction_prompt.gd")
const USE_SOUND = preload("res://assets/sounds/power_up.wav")
const STAT_NAMES := {"damage": "Damage", "speed": "Attacks/sec"}
var _prompt := Prompt.new()

var hotbar: Control
var _panel := PanelContainer.new()
var _body := RichTextLabel.new()
var _frame := StyleBoxFlat.new()
var _notice := PanelContainer.new()
var _notice_icon := TextureRect.new()
var _notice_label := Label.new()
var _notice_tween: Tween
var _pickup_audio := AudioStreamPlayer.new()
var _last_actor: Node
var _current_key := ""
var _shown := false
var _hidden_pointer := Vector2.INF
var _pointer := Vector2.INF

func _ready() -> void:
	layer = 2
	process_mode = PROCESS_MODE_ALWAYS
	add_to_group(&"item_inspector")
	_pickup_audio.volume_db = -14.0
	add_child(_pickup_audio)
	add_child(_prompt)
	add_child(_panel)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.modulate.a = 0.0
	_frame.bg_color = Color("#191a28f5")
	_frame.set_border_width_all(2)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		_frame.set_content_margin(side, 8.0)
	_panel.add_theme_stylebox_override(&"panel", _frame)
	_panel.add_child(_body)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.bbcode_enabled = true
	_body.custom_minimum_size.x = 264.0
	_body.fit_content = true
	_body.scroll_active = false
	_body.add_theme_font_size_override(&"normal_font_size", 8)
	_body.add_theme_font_size_override(&"bold_font_size", 8)
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_notice)
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.add_theme_stylebox_override(&"panel", _frame.duplicate())
	var row := HBoxContainer.new()
	_notice.add_child(row)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_notice_icon)
	row.add_child(_notice_label)
	_notice_icon.custom_minimum_size = Vector2(22, 22)
	_notice_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_notice_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_notice_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_notice_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice_label.theme_type_variation = &"HeadingLabel"
	_notice_label.add_theme_font_size_override(&"font_size", 8)
	_notice_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.hide()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pointer = event.position

func _can_show() -> bool:
	var manager := Rewind.find_in(self)
	if get_tree().paused or (manager != null and manager.is_rewinding) or not hotbar.gameplay_visible:
		return false
	var parent_control := hotbar.get_parent() as Control
	return parent_control == null or parent_control.is_visible_in_tree()

func _process(delta: float) -> void:
	var actor: Node
	var human: Node
	for player in get_tree().get_nodes_in_group(&"playable_character"):
		if player.is_in_group(&"human"):
			human = player
		if player.is_active and player.is_alive():
			actor = player
	var allowed := _can_show() and actor != null
	if _notice.visible:
		_notice.position.x = maxf(8.0, (get_viewport().get_visible_rect().size.x - _notice.size.x) * 0.5)
	var mouse := _pointer if _pointer != Vector2.INF else get_viewport().get_mouse_position()
	if not allowed or actor != _last_actor:
		if _last_actor != null:
			_hidden_pointer = mouse
		_panel.modulate.a = 0.0
		_shown = false
		_notice.hide()
		_pickup_audio.stop()
		if _notice_tween != null:
			_notice_tween.kill()
	_last_actor = actor
	var nearest: Node2D
	var best_distance := 21.0 * 21.0
	var target: Node2D
	var prompt_label := ""
	if allowed:
		var level := get_tree().current_scene
		if level != null and level.has_method(&"campaign_interaction_prompt"):
			var prompt: Dictionary = level.campaign_interaction_prompt(actor)
			target = prompt.get("target")
			prompt_label = prompt.get("label", "")
		else:
			target = actor.get_interaction_target()
		if is_instance_valid(target) and prompt_label.is_empty():
			prompt_label = target.prompt_label() if target.has_method(&"prompt_label") else (target.interaction_hint() if target.has_method(&"interaction_hint") else "Use")
	_prompt.update_prompt(delta, target, prompt_label, allowed)
	for visual in get_tree().get_nodes_in_group(&"ground_item_visual"):
		visual.highlighted = allowed and target == visual.get_parent()
		if allowed and visual.is_visible_in_tree():
			var screen := visual.sprite.get_global_transform_with_canvas().origin as Vector2
			var distance := mouse.distance_squared_to(screen)
			if distance < best_distance:
				best_distance = distance
				nearest = visual
	_shown = false
	if allowed and mouse != _hidden_pointer:
		_hidden_pointer = Vector2.INF
		var slot: int = hotbar.hovered_slot
		if actor == human and hotbar.is_visible_in_tree() and slot >= 0:
			var item: Dictionary = hotbar._items[slot] if slot < hotbar._items.size() else {}
			if item.has("data"):
				_present(item.data, human, item.has("weapon") and item.weapon == human.combat.equipped_weapon, false, false)
			elif slot == 0:
				_present(null, human, false, false, false)
		elif nearest != null:
			nearest.highlighted = true
			_present(nearest.data, human, false, true, target == nearest.get_parent())
	_panel.modulate.a = move_toward(_panel.modulate.a, 1.0 if _shown else 0.0, delta * 11.0)
	_panel.visible = _panel.modulate.a > 0.0
	if _panel.visible:
		var viewport := get_viewport().get_visible_rect().size
		_body.custom_minimum_size.x = clampf(viewport.x - 32.0, 80.0, 264.0)
		_panel.reset_size()
		var pos := mouse + Vector2(15, 14)
		if pos.y + _panel.size.y > viewport.y - 78:
			pos.y = mouse.y - _panel.size.y - 12
		if pos.x + _panel.size.x > viewport.x - 8:
			pos.x = mouse.x - _panel.size.x - 12
		var min_y := minf(82.0, maxf(8.0, viewport.y - _panel.size.y - 86.0))
		var max_position := (viewport - _panel.size - Vector2(8, 8)).max(Vector2(8, min_y))
		_panel.position = pos.clamp(Vector2(8, min_y), max_position)
		if _prompt.visible and Rect2(_panel.position, _panel.size).intersects(_prompt.get_global_rect()):
			_panel.position.y = clampf(_prompt.position.y - _panel.size.y - 6.0, min_y, max_position.y)
		var hud := hotbar.get_parent()
		while hud != null and not hud is CanvasLayer:
			hud = hud.get_parent()
		if hud != null:
			for path in ["Card", "Screen/Status", "Screen/StatsPanel", "Screen/Guide"]:
				var obstacle := hud.get_node_or_null(path) as Control
				if obstacle == null or not obstacle.is_visible_in_tree():
					continue
				var rect := obstacle.get_global_rect()
				if Rect2(_panel.position, _panel.size).intersects(rect):
					var right := rect.end.x + 8.0
					var left := rect.position.x - _panel.size.x - 8.0
					if right <= max_position.x:
						_panel.position.x = right
					elif left >= 8.0:
						_panel.position.x = left
					elif rect.position.y - _panel.size.y - 8.0 >= min_y:
						_panel.position.y = rect.position.y - _panel.size.y - 8.0

func _present(data: ItemData, human: Node, equipped: bool, ground: bool, in_range: bool) -> void:
	_shown = true
	var name_text := data.item_label() if data != null else "Unarmed"
	var tint := data.color() if data != null else ItemData.COLORS[0]
	var text := "[b][color=#%s]%s[/color][/b]\n" % [tint.to_html(false), name_text]
	if data != null:
		text += data.rarity_label() + ("  |  Equipped" if equipped else "") + "\n"
	elif data == null:
		text += "Melee  |  Empty hand\n"
	if data is WeaponData or (data == null and human != null):
		var stats: Dictionary = data.combat_stats() if data is WeaponData else _baseline(human, true)
		var baseline := _baseline(human, false) if human != null and data is WeaponData and not equipped else {}
		for key in STAT_NAMES:
			var value: float = stats[key]
			text += "%s: %.2f" % [STAT_NAMES[key], value]
			if not baseline.is_empty():
				var difference: float = value - baseline[key]
				if absf(difference) > 0.005:
					text += " [color=%s]%+.2f[/color]" % ["#8cdb8a" if difference > 0.0 else "#ff9f9c", difference]
			text += "\n"
	if data is Consumable:
		text += data.effect_text() + "\n"
		if not ground and _last_actor == human:
			text += "[F] Use selected slot\n"
	if data != null:
		if not data.description.is_empty():
			text += "\n" + data.description + "\n"
		if not data.special_effect.is_empty():
			text += data.special_effect + "\n"
	if ground:
		if _last_actor != human:
			text += "\nHuman only"
		elif in_range and not _prompt.visible:
			text += "\n[%s] Pick up" % Prompt.interaction_key()
	var key_text := text
	if key_text != _current_key:
		_current_key = key_text
		_body.text = text
		# Add atlas icons through RichTextLabel so the correct region is used.
		if data != null and data.texture != null:
			_body.clear()
			_body.add_image(data.texture, 16, 16)
			_body.add_text(" ")
			_body.append_text(text)
		_frame.border_color = tint
		_panel.reset_size()

func _baseline(human: Node, unarmed: bool) -> Dictionary:
	var combat = human.combat
	if not unarmed and is_instance_valid(combat.equipped_weapon):
		return combat.equipped_weapon.data.combat_stats()
	return WeaponData.attack_stats(combat.unarmed_damage, combat.unarmed_cooldown, combat.unarmed_duration, combat.unarmed_range, combat.unarmed_knockback)

func show_pickup(data: ItemData, success: bool, _screen_position: Vector2) -> void:
	show_item_notice(data, data.item_label() + (" equipped" if data is WeaponData else " collected") if success else "Inventory full", success)

func show_item_notice(data: ItemData, message: String, success: bool, consumed := false) -> void:
	if not _can_show():
		return
	if _notice_tween != null:
		_notice_tween.kill()
	if success and not _pickup_audio.playing:
		_pickup_audio.stream = USE_SOUND if consumed else (data.pickup_sound if data.pickup_sound != null else COIN_SOUND)
		_pickup_audio.pitch_scale = 1.0 + data.rarity * 0.06
		_pickup_audio.play()
	_notice_icon.texture = data.texture
	_notice_label.text = message
	_notice_label.add_theme_color_override(&"font_color", data.color() if success else Color("#ff9f9c"))
	(_notice.get_theme_stylebox(&"panel") as StyleBoxFlat).border_color = data.color()
	_notice.reset_size()
	var bounds := get_viewport().get_visible_rect().size
	_notice.position = Vector2(maxf(8.0, (bounds.x - _notice.size.x) * 0.5), 36.0)
	_notice.modulate.a = 0.0
	_notice.show()
	_notice_tween = create_tween()
	_notice_tween.tween_property(_notice, "modulate:a", 1.0, 0.12)
	_notice_tween.parallel().tween_property(_notice, "position:y", maxf(8, _notice.position.y - (8.0 + data.rarity * 2.0)), 0.25)
	_notice_tween.tween_interval(1.25)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.20)
	_notice_tween.tween_callback(_notice.hide)
