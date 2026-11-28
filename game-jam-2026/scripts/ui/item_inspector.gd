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
	_frame.bg_color = Color("#141522fa")
	_frame.set_border_width_all(2)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		_frame.set_content_margin(side, 12.0)
	_panel.add_theme_stylebox_override(&"panel", _frame)
	_panel.add_child(_body)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.bbcode_enabled = true
	_body.custom_minimum_size.x = 344.0
	_body.fit_content = true
	_body.scroll_active = false
	_body.add_theme_font_size_override(&"normal_font_size", 14)
	_body.add_theme_color_override(&"default_color", Color("#ebedf7"))
	_body.add_theme_constant_override(&"line_separation", 4)
	_body.add_theme_font_size_override(&"bold_font_size", 14)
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
	_notice_label.add_theme_font_size_override(&"font_size", 12)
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
		_place_notice()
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
		_place_tooltip(mouse)

func _hud_obstacles() -> Array[Rect2]:
	var result: Array[Rect2] = []
	var hud := hotbar.get_parent()
	while hud != null and not hud is CanvasLayer:
		hud = hud.get_parent()
	if hud != null:
		for path in ["Card", "Progress", "Enemy", "Screen/Status", "Screen/StatsPanel", "Screen/Guide"]:
			var obstacle := hud.get_node_or_null(path) as Control
			if obstacle != null and obstacle.is_visible_in_tree():
				result.append(obstacle.get_global_rect().grow(8.0))
	if hotbar.is_visible_in_tree():
		result.append(hotbar.get_global_rect().grow(8.0))
	return result

func _place_tooltip(mouse: Vector2) -> void:
	var viewport := get_viewport().get_visible_rect().size
	_body.custom_minimum_size.x = minf(344.0, viewport.x - 40.0)
	_panel.reset_size()
	var min_pos := Vector2(8, 8)
	var max_pos := viewport - _panel.size - min_pos
	if max_pos.x < min_pos.x or max_pos.y < min_pos.y:
		_panel.hide()
		return
	var obstacles := _hud_obstacles()
	if _prompt.visible:
		obstacles.append(_prompt.get_global_rect().grow(6.0))
	if _notice.visible:
		obstacles.append(_notice.get_global_rect().grow(6.0))
	var preferred := mouse + Vector2(16, 14)
	var xs := [preferred.x, mouse.x - _panel.size.x - 12.0, min_pos.x, max_pos.x]
	var ys := [preferred.y, mouse.y - _panel.size.y - 12.0, min_pos.y, max_pos.y]
	for obstacle in obstacles:
		xs.append_array([obstacle.end.x + 1.0, obstacle.position.x - _panel.size.x - 1.0])
		ys.append_array([obstacle.end.y + 1.0, obstacle.position.y - _panel.size.y - 1.0])
	var best_distance := INF
	for x in xs:
		for y in ys:
			var position := Vector2(x, y).clamp(min_pos, max_pos)
			var bounds := Rect2(position, _panel.size)
			if obstacles.any(func(rect: Rect2) -> bool: return rect.intersects(bounds)):
				continue
			var distance := position.distance_squared_to(preferred)
			if distance < best_distance:
				best_distance = distance
				_panel.position = position.round()
	if best_distance == INF:
		_panel.hide()

func _present(data: ItemData, human: Node, equipped: bool, ground: bool, in_range: bool) -> void:
	_shown = true
	var name_text := data.item_label() if data != null else "Unarmed"
	var tint := data.color() if data != null else ItemData.COLORS[0]
	var text := "[font_size=20][b][color=#%s]%s[/color][/b][/font_size]\n" % [tint.to_html(false), name_text]
	if data != null:
		text += "[b][color=#%s]%s[/color][/b]%s\n" % [tint.to_html(false), data.rarity_label(), "  •  Equipped" if equipped else ""]
	elif data == null:
		text += "Melee  |  Empty hand\n"
	if data is WeaponData or (data == null and human != null):
		var stats: Dictionary = data.combat_stats() if data is WeaponData else _baseline(human, true)
		var baseline := _baseline(human, false) if human != null and data is WeaponData and not equipped else {}
		for key in STAT_NAMES:
			var value: float = stats[key]
			text += "%s  [b]%s[/b]" % [STAT_NAMES[key], String.num(value, 2)]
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
			_body.add_image(data.texture, 20, 20)
			_body.add_text(" ")
			_body.append_text(text)
		_frame.border_color = tint
		_panel.reset_size()

func _baseline(human: Node, unarmed: bool) -> Dictionary:
	var combat = human.combat
	if not unarmed and is_instance_valid(combat.equipped_weapon):
		return combat.equipped_weapon.data.combat_stats()
	return WeaponData.attack_stats(combat.unarmed_damage, combat.unarmed_cooldown, combat.unarmed_duration, combat.unarmed_range, combat.unarmed_knockback)

func _place_notice() -> void:
	var viewport := get_viewport().get_visible_rect().size
	var next_pos := Vector2(maxf(8.0, (viewport.x - _notice.size.x) * 0.5), 14.0)
	var obstacles := _hud_obstacles()
	obstacles.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.y < b.position.y)
	for obstacle in obstacles:
		if Rect2(next_pos, _notice.size).intersects(obstacle):
			next_pos.y = obstacle.end.y + 4.0
	_notice.position = next_pos.round()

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
	_place_notice()
	_notice.modulate.a = 0.0
	_notice.show()
	_notice_tween = create_tween()
	_notice_tween.tween_property(_notice, "modulate:a", 1.0, 0.12)
	_notice_tween.tween_interval(1.25)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.20)
	_notice_tween.tween_callback(_notice.hide)
