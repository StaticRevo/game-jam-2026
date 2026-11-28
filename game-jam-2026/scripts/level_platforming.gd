extends Node2D

var feedback_time := 0.0
var invulnerable_until := {}
var physics_time := 0.0
## Health lost per spike hit (characters have 100).
const WATER_DAMAGE := 15.0
const SPIKE_DAMAGE := 25.0

var feedback_time := 0.0
var _motion_time := 0.0
var _invulnerable_until: Dictionary[int, float] = {}
var _floaters: Dictionary[AnimatableBody2D, Vector4] = {}
var _motion_origins: Dictionary[AnimatableBody2D, Vector2] = {}

func _ready() -> void:
	for child in get_children():
		if child is Area2D:
			child.body_entered.connect(_touch_spikes.bind(child))
		elif child is AnimatableBody2D:
			var lift := child as AnimatableBody2D
			var offset: Vector2 = child.get_meta(&"float_offset", Vector2(0, -8))
			var duration: float = child.get_meta(&"float_duration", 1.65)
			_motion_origins[lift] = lift.position
			_floaters[lift] = Vector4(offset.x, offset.y, duration, duration)
			lift.tree_exiting.connect(_remove_floater.bind(lift))

func rewind_properties() -> Array:
	return [&"_motion_time", &"_invulnerable_until", &"feedback_time"]

func _remove_floater(lift: AnimatableBody2D) -> void:
	_floaters.erase(lift)
	_motion_origins.erase(lift)

func configure_swamp_crossings(width_reduction: float, drift: float, duration: float) -> void:
	var direction := 1.0
	for lift: AnimatableBody2D in _floaters:
		if not lift.has_meta(&"crossing"):
			continue
		var collider := lift.get_node("CollisionShape2D") as CollisionShape2D
		var shape := collider.shape.duplicate() as RectangleShape2D
		var width_ratio := (shape.size.x - width_reduction) / shape.size.x
		lift.get_node("Plank").scale.x = width_ratio
		lift.get_node("Rim").scale.x = width_ratio
		shape.size.x -= width_reduction
		collider.shape = shape
		var motion: Vector4 = _floaters[lift]
		motion.x = drift * direction
		motion.z = duration
		_floaters[lift] = motion
		direction *= -1.0

func open_crossing(crossing: int) -> void:
	for child in get_children():
		if child is AnimatableBody2D and child.get_meta(&"crossing", 0) == crossing:
			child.collision_layer = 1
			child.show()

func _physics_process(delta: float) -> void:
	physics_time += delta
	feedback_time = maxf(feedback_time - delta, 0.0)
	_motion_time += delta
	for lift: AnimatableBody2D in _floaters:
		var motion: Vector4 = _floaters[lift]
		var horizontal := 0.5 - 0.5 * cos(PI * _motion_time / motion.z)
		var vertical := 0.5 - 0.5 * cos(PI * _motion_time / motion.w)
		lift.position = _motion_origins[lift] + Vector2(motion.x * horizontal, motion.y * vertical)

func _touch_spikes(body: Node2D, spikes: Area2D) -> void:
	var actor := body as CharacterBody2D
	if not actor or not actor.is_in_group(&"playable_character") or RewindManager.blocks_contacts(self):
		return
	var actor_id := actor.get_instance_id()
	if _motion_time < _invulnerable_until.get(actor_id, 0.0):
		return
	_invulnerable_until[actor_id] = _motion_time + 0.45
	# Spikes hurt (water runoff only pushes you back).
	if not spikes.get_meta(&"runoff", false) and actor.has_method(&"change_health"):
		actor.call(&"change_health", -SPIKE_DAMAGE)
		_hurt_flash(actor)
		StoryFX.shake(self, 2.0, 0.15)
		if not actor.call(&"is_alive"):
			return
	elif not water:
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
