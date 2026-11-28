extends Node2D

const CampaignActor = preload("res://scripts/characters/playable_character.gd")
const CoinDrop = preload("res://scripts/coin_drop.gd")
const GameMenu = preload("res://ui/game_menu.gd")
const Settings = preload("res://ui/player_settings.gd")
const ENTRY_BAG := &"campaign_entry_bag"

@export_range(1, 99) var chapter_number := 1
## Keys are persistent boolean objective properties on the level script.
## Enter the milestones in story order. Reaching the exit counts as the final step.
@export var progression_milestones: Dictionary[StringName, String] = {}

@onready var settings := Settings.for_tree(get_tree()) as Settings

@onready var rewind = $RewindManager
var puzzle_checkpoint: Array = []
var coin_label := Label.new()
var restarting_after_death := false
var _shown_caption := ""
var _caption_tween: Tween

func setup_campaign() -> void:
	# All three campaign banks end at this world-space height.
	$Camera2D.limit_bottom = 458
	$HUD/Card/Rows/Help.toggled.connect(_toggle_controls)
	for actor in [$Characters/Human, $Characters/Ginger]:
		# The puzzle coordinates use body centers. The shared character scenes use feet.
		var half_height := 19.0 if actor == $Characters/Human else 10.0
		var shape := RectangleShape2D.new()
		shape.size = Vector2(16, 24) if actor == $Characters/Human else Vector2(12, 14)
		actor.get_node("CollisionShape2D").shape = shape
		actor.get_node("CollisionShape2D").position = Vector2(0, half_height - shape.size.y / 2.0)
		actor.sprite.position.y += half_height
		actor.sprite_rest_position = actor.sprite.position
		actor.interaction_area.position.y = 0.0
		actor.set_physics_process(false)
		actor.died.connect(_on_campaign_death)
	$Characters/Human.is_active = true
	for enemy in $Encounter.get_children():
		if enemy.is_in_group(&"enemy"):
			enemy.detection_area.collision_mask = 2
			var drop := CoinDrop.new()
			add_child(drop)
			enemy.defeated.connect(drop.release.bind(enemy))
	for body in find_children("*", "CharacterBody2D", true, false):
		if not body.has_method("rewind_properties"):
			rewind.register(body)
	rewind.rewind_frame.connect(_restore_active)
	rewind.rewind_finished.connect(_restore_active)
	var menu := GameMenu.new()
	menu.game = self
	$HUD.add_child(menu)
	$Characters/Human.coins_changed.connect(_update_coin_label)
	_update_coin_label($Characters/Human.coins)
	$HUD/Card/Rows/Vitals.add_child(coin_label)
	coin_label.add_theme_font_size_override("font_size", 12)
	coin_label.modulate = Color("#ffd990")
	$CatMerchant.shop_requested.connect(menu.show_potion_shop)
	var entry: Dictionary = get_tree().get_meta(ENTRY_BAG, {})
	if scene_file_path == entry.get("scene", ""):
		$Characters/Human.inventory.assign(entry.items)
		$Characters/Human.coins = entry.get("coins", 0)
		$Characters/Human.inventory_data = entry.get("item_data", {}).duplicate()
	elif get_tree().has_meta(ENTRY_BAG):
		get_tree().remove_meta(ENTRY_BAG)

func campaign_progress() -> Dictionary:
	var completed := 0
	var label := "Explore"
	for flag in progression_milestones:
		if get(flag) == true:
			completed += 1
			label = progression_milestones[flag]
	if get("complete"):
		return {"percent": 100.0, "label": "Chapter cleared"}
	return {"percent": 100.0 * completed / (progression_milestones.size() + 1), "label": label}

func restart_level() -> void:
	get_tree().reload_current_scene()

func continue_campaign(next_scene: String) -> void:
	get_tree().set_meta(ENTRY_BAG, {"scene": next_scene, "items": $Characters/Human.inventory.duplicate(), "coins": $Characters/Human.coins, "item_data": $Characters/Human.inventory_data.duplicate()})
	get_tree().change_scene_to_file(next_scene)

func _toggle_controls(expanded: bool) -> void:
	$HUD/Card/Rows/Controls.visible = expanded
	$HUD/Card/Rows/Help.text = "Hide controls" if expanded else "Show controls"

func finish_after_pause(next_scene: String) -> void:
	await create_tween().tween_interval(2.25).finished
	continue_campaign(next_scene)

func reaction_tween() -> Tween:
	return create_tween().set_speed_scale(0.64)

