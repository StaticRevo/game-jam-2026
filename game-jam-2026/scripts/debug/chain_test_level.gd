extends Node2D
## DEBUG ONLY test room for Developer 2's puzzle system, built from code with
## coloured placeholder boxes so it never conflicts with anyone's .tscn files.
##
## Chain 1 (Level 1 "Trouble at Home"):
##   human pushes crate -> Ginger jumps crate -> shelf, knocks flowerpot (E)
##   -> flowerpot falls on broom -> broom tips onto mechanism -> garden gate opens
## Chain 2 (tests plate, animal and bridge):
##   human steps on pressure plate -> squirrel runs -> loose branch falls
##   -> rock rolls -> bridge lowers over the river
##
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
	_build_chain_one()
	_build_chain_two()
	_build_characters()
	_build_ui()
	$RewindManager.register(self, [&"chain_log"])
	$RewindManager.rewind_frame.connect(func() -> void: _process(0.0))


# ---------- input (Developer 4 owns the real project settings) ----------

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


# ---------- helpers ----------

func _box(parent: Node, size: Vector2, color: Color, offset := Vector2.ZERO) -> ColorRect:
	var r := ColorRect.new()
	r.size = size
	r.position = offset
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _solid(parent: Node, size: Vector2, offset := Vector2.ZERO) -> StaticBody2D:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = offset + size / 2.0
	body.add_child(shape)
	parent.add_child(body)
	return body


func _zone(parent: Node, size: Vector2, offset: Vector2, who: InteractionZone.Who) -> InteractionZone:
	var zone := InteractionZone.new()
	zone.handles_input_itself = true  # stand-in characters don't call interact()
	zone.allowed = who
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = offset + size / 2.0
	zone.add_child(shape)
	parent.add_child(zone)
	return zone


func _link(a: ChainLink, b: ChainLink) -> void:
	a.next_links.append(a.get_path_to(b))


func _log_when_fired(link: ChainLink, text: String) -> void:
	link.triggered.connect(func(): chain_log.append("> " + text))


# ---------- world ----------

func _build_world() -> void:
	var ground := Color("4b3b2f")
	# Floor left of the river and right of it.
	_solid(self, Vector2(1230, 40), Vector2(-200, FLOOR_Y))
	_box(self, Vector2(1230, 40), ground, Vector2(-200, FLOOR_Y))
	_solid(self, Vector2(800, 40), Vector2(1150, FLOOR_Y))
	_box(self, Vector2(800, 40), ground, Vector2(1150, FLOOR_Y))
	_box(self, Vector2(120, 30), Color("2f6f9f"), Vector2(1030, FLOOR_Y + 10))  # river
	for z in [[Vector2(120, 30), Vector2(1030, FLOOR_Y + 14)], [Vector2(3000, 40), Vector2(-500, 700)]]:
		var hz := HazardZone.new()
		var hs := CollisionShape2D.new()
		var hr := RectangleShape2D.new()
		hr.size = z[0]
		hs.shape = hr
		hs.position = z[1] + z[0] / 2.0
		hz.add_child(hs)
		add_child(hz)
	# Walls at both ends.
	_solid(self, Vector2(20, 400), Vector2(-220, -80))
	_solid(self, Vector2(20, 400), Vector2(1950, -80))
	# Shelf, too high for Ginger without the crate.
	_solid(self, Vector2(110, 10), Vector2(320, 240))
	_box(self, Vector2(110, 10), Color("8a5a3c"), Vector2(320, 240))


