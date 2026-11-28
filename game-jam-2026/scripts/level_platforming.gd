extends Node2D

var feedback_time := 0.0
var invulnerable_until := {}

func _ready() -> void:
	for child in get_children():
		if child is Area2D:
			var spikes := child as Area2D
			spikes.body_entered.connect(_touch_spikes.bind(spikes))
		elif child is AnimatableBody2D:
			var lift := child as AnimatableBody2D
			var motion := create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			motion.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			motion.tween_property(lift, "position:y", lift.position.y - 8.0, 1.65)
			motion.tween_property(lift, "position:y", lift.position.y, 1.65)

func _physics_process(delta: float) -> void:
	feedback_time = maxf(feedback_time - delta, 0.0)

func _touch_spikes(body: Node2D, spikes: Area2D) -> void:
	var actor := body as CharacterBody2D
	if not actor or not actor.is_in_group(&"playable_character") or RewindManager.blocks_contacts(self):
		return
	var actor_id := actor.get_instance_id()
	var now := Time.get_ticks_msec()
	if now < invulnerable_until.get(actor_id, 0):
		return
	invulnerable_until[actor_id] = now + 450
	var safe_x: float = spikes.get_meta("left_safe_x") if actor.global_position.x < spikes.global_position.x else spikes.get_meta("right_safe_x")
	actor.velocity = Vector2.ZERO
	var collider := actor.get_node("CollisionShape2D") as CollisionShape2D
	actor.set_deferred("global_position", Vector2(safe_x, 416.0 - collider.position.y - collider.shape.size.y / 2.0))
	feedback_time = 3.0
