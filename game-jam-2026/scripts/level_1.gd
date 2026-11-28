extends "res://scripts/campaign_level.gd"

@onready var human: CampaignActor = $Characters/Human
@onready var ginger: CampaignActor = $Characters/Ginger
@onready var active: CampaignActor = human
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

var garden_post := Polygon2D.new()
var ambient_time := 0.0

const RoofTrail = preload("res://scripts/chain_route.gd")
const StoryOwl = preload("res://scripts/story_owl.gd")

func _restore_roof_scene_nodes() -> void:
	if not has_node("SideTrail"):
		var trail := RoofTrail.new()
		trail.name = "SideTrail"
		trail.position = Vector2(859, 418)
		trail.steps = PackedVector2Array([
			Vector2(38, -24), Vector2(92, -45), Vector2(146, -66),
			Vector2(202, -88), Vector2(259, -105), Vector2(318, -105),
			Vector2(374, -93), Vector2(431, -104), Vector2(491, -99)
		])
		trail.collision_layer = 4
		trail.collision_mask = 0
		trail.monitoring = false
		trail.add_to_group("interactable")
		add_child(trail)

	var perch_sprite := $CheeseChain/Owl as Sprite2D
	if not perch_sprite is StoryOwl:
		var owl := StoryOwl.new()
		owl.position = perch_sprite.position
		perch_sprite.replace_by(owl)
		owl.name = "Owl"
		perch_sprite.queue_free()

func _ready() -> void:
	_restore_roof_scene_nodes()
	setup_campaign()
	silent_reactions = true  # show, don't tell
	$HUD/Card/Rows/Header/Title.text = "Chapter 1: Trouble at Home"
	get_viewport().size_changed.connect(_resize_hud)
	_resize_hud()
	$CheeseChain/Mouse.hide()
	$CheeseChain/Owl.hide()
	# Place the owl's landing post on the garden bank.
	garden_post.name = "GardenLandingPost"
	garden_post.position = Vector2(674, 345)
	garden_post.color = Color("#88654f")
	garden_post.z_index = -1
	garden_post.polygon = PackedVector2Array([
		Vector2(-14,0), Vector2(13,0), Vector2(13,4), Vector2(4,6),
		Vector2(4,73), Vector2(-3,73), Vector2(-3,17), Vector2(-14,6)
	])
	$CheeseChain.add_child(garden_post)
	shelf.rotation = PI / 2.0
	shelf.position = Vector2(495, 335)
	# The shelf and logs must finish moving before supporting a player.
	shelf.collision_layer = 0
	log_bridge.hide()
	log_bridge.collision_layer = 0

func _physics_process(delta: float) -> void:
	var can_move := not complete and reaction_caption.is_empty() and not restarting_after_death
	human.is_active = active == human and can_move
	ginger.is_active = active == ginger and can_move
	var push := Vector2(human.movement_axis() * human.move_speed * delta, 0.0) if can_move else Vector2.ZERO
	if active == human and not push.is_zero_approx():
		var bump := human.move_and_collide(push, true)
		if bump and bump.get_collider() in $Crates.get_children():
			var crate := bump.get_collider() as CharacterBody2D
			# Leave enough room to recover either crate at the edge of its floor.
			var limits := Vector2(108, 448) if crate == $Crates/FirstCrate else Vector2(691, 1030)
			if crate.position.x + push.x >= limits.x and crate.position.x + push.x <= limits.y:
				crate.move_and_collide(push * 0.75)

	for actor: CampaignActor in [human, ginger]:
		actor.advance_movement(delta)
		if actor.position.y > 560:
			get_tree().reload_current_scene()
			return

	var camera: Camera2D = $Camera2D
	var half_width := get_viewport_rect().size.x / (camera.zoom.x * 2.0)
	var focus := reaction_focus if is_instance_valid(reaction_focus) else active
	camera.position.x = clampf(focus.global_position.x, minf(half_width, 720.0), maxf(1440.0 - half_width, 720.0))
	camera.position.y = lerpf(camera.position.y, focus.global_position.y - 50.0, 1.0 - exp(-12.0 * delta))

	if can_move and cheese_finished and active.is_on_floor() and not $SideTrail.started:
		for i in active.get_slide_collision_count():
			if active.get_slide_collision(i).get_collider() == shelf:
				$SideTrail.open_roof_trail(shelf)
				break
	if can_move and ((pot_finished and $Exit.overlaps_body(active)) or $SideTrail.at_exit(active)):
		complete = true
		_choose_swamp()
	_update_stations()
	sync_campaign_state([cheese_started, cheese_finished, garden_latch_open, pot_started, pot_finished])
	if not restarting_after_death:
		_update_prompt()

