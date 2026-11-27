extends Node2D

@onready var human: CharacterBody2D = $Characters/Human
@onready var ginger: CharacterBody2D = $Characters/Ginger
@onready var active: CharacterBody2D = human
@onready var shelf: StaticBody2D = $CheeseChain/CollapsingShelf
@onready var log_bridge: StaticBody2D = $PotChain/LogBridge
@onready var prompt: Label = $HUD/Card/Rows/Objective

var cheese_started := false
var cheese_finished := false
var pot_started := false
var pot_finished := false
var complete := false
var house_pedal_held := false
var garden_latch_open := false
var reaction_caption := ""
var reaction_focus: Node2D

var ambient_time := 0.0

func _ready() -> void:
	$HUD/Card/Rows/Header/Title.text = "01  Trouble at Home"
	get_viewport().size_changed.connect(_resize_hud)
	_resize_hud()
	$CheeseChain/Mouse.hide()
	$CheeseChain/Owl.hide()
	shelf.rotation = PI / 2.0
	shelf.position = Vector2(495, 335)
	# The shelf and logs must finish moving before supporting a player.
	shelf.collision_layer = 0
	log_bridge.hide()
	log_bridge.collision_layer = 0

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
		if bump and bump.get_collider() in $Crates.get_children():
			var crate := bump.get_collider() as CharacterBody2D
			# Leave enough room to recover either crate at the edge of its floor.
			var limits := Vector2(108, 448) if crate == $Crates/FirstCrate else Vector2(691, 1030)
			if crate.position.x + push.x >= limits.x and crate.position.x + push.x <= limits.y:
				crate.move_and_collide(push * 0.75)

	for actor: CharacterBody2D in [human, ginger]:
		actor.move_and_slide()
		if actor.position.y > 560:
			get_tree().reload_current_scene()
			return

	var camera: Camera2D = $Camera2D
	var half_width := get_viewport_rect().size.x / (camera.zoom.x * 2.0)
	var focus := reaction_focus if is_instance_valid(reaction_focus) else active
	camera.position.x = clampf(focus.position.x, minf(half_width, 720.0), maxf(1440.0 - half_width, 720.0))
	camera.position.y = minf(310.0, get_viewport_rect().size.y / (camera.zoom.y * 2.0))

	if pot_finished and $Exit.overlaps_body(human) and $Exit.overlaps_body(ginger):
		complete = true
	_update_stations()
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

	for mote: Polygon2D in $Ambient.get_children():
		var phase := ambient_time + mote.position.x * 0.31
		mote.offset = Vector2(sin(phase * 0.63) * 9.0, cos(phase * 0.87) * 7.0)
		mote.modulate.a = 0.25 + 0.55 * (0.5 + 0.5 * sin(phase * 1.8))

	var owl: Sprite2D = $CheeseChain/Owl
	if owl.visible:
		owl.scale.y = 1.06 + sin(ambient_time * 30.0) * 0.13

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if not reaction_caption.is_empty() and event.physical_keycode != KEY_R:
		return
	match event.physical_keycode:
		KEY_R:
			get_tree().reload_current_scene()
		KEY_Q:
			if not complete:
				active = ginger if active == human else human
		KEY_SPACE:
			if not complete and active.is_on_floor():
				active.velocity.y = -290.0 if active == human else -400.0
		KEY_E:
			if active != ginger:
				return
			if house_pedal_held and not cheese_started and _near($CheeseChain/Cheese):
				_drop_cheese()
			elif garden_latch_open and not pot_started and _near($PotChain/Flowerpot):
				_drop_flowerpot()

func _update_stations() -> void:
	var house_pedal: Polygon2D = $PuzzleStations/HousePedal
	house_pedal_held = human.is_on_floor() and absf(human.position.x - house_pedal.position.x) <= 23.0 and absf(human.position.y - 399.0) < 5.0
	house_pedal.color = Color("#76aa91") if house_pedal_held or cheese_started else Color("#cc693b")
	$PuzzleStations/CheeseCover.visible = not (house_pedal_held or cheese_started)

	var garden_plate: Polygon2D = $PuzzleStations/GardenPlate
	if cheese_finished and not garden_latch_open and absf($Crates/SecondCrate.position.x - garden_plate.position.x) <= 12.0:
		garden_latch_open = true
		garden_plate.color = Color("#76aa91")
		$PuzzleStations/PotCover.hide()

func _near(prop: Node2D) -> bool:
	return ginger.position.distance_to(prop.position) < 32.0

