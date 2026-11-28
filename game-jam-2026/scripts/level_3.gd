extends "res://scripts/campaign_level.gd"

enum Route { QUIET, GROUND, LOFT, BRIDGE }

@onready var human: CampaignActor = $Characters/Human
@onready var ginger: CampaignActor = $Characters/Ginger
@onready var active: CampaignActor = human
@onready var prompt: Label = $HUD/Card/Rows/Objective
@onready var last_safe_x := {human: 84.0, ginger: 84.0}

var route := Route.QUIET
var hatch_open := false
var first_bridge_open := false
var ground_pin := false
## Set by StoryChoices when you saved the owlet in Level 2: the tower bell
## can be rung right away and the mother owl raises the crossing for you.
var owl_bell := false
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
	StoryState.begin_level("level_3")
	var story := preload("res://scripts/story/level_3_choices.gd").new()
	story.name = "StoryChoices"  # Butterfly effect from Level 2 + the end-of-game card
	add_child(story)
	var gears := preload("res://scripts/story/mill_gears.gd").new()
	gears.name = "MillGears"  # meshing gears that spin up with the switches
	add_child(gears)
	gears.setup(self)
	var rotor := preload("res://scripts/story/wind_rotor.gd").new()
	rotor.name = "WindRotorFx"  # windmill + wind gusts + rope to the first bridge
	add_child(rotor)
	rotor.setup(self)
	if StoryState.happens("mice_help"):
		ground_pin = true
		$Machines/DrainPin.modulate = Color("#91e5b9")
		_hint("The mouse you fed reached the ruins first and released the low switch.", 7.0)
	elif StoryState.happens("frightened_mouse"):
		var guard := preload("res://scenes/enemies/demon_monster.tscn").instantiate() as CharacterBody2D
		guard.name = "SpillwayGuard"
		guard.position = Vector2(1350, 418)
		guard.set("patrol_distance", 30.0)
		guard.set("detect_inactive", false)
		$Encounter.add_child(guard)
		_hint("The fleeing mouse woke a guard near the mill pedal.", 7.0)
	elif StoryState.happens("startled_dog"):
		_hint("The dog took the low trail. Both mill switches still need to be released.", 7.0)
	setup_campaign()
	$HUD/Card/Rows/Header/Title.text = "Chapter 3: Sky Ruins"
	get_viewport().size_changed.connect(_resize_hud)
	_resize_hud()
	$Machines/Mouse.hide()
	$Machines/WindRibbon.hide()

func _physics_process(delta: float) -> void:
	if restarting_after_death:
		return
	var can_move := not complete and reaction_caption.is_empty()
	human.is_active = active == human and can_move
	ginger.is_active = active == ginger and can_move
	var push := Vector2(human.movement_axis() * human.move_speed * delta, 0.0) if can_move else Vector2.ZERO
	var pushing_crate := false
	if active == human and not push.is_zero_approx():
		var bump := human.move_and_collide(push, true)
		if bump and bump.get_collider() == $Crate:
			pushing_crate = bump.get_normal().x * signf(push.x) < -0.7
			if $Crate.position.x + push.x >= 95.0 and $Crate.position.x + push.x <= 280.0:
				$Crate.move_and_collide(push * 0.75)

	for actor: CampaignActor in [human, ginger]:
		actor.advance_movement(delta, actor == human and pushing_crate)
		if restarting_after_death:
			return
		if actor.position.y > 575.0:
			actor.position = Vector2(84.0, 370.0)
			if first_bridge_open and last_safe_x[actor] > 780.0:
				actor.position.x = last_safe_x[actor]
			actor.velocity = Vector2.ZERO
			$Platforming.feedback_time = 0.0
		if actor.is_on_floor():
			if actor.position.x > 1665.0:
				last_safe_x[actor] = 1667.0
			elif actor.position.x >= 825.0 and actor.position.x < 1410.0:
				last_safe_x[actor] = 835.0

	var focus := reaction_focus if is_instance_valid(reaction_focus) else active
	follow_campaign_camera(focus, 2200.0, delta)

	if can_move and ((final_gate_open and $Exit.overlaps_body(active)) or $SideTrail.at_exit(active)):
		complete = true
		$StoryChoices.finish("res://scenes/sky_home.tscn")  # "Because of you..." card
	_update_machines()
	sync_campaign_state([route, hatch_open, ground_pin, loft_pin, first_bridge_open, second_bridge_open, final_gate_open])
	if not restarting_after_death:
		_update_prompt()

