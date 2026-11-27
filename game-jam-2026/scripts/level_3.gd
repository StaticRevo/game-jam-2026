extends Node2D

enum Route { QUIET, GROUND, LOFT, BRIDGE }

@onready var human: CharacterBody2D = $Characters/Human
@onready var ginger: CharacterBody2D = $Characters/Ginger
@onready var active: CharacterBody2D = human
@onready var prompt: Label = $HUD/Card/Rows/Objective
@onready var last_safe_x := {human: 84.0, ginger: 84.0}

var route := Route.QUIET
var hatch_open := false
var first_bridge_open := false
var ground_pin := false
var loft_pin := false
var second_bridge_open := false
var final_gate_open := false
var complete := false
var reaction_caption := ""
var reaction_focus: Node2D
var ambient_time := 0.0
var hint := ""
var hint_time := 0.0

func _ready() -> void:
	$HUD/Card/Rows/Header/Title.text = "03  Sky Ruins"
	get_viewport().size_changed.connect(_resize_hud)
	_resize_hud()
	$Machines/Mouse.hide()
	$Machines/WindRibbon.hide()

func _physics_process(delta: float) -> void:
	for actor: CharacterBody2D in [human, ginger]:
		if not actor.is_on_floor():
			actor.velocity.y += 980.0 * delta
		actor.velocity.x = 0.0

	var direction := float(Input.is_physical_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"))
	direction -= float(Input.is_physical_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"))
	if not complete and reaction_caption.is_empty():
		active.velocity.x = direction * (150.0 if active == human else 135.0)
	var push := Vector2(active.velocity.x * delta, 0.0)
	if active == human and not push.is_zero_approx():
		var bump := human.move_and_collide(push, true)
		if bump and bump.get_collider() == $Crate and $Crate.position.x + push.x >= 95.0 and $Crate.position.x + push.x <= 280.0:
			$Crate.move_and_collide(push * 0.75)

	for actor: CharacterBody2D in [human, ginger]:
		actor.move_and_slide()
		if actor.position.y > 575.0:
			actor.position = Vector2(84.0, 370.0)
			if first_bridge_open and last_safe_x[actor] > 780.0:
				actor.position.x = last_safe_x[actor]
			actor.velocity = Vector2.ZERO
			$Platforming.feedback_time = 0.0
		if actor.is_on_floor():
			if actor.position.x > 1665.0:
				last_safe_x[actor] = 1685.0
			elif actor.position.x > 795.0 and actor.position.x < 1410.0:
				last_safe_x[actor] = 801.0

	var camera: Camera2D = $Camera2D
	var half_width := get_viewport_rect().size.x / (camera.zoom.x * 2.0)
	var focus := reaction_focus if is_instance_valid(reaction_focus) else active
	camera.position.x = clampf(focus.position.x, minf(half_width, 1100.0), maxf(2200.0 - half_width, 1100.0))
	camera.position.y = minf(310.0, get_viewport_rect().size.y / (camera.zoom.y * 2.0))

	if final_gate_open and $Exit.overlaps_body(human) and $Exit.overlaps_body(ginger):
		complete = true
	_update_machines()
	_update_prompt()

func _process(delta: float) -> void:
	ambient_time += delta
	for actor: CharacterBody2D in [human, ginger]:
		var visual: AnimatedSprite2D = actor.get_node("Visual")
		var moving := absf(actor.get_real_velocity().x) > 8.0
		if absf(actor.velocity.x) > 5.0:
			visual.flip_h = actor.velocity.x < 0.0
		var pose: StringName = &"idle"
		if not actor.is_on_floor():
			pose = &"jump"
		elif moving:
			pose = &"walk"
		if visual.animation != pose:
			visual.play(pose)

	hint_time = maxf(hint_time - delta, 0.0)
	for cloud: Polygon2D in $Clouds.get_children():
		cloud.offset.x = sin(ambient_time * 0.28 + cloud.position.x * 0.013) * 31.0
	for ripple: Polygon2D in $Ripples.get_children():
		ripple.offset.x = sin(ambient_time * 1.3 + ripple.position.x) * 16.0
		ripple.modulate.a = 0.45 + 0.45 * absf(sin(ambient_time + ripple.position.y))
	if first_bridge_open or not reaction_caption.is_empty():
		$Machines/WindRotor.rotation += delta * 2.9
	if ground_pin:
		$Machines/Gears.rotation += delta * 2.0
	if loft_pin:
		$Machines/Pinion.rotation -= delta * 3.0
	if $Machines/WindRibbon.visible:
		$Machines/WindRibbon.scale.y = 0.75 + 0.23 * sin(ambient_time * 7.0)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_R:
		get_tree().reload_current_scene()
		return
	if complete or not reaction_caption.is_empty():
		return
	match event.physical_keycode:
		KEY_Q:
			active = ginger if active == human else human
		KEY_SPACE:
			if active.is_on_floor():
				active.velocity.y = -290.0 if active == human else -400.0
		KEY_E:
			_interact()

func _update_machines() -> void:
	if not hatch_open and absf($Crate.position.x - $Machines/Plate.position.x) <= 13.0:
		hatch_open = true
		$Machines/Plate.color = Color("#a1d4b3")
		$Machines/Hatch.collision_layer = 0
		create_tween().tween_property($Machines/Hatch, "position:y", 370.0, 0.42)
	$Machines/PumpPedal.color = _standing_on(human, $Machines/PumpPedal)
	$Machines/PawPlate.color = _standing_on(ginger, $Machines/PawPlate)

func _standing_on(actor: CharacterBody2D, pad: Node2D) -> Color:
	if _holds(actor, pad):
		return Color("#a1d4b3")
	return Color("#c96e49")

func _holds(actor: CharacterBody2D, pad: Node2D) -> bool:
	var floor_y := 399.0 if actor == human else 408.0
	return actor.is_on_floor() and absf(actor.position.y - floor_y) < 5.0 and absf(actor.position.x - pad.position.x) < 17.0

func _near(prop: Node2D) -> bool:
	return active.position.distance_to(prop.position) <= 30.0

func _interact() -> void:
	if not first_bridge_open:
		if active == ginger and hatch_open and _near($Machines/Wedge):
			_release_wind()
		return
	if _near($Machines/Selector) and active == human and not second_bridge_open:
		route = ((int(route) + 1) % 4) as Route
		var names := ["QUIET", "LOWER SHAFT", "UPPER SHAFT", "BRIDGE SHAFT"]
		_hint("Wind selector: " + names[route])
		create_tween().tween_property($Machines/Selector, "rotation", float(route) * 0.55, 0.30)
		return
	if active.position.distance_to(Vector2(911, 370)) < 37.0 and not second_bridge_open:
		_hint("Wind tablet: The upper shaft needs a lower anchor. Once both pins bite, send the wind to the span. Keep pressure while the bell rings.", 8.0)
		return
	if active == ginger and not second_bridge_open:
		if _near($Machines/DrainPin) and not ground_pin:
			if route != Route.GROUND:
				_hint("The lower pin rattles. Send wind to the lower shaft.")
			else:
				ground_pin = true
				$Machines/DrainPin.modulate = Color("#91e5b9")
				_hint("Lower pin locked. The upper shaft has an anchor.")
		elif _near($Machines/LoftPin) and not loft_pin:
			if route != Route.LOFT or not ground_pin:
				_hint("The loft pin needs an anchored lower shaft and wind through the upper shaft.")
			else:
				loft_pin = true
				$Machines/LoftPin.modulate = Color("#91e5b9")
				_hint("Loft pin locked. Route the wind to the bridge shaft.")
		elif _near($Machines/Bell):
			if route == Route.BRIDGE and ground_pin and loft_pin and _holds(human, $Machines/PumpPedal):
				_raise_skybridge()
			else:
				_hint("The bell needs both pins, the bridge shaft, and the human holding the wind pedal.")
		return
	if second_bridge_open and not final_gate_open and active == human and _near($Machines/Crank):
		if _holds(ginger, $Machines/PawPlate):
			_open_skygate()
		else:
			_hint("The crank is locked. Ginger must hold the paw seal.")

func _release_wind() -> void:
	var wedge: Node2D = $Machines/Wedge
	var mouse: Node2D = $Machines/Mouse
	var bridge: StaticBody2D = $Machines/FirstBridge
	_show_reaction("Ginger taps a loose stone. A startled mouse bolts.", wedge)
	await _tip(wedge, Vector2(400, 414), 1.2, 0.45)
	mouse.show()
	await _move(mouse, Vector2(519, 404), 0.72)
	_show_reaction("The mouse yanks the cloth over a wind shaft.", mouse)
	$Machines/WindRibbon.show()
	await _move($Machines/WindRibbon, Vector2(537, 375), 0.64)
	_show_reaction("The rotor spins. Its pulley lifts the first span and the crawl roof.", bridge)
	var rise := create_tween().set_parallel()
	rise.tween_property(bridge, "position:y", 425.5, 1.0)
	rise.tween_property($Terrain/CrawlRoof, "position:y", 318.0, 0.8)
	await rise.finished
	bridge.collision_layer = 1
	first_bridge_open = true
	_end_reaction()

func _raise_skybridge() -> void:
	var bell: Node2D = $Machines/Bell
	var bridge: StaticBody2D = $Machines/SecondBridge
	_show_reaction("The bell shakes loose the counterweight pawl.", bell)
	await _tip(bell, bell.position, 0.50, 0.23)
	await _tip(bell, bell.position, -0.36, 0.21)
	await _tip(bell, bell.position, 0.0, 0.24)
	_show_reaction("Both gears engage. The wind hoists the skybridge.", bridge)
	await _move(bridge, Vector2(1545, 425.5), 1.15)
	bridge.collision_layer = 1
	second_bridge_open = true
	_end_reaction()

func _open_skygate() -> void:
	var gate: StaticBody2D = $Machines/FinalGate
	_show_reaction("The paw seal yields. The crank lifts the last gate.", gate)
	await _move(gate, gate.position + Vector2(0, -134), 0.95)
	gate.collision_layer = 0
	final_gate_open = true
	_end_reaction()

func _hint(text: String, duration: float = 4.0) -> void:
	hint = text
	hint_time = duration

func _show_reaction(caption: String, focus: Node2D) -> void:
	reaction_caption = caption
	reaction_focus = focus

func _end_reaction() -> void:
	reaction_caption = ""
	reaction_focus = null

func _tip(prop: Node2D, destination: Vector2, angle: float, seconds: float) -> Signal:
	var motion := create_tween().set_parallel()
	motion.tween_property(prop, "position", destination, seconds)
	motion.tween_property(prop, "rotation", angle, seconds)
	return motion.finished

func _move(prop: Node2D, destination: Vector2, seconds: float) -> Signal:
	var motion := create_tween()
	motion.tween_property(prop, "position", destination, seconds)
	return motion.finished

func _resize_hud() -> void:
	$HUD/Card.offset_right = minf(465.0, get_viewport_rect().size.x - 14.0)

func _update_prompt() -> void:
	var character: Label = $HUD/Card/Rows/Header/Character
	character.text = str(active.name)
	character.modulate = Color("#ffc890") if active == ginger else Color.WHITE
	var objective := "Move the crate onto the stone plate."
	if complete:
		objective = "Sky Ruins cleared! Ginger and the human are home."
	elif not reaction_caption.is_empty():
		objective = reaction_caption
	elif $Platforming.feedback_time > 0.0:
		objective = "Use the floating platform to cross the spikes."
	elif hint_time > 0.0:
		objective = hint
	elif final_gate_open:
		objective = "Bring both characters to the trail sign."
	elif second_bridge_open:
		objective = "Cross the skybridge. Ginger holds the paw seal while the human turns the crank."
	elif first_bridge_open:
		objective = "Read the wind tablet and route the wind. Pins secured: %d/2." % (int(ground_pin) + int(loft_pin))
	elif hatch_open:
		objective = "Send Ginger through the low passage. Press E beside the loose stone."
	prompt.text = objective
