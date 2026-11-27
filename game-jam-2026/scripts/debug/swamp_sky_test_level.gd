extends Node2D
## DEBUG ONLY test room for the Level 2 and 3 pieces, built from code with placeholder boxes.
## Swamp: a mouse patrols (touching the human restarts, Ginger scares it away).
##        Human steps on the plate -> a log floats up to bridge the swamp.
## Sky:   Human pulls the lever -> the balloon rises and drifts (ride it with Ginger)
##        -> when it arrives, the rainbow appears.
## Controls: A/D move, Space jump, E interact, Q switch, R restart.

const FLOOR_Y := 320.0

var human: CharacterBody2D
var ginger: CharacterBody2D
var camera: Camera2D
var status: Label
var chain_log: Array[String] = []


func _ready() -> void:
	_ensure_inputs()
	_build_world()
	_build_swamp()
	_build_sky()
	_build_characters()
	_build_ui()
	$RewindManager.register(self, [&"chain_log"])
	$RewindManager.rewind_frame.connect(func() -> void: _process(0.0))


func _ensure_inputs() -> void:
	var keys := {
		&"move_left": KEY_A, &"move_right": KEY_D, &"jump": KEY_SPACE,
		&"interact": KEY_E, &"switch_character": KEY_Q, &"restart": KEY_R,
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var ev := InputEventKey.new()
			ev.physical_keycode = keys[action]
			InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"switch_character"):
		_set_active(ginger if human.is_active else human)
	elif event.is_action_pressed(&"restart"):
		get_tree().reload_current_scene()


func _process(_delta: float) -> void:
	var active := human if human.is_active else ginger
	camera.global_position = camera.global_position.lerp(active.global_position, 0.15)
	status.text = "Active: %s   (Q switch, E interact, hold T to rewind, R restart)\n%s" % [
		"Human" if human.is_active else "Ginger", "\n".join(chain_log)]


func _box(parent: Node, size: Vector2, color: Color, offset := Vector2.ZERO) -> ColorRect:
	var r := ColorRect.new()
	r.size = size
	r.position = offset
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _shape(size: Vector2, offset := Vector2.ZERO) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = offset + size / 2.0
	return shape


func _solid(parent: Node, size: Vector2, offset := Vector2.ZERO) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.add_child(_shape(size, offset))
	parent.add_child(body)
	return body


func _rideable(parent: Node, size: Vector2, offset := Vector2.ZERO) -> AnimatableBody2D:
	var body := AnimatableBody2D.new()
	body.sync_to_physics = true
	body.add_child(_shape(size, offset))
	parent.add_child(body)
	return body


func _hazard(size: Vector2, offset: Vector2) -> void:
	var zone := HazardZone.new()
	zone.add_child(_shape(size, offset))
	add_child(zone)


func _log_when_fired(link: Node, text: String) -> void:
	if link.has_signal("triggered"):
		link.triggered.connect(func(): chain_log.append("> " + text))
	elif link.has_signal("scared"):
		link.scared.connect(func(): chain_log.append("> " + text))


func _build_world() -> void:
	var ground := Color("3f4a2c")
	_solid(self, Vector2(800, 40), Vector2(-200, FLOOR_Y))
	_box(self, Vector2(800, 40), ground, Vector2(-200, FLOOR_Y))
	_box(self, Vector2(160, 30), Color("3c5a4a"), Vector2(600, FLOOR_Y + 12))  # swamp water
	_hazard(Vector2(160, 30), Vector2(600, FLOOR_Y + 14))  # falling in the swamp restarts
	_hazard(Vector2(3000, 40), Vector2(-500, 700))  # safety net under the whole level
	_solid(self, Vector2(800, 40), Vector2(760, FLOOR_Y))
	_box(self, Vector2(800, 40), ground, Vector2(760, FLOOR_Y))
	_solid(self, Vector2(20, 600), Vector2(-220, -280))
	_solid(self, Vector2(20, 600), Vector2(1560, -280))


