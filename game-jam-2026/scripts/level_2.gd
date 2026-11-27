extends Node2D

const MELODY: Array[StringName] = [&"Amber", &"Teal", &"Violet"]
const CLUE := "Waystone: Begin with the cap above the roots.
Answer with the cap nearest the water. End with the one left behind."

@onready var human: CharacterBody2D = $Characters/Human
@onready var ginger: CharacterBody2D = $Characters/Ginger
@onready var active: CharacterBody2D = human
@onready var step_log: CharacterBody2D = $StepLog
@onready var prompt: Label = $HUD/Card/Rows/Objective

var notes := 0
enum Flow { STILL, DRAIN, VENT }

var bridge_open := false
var boardwalk_open := false
var burrow_home := false
var canopy_home := false
var flow := Flow.STILL
var animation_time := 0.0

var complete := false
var reaction_caption := ""
var reaction_focus: Node2D
var message := ""
var message_seconds := 0.0

func _ready() -> void:
	$HUD/Card/Rows/Header/Title.text = "02  Deepwood Swamp"
	get_viewport().size_changed.connect(_resize_hud)
	_resize_hud()
	$Sluice/BurrowMouse.hide()
	$Sluice/Lantern.modulate = Color("#5e6579")
	$Crossing/Fairy.hide()
	$Crossing/SecondFairy.hide()
	$Crossing/Bridge.rotation = -PI / 2.0

func _physics_process(delta: float) -> void:
	message_seconds -= delta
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
		if bump and bump.get_collider() == step_log and step_log.position.x + push.x >= 105.0 and step_log.position.x + push.x <= 266.0:
			step_log.move_and_collide(push * 0.75)

	for actor: CharacterBody2D in [human, ginger]:
		actor.move_and_slide()
		if actor.position.y > 560:
			get_tree().reload_current_scene()
			return

	var camera: Camera2D = $Camera2D
	var half_width := get_viewport_rect().size.x / (camera.zoom.x * 2.0)
	var focus := reaction_focus if is_instance_valid(reaction_focus) else active
	camera.position.x = clampf(focus.position.x, minf(half_width, 965.0), maxf(1930.0 - half_width, 965.0))
	camera.position.y = minf(310.0, get_viewport_rect().size.y / (camera.zoom.y * 2.0))

	if boardwalk_open and $Exit.overlaps_body(human) and $Exit.overlaps_body(ginger):
		complete = true
	var pedal: Polygon2D = $Crossing/Pedal
	pedal.color = Color("#76aa91") if _pedal_held() else Color("#c9784a")
	_update_prompt()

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

func _interact() -> void:
	if bridge_open and active.position.x >= 820.0:
		_interact_with_sluice()
		return
	if active.position.distance_to(Vector2(345, 380)) <= 49.0 and (active == human or ginger.position.distance_to($Mushrooms/Violet.position) > 28.0):
		_show_message(CLUE, 8.0)
		return
	if active != ginger or bridge_open:
		return
	if ginger.position.distance_to($Crossing/Mouse.position) <= 29.0:
		if notes != MELODY.size():
			_show_message("The mouse listens for three mushroom notes.")
		elif not _pedal_held():
			_show_message("The mouse waits. A heavy paw must hold the orange pedal.")
		else:
			_start_crossing()
		return
	for mushroom: Sprite2D in $Mushrooms.get_children():
		if ginger.position.distance_to(mushroom.position) <= 28.0:
			_play_note(mushroom)
			return

func _play_note(mushroom: Sprite2D) -> void:
	if notes == MELODY.size():
		return
	if mushroom.name != MELODY[notes]:
		notes = 0
		for cap: Sprite2D in $Mushrooms.get_children():
			cap.modulate = Color.WHITE
		_show_message("The notes fade. Try the melody again from the beginning.")
		return
	notes += 1
	mushroom.modulate = Color("#ffff8c")
	if notes == MELODY.size():
		_show_message("A mouse answers from beneath the roots.", 4.0)
	else:
		_show_message("The swamp echoes note %d of 3." % notes)

