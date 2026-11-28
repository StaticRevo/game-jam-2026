extends CanvasLayer

const Consumable = preload("res://scripts/items/consumable_data.gd")
const ENEMY_WIDTH := 182.0
const PROGRESS_WIDTH := 172.0
const INSET := 14.0

@onready var level := get_parent() as Node2D
@onready var objective_card: PanelContainer = $Card

var progress_card := PanelContainer.new()
var enemy_card := PanelContainer.new()
var progress_value := ProgressBar.new()
var enemy_value := ProgressBar.new()
var progress_title := Label.new()
var milestone := Label.new()
var enemy_title := Label.new()
var health_text := Label.new()
var portrait := TextureRect.new()
var _rewind_button := Button.new()
var _rewind_bar := ProgressBar.new()
var _rewind_tint := ColorRect.new()
var _enemy: Node2D
var _portraits: Dictionary = {}
var _presented_frame := false
var _previous_health := -1.0
var _hit_flash := 0.0
var _effects := HBoxContainer.new()
var _effect_labels: Dictionary[StringName, Label] = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	objective_card.process_mode = Node.PROCESS_MODE_PAUSABLE
	$StoryLayer.process_mode = Node.PROCESS_MODE_PAUSABLE
	var progress_rows := _make_card(progress_card, "Progress")
	var enemy_rows := _make_card(enemy_card, "Enemy")
	for label in [progress_title, enemy_title]:
		label.theme_type_variation = &"HeadingLabel"
		label.add_theme_font_size_override(&"font_size", 12)
		label.add_theme_color_override(&"font_color", Color("#ffe4ae"))
	for label in [milestone, health_text]:
		label.add_theme_font_size_override(&"font_size", 12)
		label.add_theme_color_override(&"font_color", Color("#c9cdda"))
	progress_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	milestone.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	milestone.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	enemy_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	progress_rows.add_child(progress_title)
	_add_bar(progress_rows, progress_value, Color("#73c5a7"))
	progress_rows.add_child(milestone)

	var row := HBoxContainer.new()
	enemy_rows.add_child(row)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.custom_minimum_size = Vector2(30, 30)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var details := VBoxContainer.new()
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override(&"separation", 3)
	row.add_child(details)
	details.add_child(enemy_title)
	details.add_child(health_text)
	_add_bar(enemy_rows, enemy_value, Color("#e47a70"))
	enemy_card.hide()
	enemy_card.modulate.a = 0.0
	_add_potion_effects()
	_add_rewind_control()

func _make_card(card: PanelContainer, card_name: String) -> VBoxContainer:
	card.name = card_name
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override(&"panel", objective_card.get_theme_stylebox(&"panel"))
	add_child(card)
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override(&"separation", 4)
	card.add_child(rows)
	return rows

func _add_bar(rows: Container, bar: ProgressBar, color: Color) -> void:
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override(&"fill", fill)
	bar.add_theme_stylebox_override(&"background", $Card/Rows/Vitals/Health.get_theme_stylebox(&"background"))
	bar.custom_minimum_size.y = 5.0
	bar.show_percentage = false
	bar.step = 0.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(bar)

func _process(delta: float) -> void:
	var rewinding: bool = level.rewind.is_rewinding
	var shown := objective_card.visible and (not get_tree().paused or rewinding)
	progress_card.visible = shown
	_rewind_tint.visible = rewinding and shown
	if not shown:
		enemy_card.hide()
		enemy_card.modulate.a = 0.0
		_enemy = null
		_presented_frame = false
		return

	_update_rewind_control(rewinding)
	_update_vitals_and_effects()
	_update_progress(delta, rewinding)
	_update_enemy(delta, rewinding)
	_layout_cards()