func _process(delta: float) -> void:
	ambient_time += delta
	for cloud: Polygon2D in $Clouds.get_children():
		cloud.offset.x = sin(ambient_time * 0.28 + cloud.position.x * 0.013) * 31.0
	for ripple: Polygon2D in $Ripples.get_children():
		ripple.offset.x = sin(ambient_time * 1.3 + ripple.position.x) * 16.0
		ripple.modulate.a = 0.45 + 0.45 * absf(sin(ambient_time + ripple.position.y))
	if $Machines/WindRibbon.visible:
		$Machines/WindRibbon.scale.y = 0.75 + 0.23 * sin(ambient_time * 7.0)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if complete:
		return
	if not complete and reaction_caption.is_empty() and event.is_action_pressed("interact") and active.get_interaction_target() != null:
		active.interact()
		return
	if not complete and reaction_caption.is_empty() and event.is_action_pressed("interact") and near_supply(active):
		$Supply.interact(active)
		return
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
		return
	if complete or not reaction_caption.is_empty():
		return
	if event.is_action_pressed("switch_character"):
		active = ginger if active == human else human
	elif event.is_action_pressed("interact"):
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
		var names := ["OFF", "LOW", "HIGH", "BRIDGE"]
		_hint("Wind dial: " + names[route])
		create_tween().tween_property($Machines/Selector, "rotation", float(route) * 0.55, 0.30)
		return
	if active.position.distance_to(Vector2(911, 370)) < 37.0 and not second_bridge_open:
		_hint("Set the dial to LOW for the low switch. Then use HIGH for the switch on the ledge.", 8.0)
		return
	if owl_bell and not second_bridge_open and _near($Machines/Bell):
		_raise_skybridge(true)
		return
	if active == human and not second_bridge_open and ((_near($Machines/DrainPin) and not ground_pin) or (_near($Machines/LoftPin) and not loft_pin)):
		_hint("This switch is too small for human hands. Switch to Ginger (%s)." % settings.key_label(&"switch_character"))
		return
	if active == ginger and not second_bridge_open:
		if _near($Machines/DrainPin) and not ground_pin:
			if route != Route.GROUND:
				_hint("Set the wind dial to LOW first.")
			else:
				ground_pin = true
				$Machines/DrainPin.modulate = Color("#91e5b9")
				_hint("Low switch on! Turn the dial to HIGH.")
		elif _near($Machines/LoftPin) and not loft_pin:
			if route != Route.LOFT or not ground_pin:
				_hint("Press the low switch first, then set the dial to HIGH.")
			else:
				loft_pin = true
				$Machines/LoftPin.modulate = Color("#91e5b9")
				_hint("Both switches are on! Set the dial to BRIDGE.")
		elif _near($Machines/Bell):
			if route == Route.BRIDGE and ground_pin and loft_pin and _holds(human, $Machines/PumpPedal):
				_raise_skybridge()
			else:
				_hint("Turn on both switches. Set the dial to BRIDGE. Leave the human on the pedal and ring the bell.")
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
	await present_reaction("Ginger, what did you poke? A mouse just shot out of the wall!", wedge)
	await _tip(wedge, Vector2(400, 414), 1.2, 0.45)
	mouse.show()
	await _move(mouse, Vector2(519, 411.75), 0.72)
	await present_reaction("It's taking the cloth with it! Feel that wind?", mouse)
	$Machines/WindRibbon.show()
	await _move($Machines/WindRibbon, Vector2(537, 375), 0.64)
	await present_reaction("The rotor's turning! It's pulling up the bridge and the roof together!", bridge)
	var rise := reaction_tween().set_parallel()
	rise.tween_property(bridge, "position:y", 425.5, 1.0)
	rise.tween_property($Terrain/CrawlRoof, "position:y", 318.0, 0.8)
	await rise.finished
	bridge.collision_layer = 1
	$Platforming.open_crossing(1)
	first_bridge_open = true
	_end_reaction()

