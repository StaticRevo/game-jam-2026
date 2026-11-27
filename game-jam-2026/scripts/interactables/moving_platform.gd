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


func _physics_process(_delta: float) -> void:
	for i in _bodies.size():
		_bodies[i].global_transform = global_transform * _body_offsets[i]


func _react() -> void:
	await _travel(waypoints)
	if loop_back_and_forth:
		_loop()


func _loop() -> void:
	var back: Array[Vector2] = []
	for i in range(waypoints.size() - 2, -1, -1):
		back.append(waypoints[i])
	back.append(Vector2.ZERO)
	while is_inside_tree():
		if pause_at_ends > 0.0:
			await get_tree().create_timer(pause_at_ends, false, true).timeout
		await _travel(back)
		if pause_at_ends > 0.0:
			await get_tree().create_timer(pause_at_ends, false, true).timeout
		await _travel(waypoints)


func _travel(points: Array[Vector2]) -> void:
	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for offset in points:
		tween.tween_property(self, "position", _start + offset, time_per_point) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