func _add_rewind_control() -> void:
	_rewind_tint.color = Color(0.18, 0.32, 0.64, 0.16)
	_rewind_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rewind_tint)
	move_child(_rewind_tint, 0)
	_rewind_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rewind_tint.hide()

	var row := HBoxContainer.new()
	row.name = "RewindControls"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 8)
	$Card/Rows.add_child(row)
	$Card/Rows.move_child(row, $Card/Rows/Rule.get_index())
	_rewind_button.name = "RewindButton"
	_rewind_button.text = "Rewind"
	_rewind_button.tooltip_text = "Hold this button or the shortcut to undo a hit or a missed jump. Release to resume."
	_rewind_button.process_mode = Node.PROCESS_MODE_ALWAYS
	_rewind_button.focus_mode = Control.FOCUS_NONE
	_rewind_button.add_theme_font_size_override(&"font_size", 12)
	_rewind_button.add_theme_color_override(&"font_color", Color("#c7dfff"))
	_rewind_button.button_down.connect(func() -> void: level.rewind.button_held = true)
	_rewind_button.button_up.connect(func() -> void: level.rewind.button_held = false)
	row.add_child(_rewind_button)

	_rewind_bar.name = "RewindHistory"
	_add_bar(row, _rewind_bar, Color("#9abdf8"))
	_rewind_bar.max_value = RewindManager.HISTORY_SECONDS
	_rewind_bar.custom_minimum_size = Vector2(34.0, 5.0)
	_rewind_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rewind_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _update_rewind_control(rewinding: bool) -> void:
	var history: float = level.rewind.get_history_seconds()
	_rewind_bar.value = history
	_rewind_button.disabled = not rewinding and (level.rewind.locked or level.rewind.recording_suspended or history <= 0.0)
	if rewinding:
		_rewind_button.text = "Rewinding  %.1fs" % history
	elif level.rewind.locked:
		_rewind_button.text = "Rewind locked"
	else:
		_rewind_button.text = "Hold %s to rewind" % level.settings.key_label(&"rewind")

func _add_potion_effects() -> void:
	var rows := $Card/Rows as VBoxContainer
	rows.add_child(_effects)
	rows.move_child(_effects, $Card/Rows/Vitals.get_index() + 1)
	_effects.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_effects.add_theme_constant_override(&"separation", 12)
	var items := Consumable.catalog()
	for timer in [&"speed_potion_time", &"shield_potion_time"]:
		var data: Consumable = items.Speed if timer == &"speed_potion_time" else items.Shield
		var effect := HBoxContainer.new()
		effect.mouse_filter = Control.MOUSE_FILTER_PASS
		effect.tooltip_text = "%s · Human\n%s" % [data.item_label(), data.effect_text()]
		_effects.add_child(effect)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(18.0, 18.0)
		icon.texture = data.texture
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		effect.add_child(icon)
		var duration := Label.new()
		duration.mouse_filter = Control.MOUSE_FILTER_IGNORE
		duration.add_theme_font_size_override(&"font_size", 12)
		duration.add_theme_color_override(&"font_color", data.effect_color())
		effect.add_child(duration)
		_effect_labels[timer] = duration
	_effects.hide()

func _update_vitals_and_effects() -> void:
	var actor = level.active
	if is_instance_valid(actor):
		$Card/Rows/Vitals/Health.value = 100.0 * actor.health / actor.max_health
		$Card/Rows/Vitals/Stamina.value = 100.0 * actor.stamina / actor.max_stamina
	var visible_effect := false
	for timer in _effect_labels:
		var seconds: float = level.human.get(timer)
		var duration := _effect_labels[timer]
		duration.text = "%ds" % ceili(seconds)
		duration.get_parent().visible = seconds > 0.0
		visible_effect = visible_effect or seconds > 0.0
	_effects.visible = visible_effect

func _update_progress(delta: float, rewinding: bool) -> void:
	var state: Dictionary = level.campaign_progress()
	var percent: float = state.percent
	progress_title.text = "Level %d  %d%%" % [level.chapter_number, roundi(percent)]
	milestone.text = state.label
	progress_value.value = percent if rewinding or not _presented_frame else lerpf(progress_value.value, percent, 1.0 - exp(-12.0 * delta))
	_presented_frame = true

