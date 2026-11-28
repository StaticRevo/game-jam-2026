extends "res://scripts/campaign_level.gd"

@export var route_title := ""
@export_enum("Calm", "High Water", "Flash Flood") var flood_stage := 0
@export var melody: Array[StringName] = [&"Amber", &"Teal", &"Violet"]
var clue := ""

@onready var human: CampaignActor = $Characters/Human
@onready var ginger: CampaignActor = $Characters/Ginger
@onready var active: CampaignActor = human
@onready var step_log: CharacterBody2D = $StepLog
@onready var prompt: Label = $HUD/Card/Rows/Objective

var button_pressed := false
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
	setup_campaign()
	silent_reactions = true  # show, don't tell
	if flood_stage != 0:
		for child in $Platforming.get_children():
			if child.get_meta(&"calm_only", false):
				child.queue_free()
	clue = "Play each cap once in this order: " + ", ".join(PackedStringArray(melody)) + "."
	$Platforming.configure_swamp_crossings([0.0, 6.0, 2.0][flood_stage], [0.0, 6.0, 4.0][flood_stage], [1.65, 1.1, 1.4][flood_stage])
	var entrance_name: String = ["Deepwood Swamp", "High Water", "Flash Flood"][flood_stage]
	if not route_title.is_empty():
		entrance_name = route_title.trim_prefix("Chapter 2: ")
	$Scenery/StartingSign.text = entrance_name
	$HUD/Card/Rows/Header/Title.text = "Chapter 2: " + entrance_name
	if flood_stage > 0:
		_show_message(["", "High Water has four flooded stretches. Time your jumps onto the drifting logs.", "Cross three flooded hollows on drifting logs. Watch for the guard."][flood_stage], 7.0)
	get_viewport().size_changed.connect(_resize_hud)
	_resize_hud()
	$Sluice/BurrowMouse.hide()
	$Sluice/Lantern.modulate = Color("#5e6579")
	$Crossing/Fairy.hide()
	$Crossing/SecondFairy.hide()
	$Crossing/Bridge.rotation = -PI / 2.0

func _physics_process(delta: float) -> void:
	if restarting_after_death:
		return
	message_seconds -= delta
	var can_move := not complete and reaction_caption.is_empty()
	human.is_active = active == human and can_move
	ginger.is_active = active == ginger and can_move
	var push := Vector2(human.movement_axis() * human.move_speed * delta, 0.0) if can_move else Vector2.ZERO
	if active == human and not push.is_zero_approx():
		var bump := human.move_and_collide(push, true)
		if bump and bump.get_collider() == step_log and step_log.position.x + push.x >= 105.0 and step_log.position.x + push.x <= 266.0:
			step_log.move_and_collide(push * 0.75)

	for actor: CampaignActor in [human, ginger]:
		actor.advance_movement(delta)
		if actor.position.y > 560:
			actor.die()
		if restarting_after_death:
			return

	var focus := reaction_focus if is_instance_valid(reaction_focus) else active
	follow_campaign_camera(focus, 1930.0, delta)

	if can_move and party_at_exit(boardwalk_open):
		await run_offscreen()
		if has_node("StoryChoices"):
			$StoryChoices.finish("res://scenes/level_3.tscn")  # "Because of you..." card
		else:
			finish_after_pause("res://scenes/level_3.tscn")
		return
	if not button_pressed and $StoryChoices.dog_on_pedal():
		_press_button()
	sync_campaign_state([button_pressed, notes, flow, burrow_home, canopy_home, bridge_open, boardwalk_open])
	if not restarting_after_death:
		_update_prompt()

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

func _near_melody_stone() -> bool:
	return active.global_position.distance_to($MelodyStone.global_position) <= 35.0

func _interact() -> void:
	if bridge_open and active.position.x >= 820.0:
		_interact_with_sluice()
		return
	if _at_button():
		_press_button()
		return
	if _near_melody_stone():
		_show_message(clue, 14.0)
		return
	if active != ginger or bridge_open:
		return
	if ginger.position.distance_to($Crossing/Mouse.position) <= 29.0:
		if notes != melody.size():
			_echo_next_note()
		elif not button_pressed:
			_show_message("The mouse waits. Press the orange button to unlock its passage.")
		else:
			_start_crossing()
		return
	for mushroom: Sprite2D in $Mushrooms.get_children():
		if ginger.position.distance_to(mushroom.position) <= 28.0:
			_play_note(mushroom)
			return

