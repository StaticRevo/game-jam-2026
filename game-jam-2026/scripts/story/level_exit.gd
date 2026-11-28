class_name LevelExit
extends Area2D
## Walk into this to go to the next level. The screen fades to black first.

@export_file("*.tscn") var next_scene: String = ""
## Only the character the player is controlling can use the exit.
@export var active_character_only: bool = true
@export var fade_time: float = 0.6

var _used := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if _used or next_scene == "" or not body.is_in_group("playable_character"):
		return
	if active_character_only and not InteractionZone.is_active_character(body):
		return
	_used = true
	var layer := CanvasLayer.new()
	layer.layer = 30
	var black := ColorRect.new()
	black.color = Color(0.03, 0.02, 0.06, 0.0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	get_tree().current_scene.add_child(layer)
	var t := create_tween()
	t.tween_property(black, "color:a", 1.0, fade_time)
	t.tween_callback(func(): get_tree().change_scene_to_file(next_scene))