func _update_enemy(delta: float, rewinding: bool) -> void:
	var target := _pick_enemy(level.active)
	if target != null and target != _enemy:
		_enemy = target
		_portrait_for(target)
		enemy_value.max_value = target.max_health
		enemy_value.value = target.health
		_previous_health = target.health
		_hit_flash = 0.0
	if is_instance_valid(_enemy):
		var health: float = _enemy.health
		health_text.text = "%d / %d HP" % [ceili(health), ceili(_enemy.max_health)]
		if health < _previous_health and not rewinding:
			_hit_flash = 1.0
		_previous_health = health
		enemy_value.value = health if rewinding else lerpf(enemy_value.value, health, 1.0 - exp(-15.0 * delta))
	_hit_flash = 0.0 if rewinding else move_toward(_hit_flash, 0.0, delta * 6.0)
	enemy_value.modulate = Color(1, 1 + _hit_flash * 0.35, 1 + _hit_flash * 0.35)
	enemy_card.modulate.a = move_toward(enemy_card.modulate.a, 1.0 if target != null else 0.0, delta * (9.0 if target != null else 4.0))
	enemy_card.visible = enemy_card.modulate.a > 0.0
	if not enemy_card.visible:
		_enemy = null

func _pick_enemy(actor: Node2D) -> Node2D:
	if not is_instance_valid(actor) or not actor.is_alive():
		return null
	var struck: Node2D = actor.combat.recent_hit_enemy
	if actor.combat.recent_hit_time > 0.0 and _eligible(struck):
		return struck
	var chosen: Node2D
	var distance := INF
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if not _eligible(enemy) or not enemy.has_method(&"is_engaged_with") or not enemy.is_engaged_with(actor):
			continue
		var next_distance: float = actor.global_position.distance_squared_to(enemy.global_position)
		if next_distance < distance:
			chosen = enemy
			distance = next_distance
	return chosen

func _eligible(enemy: Node2D) -> bool:
	return is_instance_valid(enemy) and enemy.is_visible_in_tree() and enemy.is_alive() and enemy.max_health > 0.0

func _portrait_for(enemy: Node2D) -> void:
	var kind := enemy.scene_file_path.get_file().get_basename()
	enemy_title.text = (kind if not kind.is_empty() else String(enemy.name)).capitalize()
	var icon: Texture2D
	var sprite := enemy.find_child("AnimatedSprite2D", true, false) as AnimatedSprite2D
	if sprite != null and sprite.sprite_frames.has_animation(&"idle") and sprite.sprite_frames.get_frame_count(&"idle") > 0:
		icon = sprite.sprite_frames.get_frame_texture(&"idle", 0)
	else:
		for child in enemy.get_children():
			if child is Sprite2D and child.texture != null:
				icon = child.texture
				break
	if icon != null:
		if not _portraits.has(icon):
			var image := icon.get_image()
			var used := image.get_used_rect() if image != null else Rect2i()
			_portraits[icon] = ImageTexture.create_from_image(image.get_region(used)) if used.has_area() else icon
		icon = _portraits[icon]
	portrait.texture = icon
	portrait.visible = icon != null

func _layout_cards() -> void:
	var width := get_viewport().get_visible_rect().size.x
	var enemy_left := width - ENEMY_WIDTH - INSET
	var centered := (width - PROGRESS_WIDTH) * 0.5
	var compact := centered < objective_card.size.x + INSET * 2.0 or centered + PROGRESS_WIDTH + INSET > enemy_left
	var stacked := width < 320.0
	var usable := width - INSET * 2.0
	var column := (usable - 8.0) * 0.5 if compact and not stacked else usable
	progress_card.size.x = minf(PROGRESS_WIDTH, column)
	enemy_card.size.x = minf(ENEMY_WIDTH, column)
	var progress_x := INSET if compact and not stacked else (width - progress_card.size.x) * 0.5
	progress_card.position = Vector2(progress_x, INSET).round()
	var enemy_top := progress_card.position.y + progress_card.size.y + 8.0 if stacked else INSET
	enemy_card.position = Vector2(width - enemy_card.size.x - INSET, enemy_top).round()
	var card_top := INSET
	if compact:
		card_top = progress_card.position.y + progress_card.size.y + 8.0
		if not stacked or enemy_card.visible:
			card_top = maxf(card_top, enemy_card.position.y + maxf(enemy_card.size.y, 56.0) + 8.0)
	objective_card.position.y = card_top
