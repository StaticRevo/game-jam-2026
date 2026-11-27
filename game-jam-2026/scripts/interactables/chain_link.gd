class_name ChainLink
extends Node2D
## One step in a chain reaction.
## Call trigger() to run it: it plays its reaction, emits `finished`,
## then triggers every node listed in `next_links`.
## Wire chains in the Inspector: drag the next objects into Next Links.

signal triggered
signal finished

## The links to trigger after this one has finished reacting.
@export var next_links: Array[NodePath] = []
## Wait this long (seconds) before reacting. Good for comic timing.
@export var delay_before: float = 0.0
## If true, this link can only ever fire once (prevents repeated triggers).
@export var one_shot: bool = true
## Optional: play this animation on a child AnimationPlayer as the reaction.
@export var animation_name: StringName = &""

const Sequence = preload("res://scripts/rewind/rewind_sequence.gd")
const Rewind = preload("res://scripts/rewind/rewind_manager.gd")

var has_fired := false
var _sequence := Sequence.new()
var _phase := 0
var _solid_state := -1
var _playing_animation := false

func rewind_properties() -> Array:
	return [&"has_fired", &"_phase", &"_solid_state", &"_playing_animation"]

func capture_rewind_state() -> Array:
	return _sequence.capture()

func restore_rewind_state(state: Array) -> void:
	_sequence.restore(state)
	if _solid_state != -1:
		_apply_solid(_solid_state == 1, false)

func trigger() -> void:
	if Rewind.blocks_events(self) or _phase != 0 or (one_shot and has_fired):
		return
	has_fired = true
	triggered.emit()
	if delay_before > 0.0:
		_phase = 1
		_sequence.start([Sequence.step(delay_before)])
	else:
		_start_reaction()

func _physics_process(delta: float) -> void:
	if _playing_animation:
		var player := get_node_or_null("AnimationPlayer") as AnimationPlayer
		if player != null:
			player.advance(delta)
	if _phase == 0 or not _sequence.advance(delta):
		return
	match _phase:
		1: _start_reaction()
		2: _finish_reaction()
		3: _start_repeat()

func _start_reaction() -> void:
	_phase = 2
	_sequence.start(_reaction_steps())
	if not _sequence.is_running():
		_finish_reaction()

func _finish_reaction() -> void:
	if _playing_animation:
		var player := get_node_or_null("AnimationPlayer") as AnimationPlayer
		if player != null and player.is_playing():
			player.pause()
		_playing_animation = false
	_phase = 0
	finished.emit()
	for path in next_links:
		var link := get_node_or_null(path)
		if link != null and link.has_method("trigger"):
			link.trigger()
		else:
			push_warning("%s: next link '%s' was not found or cannot be triggered" % [name, path])
	_start_repeat()

func _start_repeat() -> void:
	var steps := _repeat_steps()
	if not steps.is_empty():
		_phase = 3
		_sequence.start(steps)
	else:
		_phase = 0

func _repeat_steps() -> Array:
	return []

func _reaction_steps() -> Array:
	var player := get_node_or_null("AnimationPlayer") as AnimationPlayer
	if player == null or animation_name == &"" or not player.has_animation(animation_name):
		return []
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	player.stop(true)
	player.play(animation_name)
	player.advance(0.0)
	_playing_animation = true
	return [Sequence.step(player.get_animation(animation_name).length)]

## Turns the solid collision of this object on or off
## (only shapes that belong to a physics body, never interaction zones).
func set_solid(enabled: bool) -> void:
	_solid_state = int(enabled)
	_apply_solid(enabled, true)

func _apply_solid(enabled: bool, deferred: bool) -> void:
	var shapes := find_children("*", "CollisionShape2D", true, false)
	shapes.append_array(find_children("*", "CollisionPolygon2D", true, false))
	for shape in shapes:
		if shape.get_parent() is PhysicsBody2D:
			if deferred:
				shape.set_deferred("disabled", not enabled)
			else:
				shape.set("disabled", not enabled)
