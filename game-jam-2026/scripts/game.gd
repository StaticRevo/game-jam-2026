extends Node2D

signal active_character_changed(character: CharacterBody2D)

const PlayableCharacter = preload("res://scripts/characters/playable_character.gd")

@export_range(0.1, 30.0, 0.1) var camera_smoothing_speed: float = 7.0
@export var camera_follow_offset := Vector2(0, -80)

static var restart_camera_center: Vector2
static var restart_scene_path: String

var restart_pending := false

@onready var ginger: PlayableCharacter = $Characters/Cat
@onready var human: PlayableCharacter = $Characters/Soldier
@onready var camera: Camera2D = $Camera2D
@onready var hud = $HUD

var active_character: PlayableCharacter

func _ready() -> void:
	_set_active_character(ginger)
	if restart_scene_path == scene_file_path:
		camera.global_position = restart_camera_center
		restart_scene_path = ""
	else:
		camera.global_position = active_character.global_position + camera_follow_offset
	camera.force_update_scroll()

func _physics_process(_delta: float) -> void:
	if restart_pending:
		return
	var character_died := ginger.health <= 0.0 or human.health <= 0.0
	if Input.is_action_just_pressed("restart") or character_died or active_character.global_position.y > 400.0:
		restart_level()
		return
	if Input.is_action_just_pressed("switch_character"):
		_set_active_character(human if active_character == ginger else ginger)
	if Input.is_action_just_pressed("interact"):
		active_character.interact()

func _process(delta: float) -> void:
	if not restart_pending:
		var target := active_character.global_position + camera_follow_offset
		var weight := 1.0 - exp(-camera_smoothing_speed * delta)
		camera.global_position = camera.global_position.lerp(target, weight)
	hud.update_status(ginger, human, active_character)

func restart_level() -> void:
	if restart_pending:
		return
	restart_pending = true
	_reload_level.call_deferred()

func _reload_level() -> void:
	restart_camera_center = camera.get_screen_center_position()
	restart_scene_path = scene_file_path
	var result := get_tree().reload_current_scene()
	if result != OK:
		restart_scene_path = ""
		restart_pending = false
		push_error("Could not reload %s: %s" % [scene_file_path, error_string(result)])

func _set_active_character(character: PlayableCharacter) -> void:
	ginger.is_active = character == ginger
	human.is_active = character == human
	active_character = character
	active_character_changed.emit(active_character)