func _raise_skybridge(by_owl: bool = false) -> void:
	var bell: Node2D = $Machines/Bell
	var bridge: StaticBody2D = $Machines/SecondBridge
	if by_owl:
		await present_reaction("The mother owl heard the bell! She's waking the old mill for us!", bell)
	else:
		await present_reaction("Ginger rang the bell so hard the catch shook loose!", bell)
	await _ring_bell(bell)
	if by_owl and has_node("StoryChoices") and $StoryChoices.has_method("owl_answers_bell"):
		$StoryChoices.owl_answers_bell()
	var lifts: Array[AnimatableBody2D] = []
	for child in $Platforming.get_children():
		if child is AnimatableBody2D and child.get_meta(&"crossing", 0) == 2:
			lifts.append(child)
	if not lifts.is_empty():
		await present_reaction("Look! Stepping stones are rising out of the water!", lifts[lifts.size() / 2])
		for lift in lifts:
			_rise_from_water(lift)
			await create_tween().tween_interval(0.28).finished
		await create_tween().tween_interval(0.6).finished
	await present_reaction("Hear those gears? They're hauling the skybridge up to us!", bridge)
	StoryFX.shake(self, 1.5, 0.3)
	var haul := reaction_tween()
	haul.tween_property(bridge, "position", Vector2(1680, 425.5), 1.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await haul.finished
	StoryFX.dust(self, bridge.position + Vector2(0, -6), 8)
	bridge.collision_layer = 1
	$Platforming.open_crossing(2)
	second_bridge_open = true
	_end_reaction()

## A real swing: big, then smaller and smaller, with sound rings each time.
func _ring_bell(bell: Node2D) -> void:
	var swing := reaction_tween()
	for amount in [0.55, -0.42, 0.28, -0.16, 0.06, 0.0]:
		swing.tween_property(bell, "rotation", amount, 0.17).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if absf(amount) > 0.1:
			swing.tween_callback(_ring_wave.bind(bell.position + Vector2(0, -8)))
	StoryFX.shake(self, 1.2, 0.2)
	await swing.finished

func _ring_wave(at: Vector2) -> void:
	var wave := Line2D.new()
	wave.width = 1.5
	wave.default_color = Color(1.0, 0.93, 0.65, 0.9)
	var pts := PackedVector2Array()
	for i in 25:
		pts.append(Vector2.from_angle(i * TAU / 24) * 6.0)
	wave.points = pts
	wave.position = at
	wave.z_index = 20
	$Machines.add_child(wave)
	var grow := create_tween().set_parallel()
	grow.tween_property(wave, "scale", Vector2.ONE * 6.0, 0.7).set_ease(Tween.EASE_OUT)
	grow.tween_property(wave, "modulate:a", 0.0, 0.7)
	grow.chain().tween_callback(wave.queue_free)

## The platform rises from under the water with a splash, then settles.
func _rise_from_water(lift: AnimatableBody2D) -> void:
	var origins: Dictionary = $Platforming._motion_origins
	var rest: Vector2 = origins.get(lift, lift.position)
	lift.modulate.a = 0.0
	lift.show()
	var rise := create_tween().set_parallel()
	rise.tween_method(func(y: float) -> void:
		origins[lift] = Vector2(rest.x, y)
		lift.position = origins[lift]
	, rest.y + 45.0, rest.y, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_property(lift, "modulate:a", 1.0, 0.25)
	StoryFX.shards(lift, Color(0.62, 0.82, 0.9), 6)

func _open_skygate() -> void:
	var gate: StaticBody2D = $Machines/FinalGate
	await present_reaction("Keep your paw there, Ginger. One more turn... we're through!", gate)
	await _move(gate, gate.position + Vector2(0, -134), 0.95)
	gate.collision_layer = 0
	final_gate_open = true
	_end_reaction()

func _hint(text: String, duration: float = 4.0) -> void:
	hint = text
	hint_time = duration


func _end_reaction() -> void:
	reaction_caption = ""
	reaction_focus = null

func _tip(prop: Node2D, destination: Vector2, angle: float, seconds: float) -> Signal:
	var motion := reaction_tween().set_parallel()
	motion.tween_property(prop, "position", destination, seconds)
	motion.tween_property(prop, "rotation", angle, seconds)
	return motion.finished

func _move(prop: Node2D, destination: Vector2, seconds: float) -> Signal:
	var motion := reaction_tween()
	motion.tween_property(prop, "position", destination, seconds)
	return motion.finished

func _resize_hud() -> void:
	$HUD/Card.offset_right = minf(465.0, get_viewport_rect().size.x - 14.0)

func _update_prompt() -> void:
	refresh_controls()
	var character: Label = $HUD/Card/Rows/Header/Character
	character.text = str(active.name)
	character.modulate = Color("#ffc890") if active == ginger else Color.WHITE
	var objective := "Move the crate onto the stone plate."
	if complete:
		objective = "Ginger sees a light beyond the gate. Follow her!"
	elif not reaction_caption.is_empty():
		objective = "Open the sky gate." if second_bridge_open else ("Raise the skybridge." if first_bridge_open else "Release the first span.")
	elif $Platforming.feedback_time > 0.0:
		objective = "Use the floating platform to cross the spikes."
	elif hint_time > 0.0:
		objective = hint
	elif final_gate_open:
		objective = "Head through the open gate to the trail sign."
	elif second_bridge_open:
		objective = "Cross the floating platforms. Ginger holds the paw seal while the human turns the crank."
	elif first_bridge_open and active.position.x < 825.0:
		objective = "Follow the floating platforms to the wind dial."
	elif first_bridge_open:
		objective = "Use the wind dial and turn on both switches. Switches on: %d/2." % (int(ground_pin) + int(loft_pin))
	elif hatch_open:
		objective = "Send Ginger through the low passage. Press %s beside the loose stone." % settings.key_label(&"interact")
	prompt.text = campaign_objective(active, objective) if not complete and reaction_caption.is_empty() else objective

func puzzle_interaction_prompt() -> Dictionary:
	if not first_bridge_open:
		if active == ginger and hatch_open and _near($Machines/Wedge):
			return {"target": $Machines/Wedge, "label": "Release"}
		return {}
	if not second_bridge_open:
		if owl_bell and _near($Machines/Bell):
			return {"target": $Machines/Bell, "label": "Ring bell"}
		if active == human and ((_near($Machines/DrainPin) and not ground_pin) or (_near($Machines/LoftPin) and not loft_pin)):
			return {"target": $Machines/DrainPin if _near($Machines/DrainPin) else $Machines/LoftPin, "label": "Ginger only"}
		if active == human and _near($Machines/Selector):
			return {"target": $Machines/Selector, "label": "Turn dial"}
		if active == ginger:
			if not ground_pin and route == Route.GROUND and _near($Machines/DrainPin):
				return {"target": $Machines/DrainPin, "label": "Activate"}
			if not loft_pin and ground_pin and route == Route.LOFT and _near($Machines/LoftPin):
				return {"target": $Machines/LoftPin, "label": "Activate"}
			if route == Route.BRIDGE and ground_pin and loft_pin and _holds(human, $Machines/PumpPedal) and _near($Machines/Bell):
				return {"target": $Machines/Bell, "label": "Ring"}
	if second_bridge_open and not final_gate_open and active == human and _holds(ginger, $Machines/PawPlate) and _near($Machines/Crank):
		return {"target": $Machines/Crank, "label": "Open"}
	return {}