func _drop_cheese() -> void:
	cheese_started = true
	var cheese: Node2D = $CheeseChain/Cheese
	var mouse: Node2D = $CheeseChain/Mouse
	var owl: Node2D = $CheeseChain/Owl
	var brace: Node2D = $CheeseChain/ShelfBrace

	_show_reaction("The cheese slips off the shelf.", cheese)
	await _tip(cheese, Vector2(451, 410), 1.4, 0.6)
	_show_reaction("A mouse darts out and snatches it.", mouse)
	mouse.show()
	await _move(mouse, Vector2(451, 410), 0.55)
	cheese.reparent(mouse, true)

	_show_reaction("The owl spots the mouse and swoops.", owl)
	owl.show()
	var chase := create_tween().set_parallel()
	chase.tween_property(mouse, "position", Vector2(492, 388), 0.8)
	chase.tween_property(owl, "position", Vector2(488, 379), 0.8)
	await chase.finished

	_show_reaction("The owl clips the shelf brace.", brace)
	var impact := create_tween().set_parallel()
	impact.tween_property(owl, "position", Vector2(535, 315), 0.55)
	impact.tween_property(mouse, "position", Vector2(455, 409), 0.55)
	impact.tween_property(brace, "position", Vector2(518, 412), 0.45)
	impact.tween_property(brace, "rotation", 1.4, 0.45)
	await impact.finished

	_show_reaction("The shelf drops across the gap.", shelf)
	await _tip(shelf, Vector2(570, 424), 0.0, 0.7)
	shelf.collision_layer = 1
	cheese_finished = true
	_end_reaction()

func _drop_flowerpot() -> void:
	pot_started = true
	var flowerpot: Node2D = $PotChain/Flowerpot
	var dog: Node2D = $PotChain/Dog
	var fence: StaticBody2D = $PotChain/Fence
	var logs: Node2D = $PotChain/Logs
	var lever: Node2D = $PotChain/GateLever
	var gate: StaticBody2D = $PotChain/ExitGate

	_show_reaction("The flowerpot lands beside the sleeping dog.", flowerpot)
	await _tip(flowerpot, Vector2(1032, 405), 1.2, 0.65)
	_show_reaction("The startled dog bolts into the fence.", dog)
	await _move(dog, Vector2(1051, 374), 0.25)
	await _move(dog, Vector2(1070, 401), 0.4)

	_show_reaction("The broken fence releases the stacked logs.", fence)
	fence.collision_layer = 0
	await _tip(fence, Vector2(1083, 413), -1.4, 0.55)
	var roll := create_tween()
	roll.tween_property(logs, "position", Vector2(1080, 395), 0.35)
	roll.tween_property(logs, "position", Vector2(1158, 422), 0.65)
	roll.parallel().tween_property(logs, "rotation", TAU, 0.65)
	await roll.finished

	_show_reaction("The logs hit the gate lever.", lever)
	await _tip(lever, lever.position, 1.1, 0.45)
	_show_reaction("The gate lifts as the logs settle across the gap.", gate)
	await _move(logs, log_bridge.position, 0.35)
	logs.hide()
	log_bridge.show()
	log_bridge.collision_layer = 1
	await _move(gate, gate.position + Vector2(0, -140), 0.55)
	gate.collision_layer = 0
	pot_finished = true
	_end_reaction()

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
	if complete:
		prompt.text = "Level 1 complete!"
		return
	if not reaction_caption.is_empty():
		prompt.text = reaction_caption + "   |"
		return
	var objective := "Push the first crate under the shelf. Then park the human on the orange pedal."
	if pot_finished:
		objective = "Bring both characters to the exit."
	elif cheese_finished:
		if not garden_latch_open:
			objective = "Cross the bridge. Push the second crate onto the orange garden plate to unlatch the pot."
		elif active == ginger and _near($PotChain/Flowerpot):
			objective = "E Knock down the flowerpot"
		else:
			objective = "The pot is unlocked. Move the crate from the plate to the shelf so Ginger can climb."
	elif house_pedal_held:
		objective = "Leave the human on the pedal. Switch to Ginger and climb to the cheese."
		if active == ginger and _near($CheeseChain/Cheese):
			objective = "E Knock down the cheese"
	elif active == ginger:
		objective = "The human must stay on the orange pedal to uncover the cheese."
	if $Platforming.feedback_time > 0.0:
		objective = "Watch the spikes. Jump onto the floating platform to cross."
	prompt.text = objective