func _build_swamp() -> void:
	var mouse := EnemyMouse.new()
	mouse.name = "Mouse"
	mouse.position = Vector2(300, FLOOR_Y - 6)
	mouse.patrol_offset = Vector2(120, 0)
	# Tall invisible danger zone so the human can't hop over the mouse.
	mouse.add_child(_shape(Vector2(18, 60), Vector2(-9, -55)))
	_box(mouse, Vector2(14, 10), Color("9a9aa8"), Vector2(-7, -5))
	add_child(mouse)
	_log_when_fired(mouse, "Ginger scares the mouse away")

	var plate := PressurePlate.new()
	plate.name = "MossPlate"
	plate.position = Vector2(540, FLOOR_Y)
	var visual := Node2D.new()
	visual.name = "Plate"
	_box(visual, Vector2(36, 6), Color("6f8f3f"), Vector2(-18, -6))
	plate.add_child(visual)
	var detector := Area2D.new()
	detector.name = "Detector"
	detector.add_child(_shape(Vector2(32, 12), Vector2(-16, -14)))
	plate.add_child(detector)
	add_child(plate)

	var log := MovingPlatform.new()
	log.name = "FloatingLog"
	log.position = Vector2(600, FLOOR_Y + 34)
	log.waypoints = [Vector2(0, -34)]
	log.time_per_point = 1.0
	_rideable(log, Vector2(160, 14))
	_box(log, Vector2(160, 14), Color("6b4a2b"))
	add_child(log)

	plate.next_links.append(plate.get_path_to(log))
	_log_when_fired(plate, "Human steps on the mossy plate")
	_log_when_fired(log, "A log floats up across the swamp")


func _build_sky() -> void:
	var lever := Lever.new()
	lever.name = "BalloonLever"
	lever.position = Vector2(860, FLOOR_Y)
	var handle := Node2D.new()
	handle.name = "Handle"
	_box(handle, Vector2(4, 22), Color("b0b0b0"), Vector2(-2, -22))
	handle.rotation_degrees = -40.0
	lever.add_child(handle)
	var zone := InteractionZone.new()
	zone.handles_input_itself = true  # stand-in characters don't call interact()
	zone.allowed = InteractionZone.Who.HUMAN
	zone.add_child(_shape(Vector2(40, 40), Vector2(-20, -40)))
	lever.add_child(zone)
	add_child(lever)

	var balloon := MovingPlatform.new()
	balloon.name = "Balloon"
	balloon.position = Vector2(920, FLOOR_Y - 20)
	balloon.waypoints = [Vector2(0, -120), Vector2(200, -120)]
	balloon.time_per_point = 1.5
	_rideable(balloon, Vector2(60, 12), Vector2(-30, 0))
	_box(balloon, Vector2(60, 12), Color("8b5a2b"), Vector2(-30, 0))
	_box(balloon, Vector2(70, 70), Color("d9534f"), Vector2(-35, -110))
	add_child(balloon)

	var rainbow := AppearingPlatform.new()
	rainbow.name = "Rainbow"
	rainbow.position = Vector2(1160, FLOOR_Y - 140)
	rainbow.hidden_alpha = 0.15
	_solid(rainbow, Vector2(220, 10))
	for i in 4:
		_box(rainbow, Vector2(220, 3), [Color("e74c3c"), Color("f1c40f"), Color("2ecc71"), Color("3498db")][i], Vector2(0, i * 2.5))
	add_child(rainbow)

	lever.next_links.append(lever.get_path_to(balloon))
	balloon.next_links.append(balloon.get_path_to(rainbow))
	_log_when_fired(lever, "Human pulls the balloon lever")
	_log_when_fired(balloon, "The balloon rises and drifts")
	_log_when_fired(rainbow, "A rainbow appears")


func _build_characters() -> void:
	var script := load("res://scripts/debug/debug_character.gd")
	human = _make_character(script, "human", Vector2(14, 56), Color("4f7cac"), Vector2(60, FLOOR_Y - 40), -300.0)
	ginger = _make_character(script, "ginger", Vector2(22, 14), Color("e8873a"), Vector2(20, FLOOR_Y - 20), -330.0)
	human.add_collision_exception_with(ginger)
	ginger.add_collision_exception_with(human)
	camera = Camera2D.new()
	camera.zoom = Vector2(2, 2)
	add_child(camera)
	camera.global_position = human.global_position
	camera.make_current()
	_set_active(human)


func _make_character(script: Script, group: String, size: Vector2, color: Color, pos: Vector2, jump: float) -> CharacterBody2D:
	var c := CharacterBody2D.new()
	c.set_script(script)
	c.name = group.capitalize()
	c.add_to_group(group)
	c.position = pos
	c.set("jump_velocity", jump)
	c.add_child(_shape(size, -size / 2.0))
	_box(c, size, color, -size / 2.0)
	add_child(c)
	return c


func _set_active(who: CharacterBody2D) -> void:
	human.set("is_active", who == human)
	ginger.set("is_active", who == ginger)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	status = Label.new()
	status.position = Vector2(12, 8)
	layer.add_child(status)
	add_child(layer)
