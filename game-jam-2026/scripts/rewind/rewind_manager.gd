class_name RewindManager
extends Node
## One manager per gameplay scene. Registered nodes stay in the scene so their
## snapshots remain addressable after collection, destruction, or deactivation.

signal rewind_frame
signal rewind_finished

const HISTORY_SECONDS := 10.0
const ACTION := &"rewind"

@export_range(10, 60, 1) var recording_frequency: int = 60
@export_range(1.0, 4.0, 0.1) var playback_speed := 2.5
## Rewind shake in screen pixels, independent of camera zoom.
@export_range(0.0, 12.0, 0.5) var shake_strength := 4.0

var recording_suspended := false
var locked := false
var is_rewinding := false
var button_held := false
var _participants: Dictionary = {}
var _history: Array[Dictionary] = []
var _first := 0
var _time := 0.0
var _next_sample_time := 0.0
var _cursor := 0.0
var _cursor_index := 0
var _last_applied := -1
var _contacts_resume_frame := -1
var _sync_bodies: Array[AnimatableBody2D] = []
var _shake_camera: Camera2D
var _original_camera_offset := Vector2.ZERO
var _shake_time := 0.0

func _enter_tree() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_physics_priority = 1000
	add_to_group(&"rewind_manager")
	get_tree().node_added.connect(_queue_discovery)

func _ready() -> void:
	_initialize.call_deferred()

func _initialize() -> void:
	if not is_inside_tree():
		return
	for marker in get_tree().get_nodes_in_group(&"enemy_spawner"):
		if get_parent().is_ancestor_of(marker):
			marker.spawn_for_attempt()
	_discover_branch(get_parent())
	if not locked:
		_record()
	_next_sample_time = 1.0 / recording_frequency

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		button_held = false

func _exit_tree() -> void:
	_clear_camera_shake()
	if is_rewinding:
		get_tree().paused = false

static func find_in(node: Node) -> RewindManager:
	if not node.is_inside_tree():
		return null
	return node.get_tree().get_first_node_in_group(&"rewind_manager") as RewindManager

static func blocks_events(node: Node) -> bool:
	var manager := find_in(node)
	return manager != null and manager.is_rewinding

static func blocks_contacts(node: Node) -> bool:
	var manager := find_in(node)
	return manager != null and (manager.is_rewinding or Engine.get_physics_frames() <= manager._contacts_resume_frame)

## Register once per node. NodePath properties may address a subproperty,
## e.g. &"modulate:a". Use custom capture/restore hooks for timeline playheads.
func register(node: Node, extra_properties: Array = []) -> void:
	var properties: Array = extra_properties.duplicate()
	if node is Node2D:
		properties.append(&"transform")
	if node is CanvasItem:
		properties.append_array([&"visible", &"modulate"])
	if node is Sprite2D or node is AnimatedSprite2D:
		properties.append_array([&"flip_h", &"flip_v"])
	if node is CharacterBody2D:
		properties.append(&"velocity")
	if node is RigidBody2D:
		properties.append_array([&"linear_velocity", &"angular_velocity", &"sleeping"])
	if node is CollisionShape2D or node is CollisionPolygon2D:
		properties.append(&"disabled")
	if node is Area2D:
		properties.append_array([&"monitoring", &"monitorable"])
	var paths: Array[NodePath] = []
	for property in properties:
		paths.append(NodePath(property))
	_participants[node.get_instance_id()] = {
		"node": weakref(node), "properties": paths, "transform_index": paths.find(^"transform"),
	}

func get_history_seconds() -> float:
	if _history.is_empty():
		return 0.0
	var newest: float = _history.back().time
	var current := _cursor if is_rewinding else newest
	return maxf(0.0, current - _oldest_time())

func _queue_discovery(node: Node) -> void:
	if node != self and get_parent().is_ancestor_of(node) and node.has_method(&"rewind_properties"):
		_discover_queued.call_deferred(weakref(node))

func _discover_queued(reference: WeakRef) -> void:
	_discover_branch(reference.get_ref() as Node)