func _echo_next_note() -> void:
	var cap: Sprite2D = $Mushrooms.get_node(NodePath(String(melody[notes])))
	var mouse: Sprite2D = $Crossing/Mouse
	await present_reaction("Listen to the mouse.", mouse)
	_sound_note(cap)
	ButterflySignal.travel(mouse, cap, 0.8)
	await create_tween().tween_interval(0.8).finished
	reaction_focus = cap
	_sound_note(cap)
	StoryFX.sparkles(cap, 8)
	await create_tween().tween_interval(1.1).finished
	reaction_caption = ""
	reaction_focus = null
	_show_message("The mouse sang back the %s cap. Play it next." % cap.name, 4.0)

func _play_note(mushroom: Sprite2D) -> void:
	if notes == melody.size():
		return
	_sound_note(mushroom)
	if mushroom.name != melody[notes]:
		notes = 0
		for cap: Sprite2D in $Mushrooms.get_children():
			cap.modulate = Color.WHITE
		_show_message("The notes fade. Try the melody again from the beginning.")
		return
	notes += 1
	mushroom.modulate = Color("#ffff8c")
	if notes == melody.size():
		_show_message("A mouse answers from beneath the roots.", 4.0)
	else:
		_show_message("The swamp echoes note %d of %d." % [notes, melody.size()])

func _sound_note(mushroom: Sprite2D) -> void:
	$MushroomTone.pitch_scale = pow(2.0, [0, 2, 4, 5, 7, 9, 11][melody.find(mushroom.name)] / 12.0)
	$MushroomTone.play()

func _at_button() -> bool:
	return not button_pressed and active.global_position.distance_to($Crossing/Pedal.global_position) <= 32.0

func _press_button() -> void:
	button_pressed = true
	$Crossing/Pedal/Cap.position.y = 5
	$Crossing/Pedal/Cap.color = Color("#dd7d31")
	_show_message("Click! The mouse passage is unlocked.", 3.0)

func _start_crossing() -> void:
	var mouse: Node2D = $Crossing/Mouse
	var fairy: Node2D = $Crossing/Fairy
	var branch: Node2D = $Crossing/Branch
	var stone: Node2D = $Crossing/Stone
	var latch: Node2D = $Crossing/Catch
	var bridge: StaticBody2D = $Crossing/Bridge

	# The mouse pops out and scampers off.
	await present_reaction("Out pops the mouse! Ginger, give the poor thing some room.", mouse)
	await ReactionJuice.startle(self, mouse, 8.0)
	await ReactionJuice.scurry(self, mouse, Vector2(589, 411.75), 0.5, 5.0)

	# The scamper wakes a fairy in the moss.
	await present_reaction("Was that moss snoring? The mouse just woke a fairy!", fairy)
	fairy.show()
	StoryFX.sparkles(fairy, 8)
	await ReactionJuice.swoop(self, fairy, Vector2(638, 263), 0.8, -50.0, false)
	StoryFX.sparkles(fairy, 6)

	# She lands on a rotten branch. It snaps.
	await present_reaction("Easy on that branch, little fairy. It's rotten!", branch)
	await ReactionJuice.wobble(self, branch, 0.08, 2)
	StoryFX.shards(branch, Color(0.45, 0.32, 0.2), 6)
	await ReactionJuice.fall(self, branch, Vector2(667, 333), 0.65, 0.55, 0.8)

	# The branch knocks a stone loose. It rolls down and hits the catch.
	await present_reaction("That branch knocked a stone loose. It's picking up speed!", stone)
	await ReactionJuice.fall(self, stone, Vector2(680, 322), 0.0, 0.35, 0.6)
	await ReactionJuice.roll(self, stone, latch.position, TAU, 0.65)

	await present_reaction("There goes the catch! Stand clear of the bridge!", latch)
	StoryFX.shards(latch, Color(0.6, 0.6, 0.65), 6)
	ReactionJuice.roll(self, stone, Vector2(835, 404), TAU, 0.4)
	await ReactionJuice.fall(self, latch, Vector2(796, 463), 1.2, 0.45, 0.6)
	latch.hide()

	# The bridge slams down.
	await present_reaction("Down comes the bridge. Oh, thank you, fairy! I can fit under those roots now.", bridge)
	await ReactionJuice.fall(self, bridge, Vector2(608, 425.5), 0.0, 0.6, 2.2)
	bridge.collision_layer = 1

	# A second fairy lifts the roots out of the way.
	var roots: StaticBody2D = $Terrain/TunnelRoof
	var second_fairy: Node2D = $Crossing/SecondFairy
	second_fairy.show()
	StoryFX.sparkles(second_fairy, 8)
	ReactionJuice.swoop(self, second_fairy, Vector2(580, 294), 0.7, -30.0, false)
	await ReactionJuice.heave(self, roots, Vector2(roots.position.x, 314.0), 0.7)
	StoryFX.sparkles(second_fairy, 6)
	$Platforming.open_crossing(1)
	await ReactionJuice.reveal(self, bridge)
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
	if _can_signal_mice():
		_raise_boardwalk()
		return
	if not burrow_home and ginger.position.distance_to($Sluice/BurrowMouse.position) < 30.0:
		if flow == Flow.STILL:
			_show_message("The mouse hole is flooded. Turn the wheel to drain it.")
			return
		_guide_mouse($Sluice/BurrowMouse, Vector2(1360, 410.5), true)
	elif not canopy_home and ginger.position.distance_to($Sluice/CanopyMouse.position) < 30.0:
		if flow != Flow.VENT:
			_show_message("The mouse on the ledge needs light. Turn the wheel again.")
			return
		_guide_mouse($Sluice/CanopyMouse, Vector2(1374, 410.5), false)