func present_reaction(caption: String, subject: Node2D) -> void:
	set("reaction_caption", caption)
	set("reaction_focus", subject)
	_update_hud_presentation(caption)
	# Hold the camera on the cause before its animation reveals the effect.
	var reading_time := clampf(caption.split(" ", false).size() / 5.0, 1.0, 3.0)
	await create_tween().tween_interval(reading_time).finished

func _update_coin_label(balance: int) -> void:
	coin_label.text = "%d coins" % balance

func refresh_controls() -> void:
	var rows := $HUD/Card/Rows
	var actor: CampaignActor = get("active")
	rows.get_node("Vitals/Health").value = 100.0 * actor.health / actor.max_health
	rows.get_node("Vitals/Stamina").value = 100.0 * actor.stamina / actor.max_stamina
	var mode: Label = rows.get_node("Mode")
	mode.text = "OBJECTIVE"
	if actor.speed_potion_time > 0:
		mode.text += "   Speed %ds" % ceili(actor.speed_potion_time)
	if actor.shield_potion_time > 0:
		mode.text += "   Shield %ds" % ceili(actor.shield_potion_time)
	if get("complete"):
		mode.text = "LEVEL CLEAR"
	var caption: String = get("reaction_caption")
	_update_hud_presentation(caption)

	$HUD/Card/Rows/Controls.text = "A/D Move   Space Jump   %s Switch   %s Interact   %s Pause   R Restart   Click Attack   G Drop   F Use item   T Rewind   %s Boost" % [
		settings.key_label(&"switch_character"), settings.key_label(&"interact"),
		settings.key_label(&"pause_game"), InputMap.action_get_events("speed_boost")[0].as_text()]

func can_open_game_menu() -> bool:
	return not restarting_after_death and not $HUD/StoryLayer/ReactionBox.visible

func _set_gameplay_hud(shown: bool) -> void:
	$HUD/Card.visible = shown
	$HUD/Hotbar.gameplay_visible = shown

func _update_hud_presentation(caption: String) -> void:
	var box := $HUD/StoryLayer/ReactionBox as PanelContainer
	if restarting_after_death:
		if _caption_tween != null:
			_caption_tween.kill()
			_caption_tween = null
		box.hide()
		_set_gameplay_hud(false)
		return
	if caption == _shown_caption:
		return
	_shown_caption = caption
	if _caption_tween != null:
		_caption_tween.kill()
	_caption_tween = create_tween()
	if caption.is_empty():
		_caption_tween.tween_property(box, "modulate:a", 0.0, 0.16)
		_caption_tween.tween_callback(func() -> void:
			box.hide()
			_set_gameplay_hud(true)
		)
	else:
		_set_gameplay_hud(false)
		box.get_node("Line").text = caption
		if not box.visible:
			box.modulate.a = 0.0
			box.show()
		_caption_tween.tween_property(box, "modulate:a", 1.0, 0.18)

func can_shop() -> bool:
	return not get("complete") and str(get("reaction_caption")).is_empty() and not restarting_after_death and not rewind.is_rewinding

func near_supply(actor: CharacterBody2D) -> bool:
	return $Supply.can_interact(actor) and actor.position.distance_to($Supply.position) <= 30.0

func campaign_interaction_prompt(actor: CharacterBody2D) -> Dictionary:
	if not can_shop():
		return {}
	var target = actor.get_interaction_target()
	if target != null:
		return {"target": target}
	if near_supply(actor):
		return {"target": $Supply}
	return puzzle_interaction_prompt()

func puzzle_interaction_prompt() -> Dictionary:
	return {}

func campaign_objective(_actor: CharacterBody2D, objective: String) -> String:
	return objective


func _restore_active() -> void:
	if $Characters/Human.is_active or $Characters/Ginger.is_active:
		set("active", $Characters/Ginger if $Characters/Ginger.is_active else $Characters/Human)
		$Camera2D.position.x = get("active").position.x

func sync_campaign_state(flags: Array) -> void:
	var busy: bool = get("complete") or not str(get("reaction_caption")).is_empty() or restarting_after_death
	if busy != rewind.recording_suspended or flags != puzzle_checkpoint:
		rewind.checkpoint()
		puzzle_checkpoint = flags
	rewind.recording_suspended = busy
	for enemy in $Encounter.get_children():
		if enemy.is_in_group(&"enemy"):
			enemy.set_physics_process(not busy)

func _on_campaign_death(_actor: CharacterBody2D) -> void:
	if restarting_after_death:
		return
	restarting_after_death = true
	_update_hud_presentation("")
	var notice := Label.new()
	notice.text = "Partner down. Restarting the puzzle…"
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notice.theme_type_variation = &"HeadingLabel"
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$HUD/StoryLayer.add_child(notice)
	notice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().create_timer(1.1, false).timeout
	restart_level()
