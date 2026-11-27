class_name StoryRecapLabel
extends Label
## Shows the "Because of you..." lines. Put it under a CanvasLayer.
## The artist's ending scene can use one of these on top of the picture.

@export var title: String = "Because of you..."
## false: only this level's lines. true: everything this game (use for the ending).
@export var show_whole_game: bool = true
## Seconds before it fades away. 0 = stays on screen.
@export var hide_after: float = 6.0


func _ready() -> void:
	visible = false
	_show.call_deferred()


func _show() -> void:
	var lines := StoryState.recap() if show_whole_game else StoryState.level_recap()
	if lines.is_empty():
		return
	text = title + "\n- " + "\n- ".join(lines)
	visible = true
	modulate.a = 0.0
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0, 0.5)
	if hide_after > 0.0:
		t.tween_interval(hide_after)
		t.tween_property(self, "modulate:a", 0.0, 0.8)
		t.tween_callback(hide)
