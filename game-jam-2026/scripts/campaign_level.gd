extends Node2D

const CharacterScale = preload("res://scripts/characters/campaign_character_scale.gd")
const CampaignActor = preload("res://scripts/characters/playable_character.gd")
const CoinDrop = preload("res://scripts/coin_drop.gd")
const GameMenu = preload("res://ui/game_menu.gd")
const Settings = preload("res://ui/player_settings.gd")
const ENTRY_BAG := &"campaign_entry_bag"
const LEVEL_MUSIC = preload("res://assets/AssetsChris/Music/Level 1 music.ogg")
const SPEED_MUSIC = preload("res://assets/AssetsChris/Music/Speed power up.ogg")

@export_range(1, 99) var chapter_number := 1
@export var keep_gameplay_camera_height := false
## Keys are persistent boolean objective properties on the level script.
## Enter the milestones in story order. Reaching the exit counts as the final step.
@export var progression_milestones: Dictionary[StringName, String] = {}

@onready var settings := Settings.for_tree(get_tree()) as Settings

@onready var rewind = $RewindManager
var puzzle_checkpoint: Array = []
var coin_label := Label.new()
var restarting_after_death := false
var _game_menu: GameMenu
var _music: AudioStreamPlayer
var _level_music_position := 0.0
var _spawn_collision: Dictionary[CampaignActor, Vector2i]
var _safe_positions: Dictionary[CampaignActor, Vector2]
var _checkpoint_positions: Dictionary[CampaignActor, Vector2]
var _checkpoint_actor: CampaignActor
var _checkpoint_progress: Dictionary
var _checkpoint_name := "Chapter start"
var _shown_caption := ""
var _caption_tween: Tween
## Adds a camera beat and butterfly trail to the reaction caption.
var silent_reactions := false
var _cinematic := false
var _cine_tween: Tween
var _cine_bars: Array[ColorRect] = []
var _last_subject: Node2D
var _base_zoom := Vector2.ZERO

func setup_campaign() -> void:
	# All three campaign banks end at this world-space height.
	$Camera2D.limit_bottom = 458
	if keep_gameplay_camera_height:
		$Camera2D.position.y = _gameplay_camera_y($Camera2D)
		$Camera2D.reset_smoothing()
	_music = AudioStreamPlayer.new()
	_music.name = "CampaignMusic"
	_music.stream = LEVEL_MUSIC
	_music.volume_db = -16.0
	_music.autoplay = true
	add_child(_music)
	$HUD/Card/Rows/Help.toggled.connect(_toggle_controls)
	$HUD/Card.minimum_size_changed.connect(_fit_hud_card)
	collapse_controls()
	for actor in [$Characters/Human, $Characters/Ginger]:
		CharacterScale.configure(actor)
		actor.set_physics_process(false)
		actor.died.connect(_on_campaign_death)
		_spawn_collision[actor] = Vector2i(actor.collision_layer, actor.collision_mask)
		_safe_positions[actor] = actor.global_position
	_checkpoint_positions = _safe_positions.duplicate()
	_checkpoint_actor = $Characters/Human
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
	_game_menu = GameMenu.new()
	_game_menu.game = self
	$HUD.add_child(_game_menu)
	$Characters/Human.coins_changed.connect(_update_coin_label)
	_update_coin_label($Characters/Human.coins)
	$HUD/Card/Rows/Vitals.add_child(coin_label)
	coin_label.add_theme_font_size_override("font_size", 12)
	coin_label.modulate = Color("#ffd990")
	$CatMerchant.shop_requested.connect(_game_menu.show_potion_shop)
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

var waiting_at_exit := ""

func party_at_exit(main_open: bool, side_exit: Node = null) -> bool:
	var human := $Characters/Human as CampaignActor
	var ginger := $Characters/Ginger as CampaignActor
	var human_ready: bool = (main_open and human.is_on_floor() and $Exit.overlaps_body(human)) or (side_exit != null and side_exit.at_exit(human))
	var cat_ready: bool = (main_open and ginger.is_on_floor() and $Exit.overlaps_body(ginger)) or (side_exit != null and side_exit.at_exit(ginger))
	waiting_at_exit = ""
	if human_ready != cat_ready:
		waiting_at_exit = "Bring Ginger to the exit." if human_ready else "Bring the human to the exit."
	return human_ready and cat_ready

