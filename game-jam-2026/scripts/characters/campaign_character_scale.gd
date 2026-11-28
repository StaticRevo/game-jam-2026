extends RefCounted

const HUMAN_SCALE := 1.18
const GINGER_SCALE := 1.26

static func visual_factor(ginger: bool) -> float:
	return GINGER_SCALE if ginger else HUMAN_SCALE

static func configure(actor: CharacterBody2D) -> void:
	var ginger := actor.is_in_group(&"ginger")
	var feet_y := 10.0 if ginger else 19.0
	var factor := visual_factor(ginger)
	var body := actor.get_node("CollisionShape2D") as CollisionShape2D
	var shape := RectangleShape2D.new()
	# Ginger's width is constrained by narrow puzzle routes.
	shape.size = Vector2(12, 15) if ginger else Vector2(18, 26)
	body.shape = shape
	body.position = Vector2(0, feet_y - shape.size.y * 0.5)
	var sprite: AnimatedSprite2D = actor.sprite
	sprite.scale *= factor
	sprite.position = Vector2(0, feet_y) + sprite.position * factor
	actor.sprite_rest_position = sprite.position
	var interaction: Area2D = actor.interaction_area
	interaction.position = Vector2.ZERO
	var reach := interaction.get_node("CollisionShape2D") as CollisionShape2D
	var circle := reach.shape.duplicate() as CircleShape2D
	circle.radius *= 1.12
	reach.shape = circle
	actor.combat.held_sprite.scale *= factor
	actor.campaign_combat_scale = 1.10 if ginger else 1.12
