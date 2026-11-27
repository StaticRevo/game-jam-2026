extends CanvasLayer

func set_active_character(ginger_active: bool) -> void:
	$Characters.text = "Human   > Ginger" if ginger_active else "> Human   Ginger"

func show_prompt(action_text: String, screen_position: Vector2) -> void:
	$Prompt.text = action_text
	$Prompt.reset_size()
	$Prompt.position = screen_position.clamp(Vector2.ZERO, (get_viewport().get_visible_rect().size - $Prompt.size).max(Vector2.ZERO))
	$Prompt.visible = not action_text.is_empty()