func run_offscreen() -> void:
	set("complete", true)
	set_physics_process(false)
	rewind.lock_for_attempt()
	_set_gameplay_hud(false)
	$Encounter.process_mode = Node.PROCESS_MODE_DISABLED
	var camera := $Camera2D as Camera2D
	camera.reset_smoothing()
	camera.force_update_scroll()
	var right_edge := get_canvas_transform().affine_inverse() * get_viewport_rect().end
	var run := create_tween().set_parallel()
	for actor: CampaignActor in [$Characters/Human, $Characters/Ginger]:
		actor.is_active = false
		actor.velocity = Vector2.ZERO
		actor.collision_layer = 0
		actor.sprite.flip_h = false
		actor.sprite.play(&"run" if actor.sprite.sprite_frames.has_animation(&"run") else actor.move_animation)
		var speed := 115.0 if actor == $Characters/Human else 145.0
		var destination := right_edge.x + 40.0
		run.tween_property(actor, "global_position:x", destination, maxf(0.1, (destination - actor.global_position.x) / speed))
	await run.finished
func _fit_hud_card() -> void:
	var card := $HUD/Card as PanelContainer
	card.size.y = card.get_combined_minimum_size().y

func collapse_controls() -> bool:
	var help := $HUD/Card/Rows/Help as Button
	var was_expanded := help.button_pressed
	help.set_pressed_no_signal(false)
	_toggle_controls(false)
	return was_expanded

func finish_after_pause(next_scene: String) -> void:
	await create_tween().tween_interval(2.25).finished
	continue_campaign(next_scene)

func reaction_tween() -> Tween:
	return create_tween().set_speed_scale(0.64)

func present_reaction(caption: String, subject: Node2D) -> void:
	set("reaction_caption", caption)
	set("reaction_focus", subject)
	_update_hud_presentation(caption)
	if silent_reactions:
		var from: Node2D = _last_subject if is_instance_valid(_last_subject) else get("active")
		_last_subject = subject
		if from != subject:
			ButterflySignal.travel(from, subject, 0.45)
			await create_tween().tween_interval(0.4).finished
		ReactionJuice.flash(self, subject, 0.35)
		StoryFX.exclaim(subject)
		await create_tween().tween_interval(clampf(caption.split(" ", false).size() / 5.0, 1.2, 3.0)).finished
		return
	# Hold the camera on the cause before its animation reveals the effect.
	var reading_time := clampf(caption.split(" ", false).size() / 5.0, 1.0, 3.0)
	await create_tween().tween_interval(reading_time).finished

func _update_coin_label(balance: int) -> void:
	coin_label.text = "%d coins" % balance

func refresh_controls() -> void:
	var rows := $HUD/Card/Rows
	var mode: Label = rows.get_node("Mode")
	mode.text = "OBJECTIVE"
	if get("complete"):
		mode.text = "LEVEL CLEAR"
	var caption: String = get("reaction_caption")
	_update_hud_presentation(caption)

	$HUD/Card/Rows/Controls.text = "A/D Move   Space Jump   %s Switch   %s Interact   %s Pause   R Restart   Click Attack   G Drop   F Use item   T Rewind   %s Boost" % [
		settings.key_label(&"switch_character"), settings.key_label(&"interact"),
		settings.key_label(&"pause_game"), InputMap.action_get_events("speed_boost")[0].as_text()]

func can_open_game_menu() -> bool:
	return not get("complete") and not restarting_after_death and not $HUD/StoryLayer/ReactionBox.visible

func _set_gameplay_hud(shown: bool) -> void:
	if not shown and $HUD/Card.visible:
		collapse_controls()
	$HUD/Card.visible = shown
	$HUD/Hotbar.gameplay_visible = shown

func _update_hud_presentation(caption: String) -> void:
	var box := $HUD/StoryLayer/ReactionBox as PanelContainer
	if silent_reactions and not restarting_after_death:
		_set_cinematic(not caption.is_empty())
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

func campaign_objective(actor: CharacterBody2D, objective: String) -> String:
	if not waiting_at_exit.is_empty():
		return waiting_at_exit
	if has_node("SideTrail") and $SideTrail.on_trail(actor):
		return $SideTrail.destination_hint()
	return objective


func _restore_active() -> void:
	if $Characters/Human.is_active or $Characters/Ginger.is_active:
		set("active", $Characters/Ginger if $Characters/Ginger.is_active else $Characters/Human)
		$Camera2D.position.x = get("active").position.x

func follow_campaign_camera(focus: Node2D, level_width: float, delta: float) -> void:
	var camera := $Camera2D as Camera2D
	var half_width := get_viewport_rect().size.x / (camera.zoom.x * 2.0)
	var midpoint := level_width * 0.5
	camera.position.x = clampf(focus.position.x, minf(half_width, midpoint), maxf(level_width - half_width, midpoint))
	if keep_gameplay_camera_height and not is_instance_valid(get("reaction_focus")):
		camera.position.y = _gameplay_camera_y(camera)
		return
	var target_y := focus.global_position.y - 50.0
	if focus == $Characters/Ginger and not $Characters/Ginger.grounded:
		# Don't pull the parallax with every jump. Follow longer climbs and falls.
		const JUMP_DEAD_ZONE := 82.0
		const FALL_DEAD_ZONE := 35.0
		target_y = clampf(camera.position.y, target_y - FALL_DEAD_ZONE, target_y + JUMP_DEAD_ZONE)
	camera.position.y = lerpf(camera.position.y, target_y, 1.0 - exp(-12.0 * delta))

