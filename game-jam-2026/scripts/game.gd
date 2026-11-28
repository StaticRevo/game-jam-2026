extends Node2D

signal active_character_changed(character: CharacterBody2D)

const PlayableCharacter = preload("res://scripts/characters/playable_character.gd")

@export_range(0.1, 30.0, 0.1) var camera_smoothing_speed: float = 7.0
@export var camera_follow_offset := Vector2(0, -80)

static var restart_camera_center: Vector2
static var restart_scene_path: String

var restart_pending := false
var _game_over_remaining := 0.0

@export var death_floor_y := 400.0

@onready var ginger: PlayableCharacter = $Characters/Cat
@onready var human: PlayableCharacter = $Characters/Soldier
@onready var camera: Camera2D = $Camera2D
@onready var hud = $HUD
@onready var rewind = $RewindManager

var active_character: PlayableCharacter
var _reported_active_character: PlayableCharacter

func _ready() -> void:
	for character in [ginger, human]:
		character.death_floor_y = death_floor_y
		character.died.connect(_on_character_died)
	_set_active_character(ginger)
	if restart_scene_path == scene_file_path:
		camera.global_position = restart_camera_center
		restart_scene_path = ""
	else:
		camera.global_position = active_character.global_position + camera_follow_offset
	camera.force_update_scroll()
	hud.rewind_button.button_down.connect(func() -> void: rewind.button_held = not rewind.locked)
	hud.rewind_button.button_up.connect(func() -> void: rewind.button_held = false)
	rewind.rewind_frame.connect(_update_during_rewind)
	rewind.rewind_finished.connect(_on_rewind_finished)

func _physics_process(delta: float) -> void:
	if restart_pending:
		return
	if _game_over_remaining > 0.0:
		_game_over_remaining -= delta
		if _game_over_remaining <= 0.0:
			restart_level()
		return
	if Input.is_action_just_pressed("restart"):
		restart_level()
		return
	if active_character == null:
		return
	if Input.is_action_just_pressed("switch_character"):
		_set_active_character(human if active_character == ginger else ginger)
	if Input.is_action_just_pressed("interact"):
		active_character.interact()

func _on_character_died(character: CharacterBody2D) -> void:
	var survivor := human if character == ginger else ginger
	hud.show_death_notice("Ginger" if character == ginger else "Human")
	hud.update_rewind(0.0, false, true)
	if not survivor.is_alive():
		_set_active_character(null)
		_game_over_remaining = 2.0
		hud.show_game_over()
	elif active_character == character:
		_set_active_character(survivor)
	_update_view(0.0)

func _process(delta: float) -> void:
	_update_view(delta)

func _update_during_rewind() -> void:
	active_character = ginger if ginger.is_active else human
	_update_view(get_process_delta_time())
	camera.force_update_scroll()

func _on_rewind_finished() -> void:
	active_character = ginger if ginger.is_active else human
	_publish_active_character()
	_update_view(0.0)

func _update_view(delta: float) -> void:
	if not restart_pending and active_character != null:
		var target := active_character.global_position + camera_follow_offset
		var weight := 1.0 - exp(-camera_smoothing_speed * delta)
		camera.global_position = camera.global_position.lerp(target, weight)
	hud.update_status(ginger, human, active_character)
	hud.update_rewind(rewind.get_history_seconds(), rewind.is_rewinding, rewind.locked)

func restart_level() -> void:
	if restart_pending or rewind.is_rewinding:
		return
	restart_pending = true
	_reload_level.call_deferred()

func _reload_level() -> void:
	if rewind.is_rewinding:
		restart_pending = false
		return
	restart_camera_center = camera.get_screen_center_position()
	restart_scene_path = scene_file_path
	var result := get_tree().reload_current_scene()
	if result != OK:
		restart_scene_path = ""
		restart_pending = false
		push_error("Could not reload %s: %s" % [scene_file_path, error_string(result)])

func _set_active_character(character: PlayableCharacter) -> void:
	if character != null and not character.is_alive():
		return
	if active_character != null and active_character != character:
		active_character.combat.cancel_attack()
	ginger.is_active = character == ginger
	human.is_active = character == human
	active_character = character
	_publish_active_character()

func _publish_active_character() -> void:
	if _reported_active_character != active_character:
		_reported_active_character = active_character
		active_character_changed.emit(active_character)