func _pedal_held() -> bool:
	return human.is_on_floor() and absf(human.position.x - $Crossing/Pedal.position.x) <= 17.0 and absf(human.position.y - 399.0) < 5.0

func _start_crossing() -> void:
	var mouse: Node2D = $Crossing/Mouse
	var fairy: Node2D = $Crossing/Fairy
	var branch: Node2D = $Crossing/Branch
	var stone: Node2D = $Crossing/Stone
	var latch: Node2D = $Crossing/Catch
	var bridge: StaticBody2D = $Crossing/Bridge

	_show_reaction("The pedal opens the mouse burrow. Ginger sends the mouse running.", mouse)
	await _move(mouse, Vector2(624, 390), 0.55)
	_show_reaction("The mouse wakes a fairy hiding in the moss.", fairy)
	fairy.show()
	await _move(fairy, Vector2(638, 263), 0.7)
	_show_reaction("The fairy shakes loose a rotten branch.", branch)
	await _tip(branch, Vector2(667, 333), 0.65, 0.65)
	_show_reaction("The falling branch knocks a stone onto the slope.", stone)
	await _move(stone, Vector2(680, 322), 0.4)
	await _tip(stone, latch.position, TAU, 0.7)
	_show_reaction("The rolling stone knocks out the bridge catch.", latch)
	await _move(latch, Vector2(796, 463), 0.5)
	_show_reaction("The bridge falls. The second fairy lifts the roots so the human can pass.", bridge)
	await _tip(bridge, Vector2(710, 425.5), 0.0, 0.75)
	bridge.collision_layer = 1
	var roots: StaticBody2D = $Terrain/TunnelRoof
	var second_fairy: Node2D = $Crossing/SecondFairy
	second_fairy.show()
	var lift := create_tween().set_parallel()
	lift.tween_property(roots, "position:y", 314.0, 0.65)
	lift.tween_property(second_fairy, "position", Vector2(580, 294), 0.65)
	await lift.finished
	bridge_open = true
	reaction_caption = ""
	reaction_focus = null

func _interact_with_sluice() -> void:
	if active.position.distance_to($Sluice/Wheel.position) < 36.0:
		if boardwalk_open:
			return
		if active == human:
			_turn_wheel()
		else:
			_show_message("The wheel is too heavy for Ginger. Ask the human.")
		return
	if active != ginger or boardwalk_open:
		return
	if not burrow_home and ginger.position.distance_to($Sluice/BurrowMouse.position) < 30.0:
		if flow != Flow.DRAIN:
			_show_message("Bubbles rise from the burrow. Its mouse needs dry ground.")
			return
		_guide_mouse($Sluice/BurrowMouse, Vector2(1360, 406), true)
	elif not canopy_home and ginger.position.distance_to($Sluice/CanopyMouse.position) < 30.0:
		if flow != Flow.VENT:
			_show_message("The canopy mouse watches the lantern. It won't descend in darkness.")
			return
		_guide_mouse($Sluice/CanopyMouse, Vector2(1374, 405), false)

func _turn_wheel() -> void:
	flow = ((flow + 1) % 3) as Flow
	var wheel: Sprite2D = $Sluice/Wheel
	var pool: Polygon2D = $Sluice/Pool
	var drained := flow == Flow.DRAIN
	var motion := create_tween().set_parallel()
	motion.tween_property(wheel, "rotation", wheel.rotation + TAU / 3, 0.32)
	motion.tween_property(pool, "scale:y", 0.12 if drained else 1.0, 0.45)
	$Sluice/BurrowMouse.visible = drained or burrow_home
	$Sluice/Lantern.modulate = Color("#fff3ad") if flow == Flow.VENT else Color("#5e6579")
	match flow:
		Flow.DRAIN:
			_show_message("DRAIN. Water retreats from the burrow.")
		Flow.VENT:
			_show_message("VENT. A warm draft reignites the canopy lantern.")
		Flow.STILL:
			_show_message("STILL. The channels fall quiet.")