func _gameplay_camera_y(camera: Camera2D) -> float:
	return camera.limit_bottom - get_viewport_rect().size.y / (2.0 * camera.zoom.y)

func sync_campaign_state(flags: Array) -> void:
	_update_campaign_music()
	var busy: bool = get("complete") or not str(get("reaction_caption")).is_empty() or restarting_after_death
	if busy != rewind.recording_suspended or flags != puzzle_checkpoint:
		rewind.checkpoint()
		puzzle_checkpoint = flags
	rewind.recording_suspended = busy
	if not busy:
		_update_respawn_checkpoint()
	for enemy in $Encounter.get_children():
		if enemy.is_in_group(&"enemy"):
			enemy.set_physics_process(not busy)

func _update_campaign_music() -> void:
	var speed_active: bool = $Characters/Human.speed_potion_time > 0.0 or $Characters/Ginger.speed_potion_time > 0.0
	if speed_active and _music.stream == LEVEL_MUSIC:
		_level_music_position = _music.get_playback_position()
		_music.stream = SPEED_MUSIC
		_music.play()
	elif not speed_active and _music.stream == SPEED_MUSIC:
		_music.stream = LEVEL_MUSIC
		_music.play(_level_music_position)

func _update_respawn_checkpoint() -> void:
	# Keep puzzle and inventory progress. Save only safe places to put the party back.
	for actor: CampaignActor in _safe_positions:
		if not actor.grounded:
			continue
		for index in actor.get_slide_collision_count():
			var contact := actor.get_slide_collision(index)
			if contact.get_normal().y < -0.7 and contact.get_collider() is StaticBody2D:
				_safe_positions[actor] = actor.global_position
				break

	var label := ""
	for flag in progression_milestones:
		if get(flag) == true and not _checkpoint_progress.has(flag):
			_checkpoint_progress[flag] = true
			label = progression_milestones[flag]
	if label.is_empty():
		return

	_checkpoint_positions = _safe_positions.duplicate()
	_checkpoint_actor = get("active")
	_checkpoint_name = label

func _on_campaign_death(_actor: CharacterBody2D) -> void:
	if restarting_after_death:
		return
	restarting_after_death = true
	_update_hud_presentation("")
	_game_menu.show_death_screen.call_deferred(_checkpoint_name, _retry_checkpoint)

func _retry_checkpoint() -> void:
	for actor: CampaignActor in _checkpoint_positions:
		actor.respawn_at(_checkpoint_positions[actor], _spawn_collision[actor])
		actor.is_active = actor == _checkpoint_actor
	_safe_positions = _checkpoint_positions.duplicate()
	set("active", _checkpoint_actor)
	var camera := $Camera2D as Camera2D
	camera.global_position = _checkpoint_actor.global_position + Vector2(0.0, -50.0)
	if keep_gameplay_camera_height:
		camera.position.y = _gameplay_camera_y(camera)
	camera.reset_smoothing()
	camera.force_update_scroll()
	rewind.reset_after_respawn()
	restarting_after_death = false
	var caption: String = get("reaction_caption")
	_update_hud_presentation(caption)
	if caption.is_empty():
		_set_gameplay_hud(true)


## Letterbox bars and a gentle zoom while a chain reaction plays.
func _set_cinematic(on: bool) -> void:
	if on == _cinematic:
		return
	_cinematic = on
	if not on:
		_last_subject = null
	var camera := $Camera2D as Camera2D
	if _base_zoom == Vector2.ZERO:
		_base_zoom = camera.zoom
	if _cine_bars.is_empty():
		var layer := CanvasLayer.new()
		layer.layer = 40
		add_child(layer)
		for top in [true, false]:
			var bar := ColorRect.new()
			bar.color = Color(0.03, 0.02, 0.05)
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.anchor_right = 1.0
			if top:
				bar.anchor_bottom = 0.0
			else:
				bar.anchor_top = 1.0
				bar.anchor_bottom = 1.0
			layer.add_child(bar)
			_cine_bars.append(bar)
	if _cine_tween != null:
		_cine_tween.kill()
	var h := get_viewport_rect().size.y * (0.1 if on else 0.0)
	_cine_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_cine_tween.tween_property(_cine_bars[0], "offset_bottom", h, 0.35)
	_cine_tween.tween_property(_cine_bars[1], "offset_top", -h, 0.35)
	_cine_tween.tween_property(camera, "zoom", _base_zoom * (1.18 if on else 1.0), 0.6)