func _build_chain_one() -> void:
	# Crate the human pushes under the shelf.
	var crate := PushableCrate.new()
	crate.position = Vector2(200, FLOOR_Y - 16)
	var cshape := CollisionShape2D.new()
	var crect := RectangleShape2D.new()
	crect.size = Vector2(32, 32)
	cshape.shape = crect
	crate.add_child(cshape)
	var push_zone := Area2D.new()
	push_zone.name = "PushZone"
	var pshape := CollisionShape2D.new()
	var prect := RectangleShape2D.new()
	prect.size = Vector2(44, 28)
	pshape.shape = prect
	push_zone.add_child(pshape)
	crate.add_child(push_zone)
	_box(crate, Vector2(32, 32), Color("b07d3a"), Vector2(-16, -16))
	add_child(crate)

	# Flowerpot on the shelf edge: Ginger only.
	var pot := FallingObject.new()
	pot.name = "Flowerpot"
	pot.position = Vector2(415, 224)
	pot.fall_offset = Vector2(40, 80)
	pot.fall_rotation_degrees = 120.0
	pot.break_on_land = true
	_box(pot, Vector2(16, 16), Color("c8553d"), Vector2(-8, -8))
	_box(pot, Vector2(16, 6), Color("5d9b4a"), Vector2(-8, -14))
	add_child(pot)
	_zone(pot, Vector2(70, 40), Vector2(-60, -24), InteractionZone.Who.GINGER)

	# Broom standing on the floor; origin at its base so it tips over.
	var broom := FallingObject.new()
	broom.name = "Broom"
	broom.position = Vector2(470, FLOOR_Y)
	broom.fall_offset = Vector2.ZERO
	broom.fall_rotation_degrees = 80.0
	broom.fall_time = 0.5
	_box(broom, Vector2(4, 56), Color("d9c27a"), Vector2(-2, -64))
	_box(broom, Vector2(14, 10), Color("9b7b3a"), Vector2(-7, -10))
	add_child(broom)

	# Hanging mechanism the broom handle hits.
	var mech := Lever.new()
	mech.name = "Mechanism"
	mech.position = Vector2(540, 300)
	mech.pulled_rotation_degrees = 70.0
	var handle := Node2D.new()
	handle.name = "Handle"
	_box(handle, Vector2(6, 26), Color("9aa0a6"), Vector2(-3, -26))
	mech.add_child(handle)
	_box(mech, Vector2(14, 8), Color("5a5f66"), Vector2(-7, 0))
	add_child(mech)

	# Garden gate blocking the way.
	var gate := Gate.new()
	gate.name = "GardenGate"
	gate.position = Vector2(620, FLOOR_Y - 96)
	_solid(gate, Vector2(16, 96))
	_box(gate, Vector2(16, 96), Color("6d8b4e"))
	add_child(gate)

	_link(pot, broom)
	_link(broom, mech)
	_link(mech, gate)
	_log_when_fired(pot, "Ginger knocks the flowerpot")
	_log_when_fired(broom, "Flowerpot hits the broom")
	_log_when_fired(mech, "Broom hits the mechanism")
	_log_when_fired(gate, "Garden gate opens")


func _build_chain_two() -> void:
	var plate := PressurePlate.new()
	plate.name = "PressurePlate"
	plate.position = Vector2(760, FLOOR_Y)
	var visual := Node2D.new()
	visual.name = "Plate"
	_box(visual, Vector2(40, 6), Color("c9b458"), Vector2(-20, -6))
	plate.add_child(visual)
	var detector := Area2D.new()
	detector.name = "Detector"
	var dshape := CollisionShape2D.new()
	var drect := RectangleShape2D.new()
	drect.size = Vector2(36, 12)
	dshape.shape = drect
	dshape.position = Vector2(0, -8)
	detector.add_child(dshape)
	plate.add_child(detector)
	add_child(plate)

	var squirrel := ScriptedAnimal.new()
	squirrel.name = "Squirrel"
	squirrel.position = Vector2(860, FLOOR_Y - 10)
	squirrel.waypoints = [Vector2(30, -60), Vector2(70, -150), Vector2(110, -160)]
	squirrel.time_per_point = 0.25
	_box(squirrel, Vector2(16, 12), Color("a0522d"), Vector2(-8, -6))
	add_child(squirrel)

	# Tree trunk and a loose branch.
	_box(self, Vector2(16, 180), Color("5b4030"), Vector2(892, FLOOR_Y - 180))
	var branch := FallingObject.new()
	branch.name = "LooseBranch"
	branch.position = Vector2(960, FLOOR_Y - 165)
	branch.fall_offset = Vector2(0, 140)
	branch.fall_rotation_degrees = 25.0
	_box(branch, Vector2(60, 8), Color("7a5a3a"), Vector2(-30, -4))
	add_child(branch)

	var rock := FallingObject.new()
	rock.name = "Rock"
	rock.position = Vector2(975, FLOOR_Y - 12)
	rock.fall_offset = Vector2(50, 0)
	rock.fall_rotation_degrees = 360.0
	rock.fall_time = 0.6
	_box(rock, Vector2(24, 24), Color("8d8d8d"), Vector2(-12, -12))
	add_child(rock)

	# Bridge hinged on the left bank, raised.
	var bridge := Bridge.new()
	bridge.name = "Bridge"
	bridge.position = Vector2(1030, FLOOR_Y)
	bridge.rotation_degrees = -80.0
	_solid(bridge, Vector2(124, 10))
	_box(bridge, Vector2(124, 10), Color("a67c52"))
	add_child(bridge)

	_link(plate, squirrel)
	_link(squirrel, branch)
	_link(branch, rock)
	_link(rock, bridge)
	_log_when_fired(plate, "Human steps on the pressure plate")
	_log_when_fired(squirrel, "Squirrel bolts up the tree")
	_log_when_fired(branch, "Loose branch falls")
	_log_when_fired(rock, "Rock rolls downhill")
	_log_when_fired(bridge, "Bridge lowers")


func _build_characters() -> void:
	var script := load("res://scripts/debug/debug_character.gd")
	human = _make_character(script, "human", Vector2(14, 56), Color("4f7cac"), Vector2(60, FLOOR_Y - 40), -300.0)
	ginger = _make_character(script, "ginger", Vector2(22, 14), Color("e8873a"), Vector2(120, FLOOR_Y - 20), -330.0)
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
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	c.add_child(shape)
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
