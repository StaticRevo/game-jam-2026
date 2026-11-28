extends Node2D

var feedback_time := 0.0
var invulnerable_until := {}
## Health lost per spike hit (characters have 100).
const SPIKE_DAMAGE := 25.0

func _ready() -> void:
	for child in get_children():
		if child is Area2D:
			var spikes := child as Area2D
			spikes.body_entered.connect(_touch_spikes.bind(spikes))
		elif child is AnimatableBody2D:
			var lift := child as AnimatableBody2D
			var rest := lift.position
			var offset: Vector2 = lift.get_meta(&"float_offset", Vector2(0, -8))
			var duration: float = lift.get_meta(&"float_duration", 1.65)
			var motion := lift.create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			motion.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			motion.tween_property(lift, "position:y", rest.y + offset.y, duration)
			motion.tween_property(lift, "position:y", rest.y, duration)
			if not is_zero_approx(offset.x):
				_add_drift(lift, offset.x, duration)

func _add_drift(lift: AnimatableBody2D, distance: float, duration: float) -> void:
	var resting_x := lift.position.x
	var drift := lift.create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	drift.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	drift.tween_property(lift, "position:x", resting_x + distance, duration)
	drift.tween_property(lift, "position:x", resting_x, duration)

func configure_swamp_crossings(width: float, drift: float, duration: float) -> void:
	var direction := 1.0
	for child in get_children():
		if child is not AnimatableBody2D or not child.has_meta(&"crossing"):
			continue
		var collider := child.get_node("CollisionShape2D") as CollisionShape2D
		var shape := collider.shape.duplicate() as RectangleShape2D
		var plank := child.get_node("Plank") as Polygon2D
		plank.scale.x = width / shape.size.x
		shape.size.x = width
		collider.shape = shape
		if not is_zero_approx(drift):
			_add_drift(child, drift * direction, duration)
		direction *= -1.0

func open_crossing(crossing: int) -> void:
	for child in get_children():
		if child is AnimatableBody2D and child.get_meta(&"crossing", 0) == crossing:
			child.collision_layer = 1
			child.show()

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
	# Spikes hurt (water runoff only pushes you back).
	if not spikes.get_meta(&"runoff", false) and actor.has_method(&"change_health"):
		actor.call(&"change_health", -SPIKE_DAMAGE)
		_hurt_flash(actor)
		StoryFX.shake(self, 2.0, 0.15)
		if actor.has_method(&"is_alive") and not actor.call(&"is_alive"):
			return
	var return_left := actor.global_position.x < spikes.global_position.x
	if spikes.get_meta(&"runoff", false) and absf(actor.velocity.x) > 5.0:
		return_left = actor.velocity.x > 0.0
	var safe_x: float = spikes.get_meta("left_safe_x" if return_left else "right_safe_x")
	actor.velocity = Vector2.ZERO
	var collider := actor.get_node("CollisionShape2D") as CollisionShape2D
	actor.set_deferred("global_position", Vector2(safe_x, 416.0 - collider.position.y - collider.shape.size.y / 2.0))
	feedback_time = 3.0


func _hurt_flash(actor: CanvasItem) -> void:
	var t := actor.create_tween()
	t.tween_property(actor, "modulate", Color(1.0, 0.35, 0.35), 0.06)
	t.tween_property(actor, "modulate", Color.WHITE, 0.25)