func _turn_wheel() -> void:
	if flow == Flow.VENT:
		return
	flow = Flow.DRAIN if flow == Flow.STILL else Flow.VENT
	var wheel: Sprite2D = $Sluice/Wheel
	var pool: Polygon2D = $Sluice/Pool
	var drained := flow != Flow.STILL
	var motion := create_tween().set_parallel()
	motion.tween_property(wheel, "rotation", wheel.rotation + TAU / 3, 0.32)
	motion.tween_property(pool, "scale:y", 0.0, 0.45)
	# The burrow inlet is the second stretch of runoff in every route.
	var inlet := $Platforming.get_node_or_null("Runoff1") as Area2D
	if inlet == null:
		inlet = $Platforming.get_node("ShallowPool1") as Area2D
	inlet.hide()
	inlet.set_deferred("monitoring", false)
	$Sluice/BurrowMouse.visible = drained or burrow_home
	$Sluice/Lantern.modulate = Color("#fff3ad") if flow == Flow.VENT else Color("#5e6579")
	match flow:
		Flow.DRAIN:
			_show_message("The water is gone. Find the mouse in the hole.")
		Flow.VENT:
			_show_message("The lamp is lit. Find the mouse on the tree ledge.")
		Flow.STILL:
			_show_message("The water has stopped.")

func _guide_mouse(mouse: Sprite2D, destination: Vector2, from_burrow: bool) -> void:
	await present_reaction("The burrow is dry! Ginger calls the mouse over to the frayed rope." if from_burrow else "The lantern shows the way down! The ledge mouse can reach the rope.", mouse)
	await ReactionJuice.startle(self, mouse, 6.0)
	if not from_burrow:
		await ReactionJuice.swoop(self, mouse, Vector2(1320, 316), 0.35, -14.0)
		await ReactionJuice.fall(self, mouse, Vector2(1320, 410.5), 0.0, 0.35, 0.4)
	await ReactionJuice.scurry(self, mouse, destination, 0.8, 5.0)
	if from_burrow:
		burrow_home = true
	else:
		canopy_home = true
	if burrow_home and canopy_home:
		_show_message("Both mice are ready. Bring Ginger to the rope and signal them to chew.", 6.0)
	else:
		await _take_up_slack(mouse)
		_show_message("One mouse can hold the rope steady. Its partner can chew through it.")
	reaction_caption = ""
	reaction_focus = null

func _can_signal_mice() -> bool:
	return burrow_home and canopy_home and ginger.position.distance_to($Sluice/CanopyMouse.position) <= 42.0

func _take_up_slack(mouse: Sprite2D) -> void:
	var rope: Line2D = $Sluice/Rope
	var weight: Sprite2D = $Sluice/Counterweight
	ButterflySignal.travel(mouse, weight, 0.6)
	await create_tween().tween_interval(0.6).finished
	reaction_focus = weight
	var tug := create_tween().set_parallel()
	tug.tween_property(mouse, "position:x", mouse.position.x - 4.0, 0.5)
	tug.tween_property(weight, "position:y", 320.0, 0.5)
	tug.tween_method(func(y: float): rope.set_point_position(3, Vector2(1384, y)), rope.get_point_position(3).y, 311.0, 0.5)
	await tug.finished