func _choose_swamp() -> void:
	var choice := preload("res://scripts/spillway_choice.gd").new()
	var layer := CanvasLayer.new()
	layer.layer = 20
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	layer.add_child(choice)
	get_tree().paused = true
	var next_scene: String = await choice.decided
	get_tree().paused = false
	continue_campaign(next_scene)

func _process(delta: float) -> void:
	ambient_time += delta
	for mote: Polygon2D in $Ambient.get_children():
		var phase := ambient_time + mote.position.x * 0.31
		mote.offset = Vector2(sin(phase * 0.63) * 9.0, cos(phase * 0.87) * 7.0)
		mote.modulate.a = 0.25 + 0.55 * (0.5 + 0.5 * sin(phase * 1.8))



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
	if not reaction_caption.is_empty() and not event.is_action_pressed("restart"):
		return
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif event.is_action_pressed("switch_character"):
		if not complete:
			active = ginger if active == human else human
	elif event.is_action_pressed("interact"):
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
	var owl := $CheeseChain/Owl as StoryOwl
	var brace: Node2D = $CheeseChain/ShelfBrace

	# Ginger nudges the cheese: it teeters, then drops.
	await present_reaction("Ginger! That cheese was my lunch!", cheese)
	await ReactionJuice.wobble(self, cheese, 0.25)
	await ReactionJuice.fall(self, cheese, Vector2(451, 410), 1.4, 0.5, 0.5)

	# A mouse darts out and grabs it.
	await present_reaction("Well, it's the mouse's lunch now.", mouse)
	mouse.position = Vector2(400, 411.75)
	mouse.show()
	await ReactionJuice.scurry(self, mouse, Vector2(451, 411.75), 0.5)
	cheese.reparent(mouse, true)
	await ReactionJuice.startle(self, mouse, 6.0)

	# Hold on the mouse so the audience sees the owl enter the shot.
	await present_reaction("The mouse is out in the open. Look over the garden wall!", mouse)
	owl.enter_from_offscreen(mouse.global_position.y - 116.0, true)
	var contact := brace.position + Vector2(5,-10)
	var entrance := owl.position
	var dive := reaction_tween().set_parallel()
	dive.tween_property(mouse, "position", Vector2(492, 398), 0.95)
	dive.tween_method(func(t: float) -> void:
		owl.position = entrance.bezier_interpolate(entrance + Vector2(-60,-10), contact + Vector2(60,-62), contact, t)
	, 0.0, 1.0, 1.2)
	await dive.finished

	owl.flip_h = false
	# Start the fall on contact, then let the owl glide ahead of the falling shelf.
	var impact := reaction_tween().set_parallel()
	impact.tween_property(owl, "position", Vector2(554, 321), 0.8)
	impact.tween_property(mouse, "position", Vector2(455, 411.75), 0.55)
	impact.tween_property(brace, "position", Vector2(518, 412), 0.45)
	impact.tween_property(brace, "rotation", 1.4, 0.45)
	await present_reaction("Its wing clipped the brace! The shelf is tipping!", brace)

	var landing := garden_post.position + Vector2(0,-15)
	var approach := owl.position
	var settle := reaction_tween().set_parallel()
	settle.tween_method(func(t: float) -> void:
		owl.position = approach.bezier_interpolate(approach + Vector2(40,-53), landing + Vector2(-18,-38), landing, t)
	, 0.0, 1.0, 1.25)
	settle.tween_property(shelf, "position", Vector2(570, 424), 1.05)
	settle.tween_property(shelf, "rotation", 0.0, 1.05)
	reaction_focus = owl
	await settle.finished
	owl.set_flying(false)
	owl.flip_h = true
	shelf.collision_layer = 1
	await present_reaction("The owl landed on the garden post. The fallen shelf is steady. We can cross into the garden.", owl)
	reaction_focus = garden_post
	var departure := reaction_tween()
	owl.flip_h = false
	owl.set_flying(true)
	var escape := owl.global_position + Vector2(get_viewport_rect().size.x / $Camera2D.zoom.x, -156)
	departure.tween_property(owl, "global_position", escape, 0.65)
	await departure.finished
	owl.hide()
	owl.set_flying(false)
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

	# The pot topples and smashes right by the sleeping dog.
	await present_reaction("Oh no, Ginger pushed the flowerpot! Right next to the sleeping dog!", flowerpot)
	await ReactionJuice.wobble(self, flowerpot, 0.2)
	await ReactionJuice.fall(self, flowerpot, Vector2(1032, 405), 1.2, 0.55, 1.0)
	StoryFX.shards(flowerpot, Color(0.78, 0.42, 0.25), 8)

	# The dog jolts awake and bolts, crashing into the fence.
	await present_reaction("He's awake! Watch out for the fence!", dog)
	await ReactionJuice.startle(self, dog, 14.0)
	await ReactionJuice.swoop(self, dog, Vector2(1007, 374), 0.25, -18.0)
	await ReactionJuice.swoop(self, dog, Vector2(1070, 404.1875), 0.4, -26.0)
	ReactionJuice.impact(self, dog, 1.0)

	# The fence goes over and the logs it held come rolling out.
	await present_reaction("That fence was holding the logs back. Here they come!", fence)
	fence.collision_layer = 0
	await ReactionJuice.fall(self, fence, Vector2(1083, 413), -1.4, 0.5, 1.2)
	var drop := reaction_tween()
	drop.tween_property(logs, "position", Vector2(1080, 395), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await drop.finished
	await ReactionJuice.roll(self, logs, Vector2(1158, 422), TAU, 0.75)
	ReactionJuice.impact(self, logs, 1.4)

	# A log knocks the lever: clunk.
	await present_reaction("Did you hear that clunk? A log hit the gate lever!", lever)
	var flip := reaction_tween()
	flip.tween_property(lever, "rotation", 1.1, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await flip.finished
	StoryFX.shake(self, 1.5, 0.12)

	# The gate grinds open and the logs settle into a bridge.
	await present_reaction("The gate's open! And those logs look just wide enough to cross.", gate)
	await ReactionJuice.roll(self, logs, log_bridge.position, 0.5, 0.35)
	logs.hide()
	log_bridge.show()
	ReactionJuice.squash(self, log_bridge, 0.2)
	log_bridge.collision_layer = 1
	await ReactionJuice.heave(self, gate, gate.position + Vector2(0, -140), 0.7)
	gate.collision_layer = 0
	await ReactionJuice.reveal(self, log_bridge)
	pot_finished = true
	_end_reaction()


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
	if complete:
		prompt.text = "Next stop: Deepwood Swamp."
		return
	if not reaction_caption.is_empty():
		prompt.text = "Open the garden gate." if cheese_finished else "Make a bridge from the fallen shelf."
		return
	var objective := "Push the first crate under the shelf. Then park the human on the orange pedal."
	if pot_finished:
		objective = "Cross the log bridge and head through the garden gate."
	elif cheese_finished:
		if not garden_latch_open:
			objective = "Cross the fallen shelf. Push the second crate onto the orange garden plate."
		elif active == ginger and _near($PotChain/Flowerpot):
			objective = "%s Knock down the flowerpot" % settings.key_label(&"interact")
		else:
			objective = "The pot is unlocked. Ginger can reach it from the floating steps."
	elif house_pedal_held:
		objective = "Leave the human on the pedal. Switch to Ginger and climb to the cheese."
		if active == ginger and _near($CheeseChain/Cheese):
			objective = "%s Knock down the cheese" % settings.key_label(&"interact")
	elif active == ginger:
		objective = "The human must stay on the orange pedal to uncover the cheese."
	if $Platforming.feedback_time > 0.0:
		objective = "Watch the spikes. Jump onto the floating platform to cross."
	prompt.text = campaign_objective(active, objective) if not complete and reaction_caption.is_empty() else objective

func puzzle_interaction_prompt() -> Dictionary:
	var story_prompt: Dictionary = $StoryChoices.prompt_for(active)  # Butterfly effect choices
	if not story_prompt.is_empty():
		return story_prompt
	if active == ginger:
		if house_pedal_held and not cheese_started and _near($CheeseChain/Cheese):
			return {"target": $CheeseChain/Cheese, "label": "Drop cheese"}
		if garden_latch_open and not pot_started and _near($PotChain/Flowerpot):
			return {"target": $PotChain/Flowerpot, "label": "Knock over"}
	return {}
