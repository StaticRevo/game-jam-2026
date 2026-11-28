class_name MovingPlatform
extends ChainLink
## Hot air balloons, a log floating into place, a rising lift.
## Moves along waypoints (offsets from its start) when triggered.
## Give it an AnimatableBody2D child (Sync To Physics on) so characters ride it.

@export var waypoints: Array[Vector2] = [Vector2(0, -128)]
@export var time_per_point: float = 1.5
## Keep going back and forth forever after the first trip (drifting balloons).
@export var loop_back_and_forth: bool = false
## Start moving as soon as the level loads, without being triggered.
@export var start_moving_on_ready: bool = false
## Pause at each end before turning back (only when looping).
@export var pause_at_ends: float = 0.5

var _returning := false
var _start: Vector2
var _bodies: Array[AnimatableBody2D] = []
var _body_offsets: Array[Transform2D] = []


func _ready() -> void:
	_start = position
	# Godot only moves an AnimatableBody2D's collision (and the riders on it)
	# when the body itself moves, so it follows this node every physics frame.
	for child in get_children():
		if child is AnimatableBody2D:
			_bodies.append(child)
			_body_offsets.append(child.transform)
			child.top_level = true
			child.global_transform = global_transform * child.transform
	if start_moving_on_ready:
		trigger.call_deferred()


func rewind_properties() -> Array:
	return super.rewind_properties() + [&"_returning"]

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	for i in _bodies.size():
		_bodies[i].global_transform = global_transform * _body_offsets[i]

func _reaction_steps() -> Array:
	_returning = true
	return _travel_steps(waypoints)

func _repeat_steps() -> Array:
	if not loop_back_and_forth or waypoints.is_empty():
		return []
	var points: Array[Vector2] = []
	if _returning:
		for i in range(waypoints.size() - 2, -1, -1):
			points.append(waypoints[i])
		points.append(Vector2.ZERO)
	else:
		points.assign(waypoints)
	_returning = not _returning
	return [Sequence.step(pause_at_ends)] + _travel_steps(points)

func _travel_steps(points: Array[Vector2]) -> Array:
	var steps := []
	var previous := position
	for offset in points:
		var point := _start + offset
		var track := Sequence.track(self, ^"position", point, time_per_point, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		track["from"] = previous
		steps.append(Sequence.step(time_per_point, [track]))
		previous = point
	return steps