func _guide_mouse(mouse: Sprite2D, destination: Vector2, from_burrow: bool) -> void:
	_show_reaction("Ginger coaxes the mouse toward the counterweight.", mouse)
	if not from_burrow:
		await _move(mouse, Vector2(1320, 316), 0.3)
	await _move(mouse, destination, 0.9)
	if from_burrow:
		burrow_home = true
	else:
		canopy_home = true
	if burrow_home and canopy_home:
		await _raise_boardwalk()
	else:
		_show_message("One mouse holds a release pin. The other pin is still in place.")
	reaction_caption = ""
	reaction_focus = null

func _raise_boardwalk() -> void:
	var weight: Node2D = $Sluice/Counterweight
	var walkway: StaticBody2D = $Sluice/Boardwalk
	_show_reaction("Together the mice pull both release pins. The counterweight drops.", weight)
	var pull := create_tween().set_parallel()
	for mouse: Sprite2D in [$Sluice/BurrowMouse, $Sluice/CanopyMouse]:
		pull.tween_property(mouse, "position:x", mouse.position.x - 13.0, 0.36)
	await pull.finished
	await _move(weight, Vector2(1384, 459), 0.7)
	_show_reaction("The weight hauls a sunken boardwalk out of the water.", walkway)
	await _move(walkway, Vector2(1485, 425.5), 1.1)
	walkway.collision_layer = 1
	boardwalk_open = true

func _process(delta: float) -> void:
	animation_time += delta
	for actor: CharacterBody2D in [human, ginger]:
		var visual: Sprite2D = actor.get_node("Visual")
		if absf(actor.velocity.x) > 1.0:
			visual.flip_h = actor.velocity.x < 0.0
		var walking := actor.is_on_floor() and absf(actor.get_real_velocity().x) > 5.0
		visual.position.y = -absf(sin(animation_time * 15.0)) * 2.2 if walking else sin(animation_time * 3.0) * 0.55
		visual.rotation = sin(animation_time * 15.0) * 0.07 if walking else 0.0
	for fairy: Sprite2D in [$Crossing/Fairy, $Crossing/SecondFairy]:
		fairy.offset.y = sin(animation_time * 5.0) * 2.0
		fairy.scale.x = absf(fairy.scale.y) * (0.8 + 0.2 * sin(animation_time * 36.0))
	for mushroom: Sprite2D in $Mushrooms.get_children():
		mushroom.rotation = sin(animation_time * 2.5 + mushroom.position.x) * 0.045
	for i in $Fireflies.get_child_count():
		var light: Polygon2D = $Fireflies.get_child(i)
		var phase := animation_time * 1.8 + i * 1.31
		light.offset = Vector2(sin(phase * 0.64) * 12.0, cos(phase * 0.57) * 7.0)
		light.modulate.a = 0.25 + 0.65 * (0.5 + 0.5 * sin(phase))
	for ripple: Node2D in $CanopyScenery.get_children():
		if ripple.name.begins_with("EastRipple"):
			ripple.scale.x = 0.75 + 0.28 * sin(animation_time * 1.7 + ripple.position.y)

func _show_message(text: String, seconds: float = 3.0) -> void:
	message = text
	message_seconds = seconds

func _show_reaction(text: String, target: Node2D) -> void:
	reaction_caption = text
	reaction_focus = target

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
	var objective := "Read the waystone. The human can move the log to help Ginger reach the high cap."
	if complete:
		prompt.text = "Deepwood Swamp cleared!"
		return
	if not reaction_caption.is_empty():
		prompt.text = reaction_caption + "   |"
		return
	if boardwalk_open:
		objective = "Take both characters across the boardwalk to the trail sign."
	elif bridge_open:
		var mice_ready := int(burrow_home) + int(canopy_home)
		objective = "Cross to the sluice. Help both mice reach the counterweight.  (%d/2)" % mice_ready
	elif notes == MELODY.size():
		objective = "Hold the orange pedal with the human. Send Ginger into the mouse passage."
	if message_seconds > 0.0:
		objective = message
	if $Platforming.feedback_time > 0.0:
		objective = "Watch the spikes. Jump onto the floating platform to cross."
	prompt.text = objective