func _discover_branch(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	if node.has_method(&"rewind_properties"):
		_register_branch(node)
	else:
		for child in node.get_children():
			_discover_branch(child)

func _register_branch(node: Node) -> void:
	var properties: Array = node.rewind_properties() if node.has_method(&"rewind_properties") else []
	register(node, properties)
	for child in node.get_children():
		if child is Node2D or child is AnimationPlayer or child is Timer or child.has_method(&"rewind_properties"):
			_register_branch(child)

func _physics_process(delta: float) -> void:
	if recording_suspended or locked or is_rewinding or get_tree().paused:
		return

	_time += delta
	if _is_held() and _history.size() - _first > 1:
		_begin()
		return
	if _time + 0.000001 >= _next_sample_time:
		_record()
		_next_sample_time += 1.0 / recording_frequency
		if _next_sample_time < _time:
			_next_sample_time = _time + 1.0 / recording_frequency

func _process(delta: float) -> void:
	if not is_rewinding:
		return
	if not _is_held():
		_finish()
		return

	_cursor = maxf(_oldest_time(), _cursor - delta * playback_speed)
	while _cursor_index > _first and float(_history[_cursor_index].time) > _cursor:
		_cursor_index -= 1
	if _cursor_index != _last_applied:
		_apply(_history[_cursor_index].states)
		if locked:
			return
		_last_applied = _cursor_index
	_interpolate_transforms()
	rewind_frame.emit()
	if is_rewinding:
		_update_camera_shake(delta)

func _update_camera_shake(delta: float) -> void:
	if not is_instance_valid(_shake_camera):
		return
	_shake_time += delta
	var strength := shake_strength * smoothstep(0.0, 0.12, _shake_time) * smoothstep(0.0, 0.35, get_history_seconds())
	var jitter := Vector2(sin(_shake_time * 48.0), sin(_shake_time * 61.0) * 0.42)
	_shake_camera.offset = _original_camera_offset + (strength * jitter) / _shake_camera.zoom
	_shake_camera.force_update_scroll()

func _clear_camera_shake() -> void:
	if is_instance_valid(_shake_camera):
		_shake_camera.offset = _original_camera_offset
		if _shake_camera.is_inside_tree():
			_shake_camera.force_update_scroll()
	_shake_camera = null

func _interpolate_transforms() -> void:
	if _cursor_index + 1 >= _history.size():
		return
	var previous := _history[_cursor_index]
	var next := _history[_cursor_index + 1]
	var weight := inverse_lerp(previous.time, next.time, _cursor)
	for id in previous.states:
		if not _participants.has(id) or not next.states.has(id):
			continue
		var entry: Dictionary = _participants[id]
		var index: int = entry.transform_index
		if index < 0:
			continue
		var node := entry.node.get_ref() as Node2D
		var from: Transform2D = previous.states[id][0][index]
		var to: Transform2D = next.states[id][0][index]
		if node != null and from != to:
			node.transform = from.interpolate_with(to, weight)

func _is_held() -> bool:
	return button_held or Input.is_action_pressed(ACTION)

func _oldest_time() -> float:
	return float(_history[_first].time)

func _begin() -> void:
	if _time > float(_history.back().time):
		_record()
	is_rewinding = true
	get_tree().paused = true
	_shake_camera = get_viewport().get_camera_2d() if shake_strength > 0.0 else null
	if _shake_camera != null:
		_original_camera_offset = _shake_camera.offset
		_shake_time = 0.0
	_cursor_index = _history.size() - 1
	_last_applied = -1
	_cursor = _history[_cursor_index].time
	for entry in _participants.values():
		var node: Node = entry.node.get_ref()
		if node is AnimatableBody2D and node.sync_to_physics:
			node.sync_to_physics = false
			_sync_bodies.append(node)

## Death is authoritative even if it arrives during an in-progress rewind.
func checkpoint() -> void:
	_history.clear()
	_first = 0
	_next_sample_time = _time

func lock_for_attempt() -> void:
	if locked:
		return
	locked = true
	button_held = false
	_history.clear()
	_first = 0
	if is_rewinding:
		_resume_without_restore()
		# The death handler selects the survivor and updates presentation.

func reset_after_respawn() -> void:
	checkpoint()
	locked = false
	button_held = false
	_contacts_resume_frame = Engine.get_physics_frames() + 1

func _finish() -> void:
	_apply(_history[_cursor_index].states)
	if locked:
		return
	_history.resize(_cursor_index + 1)
	_time = _history.back().time
	_next_sample_time = _time + 1.0 / recording_frequency
	_resume_without_restore()
	rewind_finished.emit()

func _resume_without_restore() -> void:
	_clear_camera_shake()
	for body in _sync_bodies:
		if is_instance_valid(body):
			body.sync_to_physics = true
	_sync_bodies.clear()
	_contacts_resume_frame = Engine.get_physics_frames() + 1
	is_rewinding = false
	get_tree().paused = false

func _record() -> void:
	var states: Dictionary = {}
	for id in _participants.keys():
		var entry: Dictionary = _participants[id]
		var node: Node = entry.node.get_ref()
		if node == null:
			_participants.erase(id)
			continue
		var values: Array = []
		for property in entry.properties:
			var value: Variant = node.get_indexed(property)
			if value is Array or value is Dictionary:
				value = value.duplicate(true)
			values.append(value)
		var detail: Variant
		if node.has_method(&"capture_rewind_state"):
			detail = node.capture_rewind_state()
		elif node is AnimatedSprite2D:
			detail = [node.animation, node.frame, node.frame_progress, node.is_playing(), node.get_playing_speed()]
		elif node is AnimationPlayer and node.assigned_animation != &"":
			detail = [node.assigned_animation, node.current_animation_position, node.is_playing(), node.get_playing_speed()]
		elif node is Timer:
			detail = [node.time_left, node.paused]
		states[id] = [values, detail]
	_history.append({"time": _time, "states": states})
	while _first + 1 < _history.size() and float(_history[_first].time) < _time - HISTORY_SECONDS - 0.000001:
		_history[_first] = {}
		_first += 1
	if _first >= 128:
		_history = _history.slice(_first)
		_first = 0

func _apply(states: Dictionary) -> void:
	for id in states:
		if locked:
			return
		if not _participants.has(id):
			continue
		var entry: Dictionary = _participants[id]
		var node: Node = entry.node.get_ref()
		if node == null:
			continue
		var state: Array = states[id]
		for i in entry.properties.size():
			var value: Variant = state[0][i]
			if value is Array or value is Dictionary:
				value = value.duplicate(true)
			var property: NodePath = entry.properties[i]
			if node.get_indexed(property) != value:
				node.set_indexed(property, value)
	for id in states:
		if locked:
			return
		if not _participants.has(id):
			continue
		var node: Node = _participants[id].node.get_ref()
		if node == null:
			continue
		var detail: Variant = states[id][1]
		if node.has_method(&"restore_rewind_state"):
			node.restore_rewind_state(detail)
		elif node is AnimatedSprite2D and detail != null and detail[0] != &"":
			if detail[3]:
				node.play(detail[0], detail[4] / node.speed_scale if node.speed_scale != 0.0 else 1.0)
			else:
				node.pause()
				node.animation = detail[0]
			node.set_frame_and_progress(detail[1], detail[2])
		elif node is AnimationPlayer:
			if detail != null:
				if detail[2]:
					node.play(detail[0], -1.0, detail[3] / node.speed_scale if node.speed_scale != 0.0 else 1.0)
				else:
					node.assigned_animation = detail[0]
					node.pause()
				node.seek(detail[1], true, true)
			elif node.is_playing():
				node.pause()
		elif node is Timer and detail != null:
			if detail[0] > 0.0:
				var interval: float = node.wait_time
				node.start(detail[0])
				node.wait_time = interval
			else:
				node.stop()
			node.paused = detail[1]