func _raise_boardwalk() -> void:
	var weight: Node2D = $Sluice/Counterweight
	var walkway: StaticBody2D = $Sluice/Boardwalk
	# Both mice heave on the rope together... it snaps and the weight drops.
	await present_reaction("One mouse holds the rope steady. Look, the other is chewing through it!", weight)
	for i in 2:
		var tug := reaction_tween().set_parallel()
		for mouse: Sprite2D in [$Sluice/BurrowMouse, $Sluice/CanopyMouse]:
			tug.tween_property(mouse, "position:x", mouse.position.x - 7.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await tug.finished
		var ease_back := reaction_tween().set_parallel()
		for mouse: Sprite2D in [$Sluice/BurrowMouse, $Sluice/CanopyMouse]:
			ease_back.tween_property(mouse, "position:x", mouse.position.x + 3.0, 0.12)
		await ease_back.finished
	StoryFX.shards($Sluice/Rope, Color(0.75, 0.62, 0.4), 6)
	$Sluice/Rope.hide()
	await ReactionJuice.fall(self, weight, Vector2(1384, 404), 0.0, 0.5, 1.8)

	# The boardwalk surges up out of the water.
	await present_reaction("There goes the weight! Its fall hoists the boardwalk out of the water.", walkway)
	StoryFX.dust(self, ReactionJuice.feet(walkway), 10, Color(0.55, 0.75, 0.9, 0.9))
	await ReactionJuice.heave(self, walkway, Vector2(1620, 425.5), 1.0)
	StoryFX.dust(self, ReactionJuice.feet(walkway), 8, Color(0.55, 0.75, 0.9, 0.9))
	walkway.collision_layer = 1
	$Platforming.open_crossing(2)
	await ReactionJuice.reveal(self, walkway)
	boardwalk_open = true
	reaction_caption = ""
	reaction_focus = null

func _process(delta: float) -> void:
	animation_time += delta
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
	var objective := "Read the melody stone by the entrance. Push the log so Ginger can jump to the high mushroom."
	if complete:
		prompt.text = "Next stop: Sky Ruins."
		return
	if not reaction_caption.is_empty():
		prompt.text = "Raise the wooden bridge." if bridge_open else "Lower the bridge across the swamp."
		return
	if boardwalk_open:
		objective = "Jump across the floating platforms to the boardwalk and follow the arrow."
	elif bridge_open and active.position.x < 820.0:
		objective = "Follow the floating platforms to the far bank."
	elif bridge_open and burrow_home and canopy_home:
		objective = "Bring Ginger to the two mice at the hanging rock and signal them to chew the rope."
	elif bridge_open:
		if flow == Flow.STILL:
			objective = "The boardwalk is underwater. Turn the wheel as the human to drain the mouse burrow."
		elif not burrow_home:
			objective = "The burrow is dry. Have Ginger call the mouse to the rope."
		elif flow == Flow.DRAIN:
			objective = "Turn the wheel again to light the ledge mouse's way down."
		else:
			objective = "Climb to the lit ledge as Ginger and call the second mouse."
	elif notes == melody.size():
		objective = "Call the mouse as Ginger." if button_pressed else "Press the orange button to unlock the mouse passage."
	if $Platforming.feedback_time > 0.0:
		objective = "Jump between the logs to keep clear of the water and spikes."
	if message_seconds > 0.0 and message == clue:
		prompt.text = clue
		return
	if message_seconds > 0.0 and $Platforming.feedback_time <= 0.0:
		objective = message
	prompt.text = campaign_objective(active, objective) if not complete and reaction_caption.is_empty() else objective

func puzzle_interaction_prompt() -> Dictionary:
	if _at_button():
		return {"target": $Crossing/Pedal, "label": "Press button"}
	if _near_melody_stone():
		return {"target": $MelodyStone, "label": "Read melody"}
	if bridge_open and active.position.x >= 820.0 and not boardwalk_open:
		if active == human and flow != Flow.VENT and active.position.distance_to($Sluice/Wheel.position) < 36.0:
			return {"target": $Sluice/Wheel, "label": "Drain burrow" if flow == Flow.STILL else "Light ledge"}
		if active == ginger:
			if _can_signal_mice():
				return {"target": $Sluice/CanopyMouse, "label": "Chew rope"}
			if not burrow_home and flow != Flow.STILL and ginger.position.distance_to($Sluice/BurrowMouse.position) < 30.0:
				return {"target": $Sluice/BurrowMouse, "label": "Guide"}
			if not canopy_home and flow == Flow.VENT and ginger.position.distance_to($Sluice/CanopyMouse.position) < 30.0:
				return {"target": $Sluice/CanopyMouse, "label": "Guide"}
		return {}
	if active == ginger and not bridge_open:
		if ginger.position.distance_to($Crossing/Mouse.position) <= 29.0:
			return {"target": $Crossing/Mouse, "label": "Hear next note" if notes < melody.size() else "Call mouse"}
		if notes < melody.size():
			for mushroom: Sprite2D in $Mushrooms.get_children():
				if ginger.position.distance_to(mushroom.position) <= 28.0:
					return {"target": mushroom, "label": "Play %s" % mushroom.name}
	return {}
