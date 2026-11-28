extends "res://scripts/campaign_level.gd"
## EXPERIMENT: Level 1 rebuilt around chain reactions you set up yourself,
## and choices whose effects carry into Level 2 (good or bad).
##
## House (left island):
##   Seesaw chain: the human pushes the crate onto the seesaw, then Ginger
##   nudges the pot off the high shelf. The pot slams the seesaw, the crate is
##   flung into the tall shelf, and the shelf topples across the water.
##   Set it up wrong and the chain fizzles, then time rewinds so you can retry.
##   Mouse: the human can share crumbs (the swamp mice help in Level 2) or
##   Ginger can pounce (they hide).
## Garden (middle island):
##   Pot chain: Ginger nudges a pot by the sleeping dog. The dog breaks the
##   fence, the logs roll into a bridge and knock the gate lever.
##   Pet the dog first and it calmly helps, then follows you into Level 2.
##   Leave it asleep and it panics: after the fence it bolts back across the
##   garden. If the crate isn't shielding the rain barrel, the dog knocks it
##   over and the flood reaches the swamp: Level 2 becomes Flash Flood.

@onready var human: CampaignActor = $Characters/Human
@onready var ginger: CampaignActor = $Characters/Ginger
@onready var active: CampaignActor = human
@onready var prompt: Label = $HUD/Card/Rows/Objective
@onready var tall_shelf: StaticBody2D = $CheeseChain/CollapsingShelf
@onready var log_bridge: StaticBody2D = $PotChain/LogBridge
@onready var house_crate: CharacterBody2D = $Crates/FirstCrate
@onready var garden_crate: CharacterBody2D = $Crates/SecondCrate
@onready var mouse: Sprite2D = $CheeseChain/Mouse
@onready var dog: Sprite2D = $PotChain/Dog
@onready var garden_pot: Sprite2D = $PotChain/Flowerpot

const SEESAW_PIVOT := Vector2(402, 414)
const SEESAW_HALF := 40.0
const SEESAW_REST := 0.12        # right end resting down
const CRATE_ON_SEESAW_X := 438.0
const BARREL_GUARD := Vector2(690, 745)  # crate x range that shields the barrel

var complete := false
var reaction_caption := ""
var reaction_focus: Node2D

var seesaw: Node2D
var house_pot: Sprite2D
var barrel: Node2D
var flood_water: Polygon2D
var chain_a_done := false
var chain_b_done := false
var mouse_choice := ""   # "", "shared", "pounced"
var dog_petted := false
var flooded := false
var attempts := 0
var ambient_time := 0.0


func _ready() -> void:
	# Clear out the old puzzle so this experiment starts from the same terrain.
	for path in ["StoryChoices", "CheeseChain/Cheese", "CheeseChain/Owl", "CheeseChain/ShelfBrace",
			"PuzzleStations", "Wayfinding", "Platforming/Spikes1", "Platforming/Spikes3",
			"Encounter/Patrol1", "Encounter/RuinsGuard1"]:
		if has_node(path):
			get_node(path).free()
	StoryState.reset_all()
	StoryState.begin_level("level_1x")
	setup_campaign()
	silent_reactions = true
	set("level_goal", "Get Ginger and the human across the water to the exit.")  # only used if the hint system is in campaign_level.gd
	$HUD/Card/Rows/Header/Title.text = "Chapter 1: Trouble at Home"
	get_viewport().size_changed.connect(_resize_hud)
	_resize_hud()

	tall_shelf.rotation = PI / 2.0
	tall_shelf.position = Vector2(495, 335)
	tall_shelf.collision_layer = 0
	log_bridge.hide()
	log_bridge.collision_layer = 0
	mouse.position = Vector2(30, 411.75)
	mouse.show()
	_build_seesaw()
	_build_house_pot()
	_build_barrel()


# --- Building the new pieces -------------------------------------------------

func _build_seesaw() -> void:
	seesaw = Node2D.new()
	seesaw.name = "Seesaw"
	seesaw.position = SEESAW_PIVOT
	add_child(seesaw)
	var pivot := Polygon2D.new()
	pivot.polygon = PackedVector2Array([Vector2(-7, 4), Vector2(7, 4), Vector2(0, -6)])
	pivot.color = Color("#6d6470")
	pivot.position = Vector2(0, 0)
	seesaw.add_child(pivot)
	var plank := Polygon2D.new()
	plank.name = "Plank"
	plank.polygon = PackedVector2Array([Vector2(-SEESAW_HALF, -9), Vector2(SEESAW_HALF, -9), Vector2(SEESAW_HALF, -5), Vector2(-SEESAW_HALF, -5)])
	plank.color = Color("#b07a4f")
	plank.position = Vector2(0, 0)
	seesaw.add_child(plank)
	plank.rotation = SEESAW_REST


func _seesaw_plank() -> Polygon2D:
	return seesaw.get_node("Plank") as Polygon2D


func _build_house_pot() -> void:
	house_pot = Sprite2D.new()
	house_pot.name = "HousePot"
	house_pot.texture = garden_pot.texture
	house_pot.scale = garden_pot.scale
	house_pot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	house_pot.position = Vector2(368, 259)
	house_pot.z_index = 1
	add_child(house_pot)


func _build_barrel() -> void:
	barrel = Node2D.new()
	barrel.name = "RainBarrel"
	barrel.position = Vector2(668, 418)
	add_child(barrel)
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([Vector2(-11, 0), Vector2(-13, -15), Vector2(-11, -30), Vector2(11, -30), Vector2(13, -15), Vector2(11, 0)])
	body.color = Color("#7a5236")
	barrel.add_child(body)
	for y in [-7.0, -23.0]:
		var band := Polygon2D.new()
		band.polygon = PackedVector2Array([Vector2(-13, y - 1.5), Vector2(13, y - 1.5), Vector2(13, y + 1.5), Vector2(-13, y + 1.5)])
		band.color = Color("#3d3a40")
		barrel.add_child(band)
	var water := Polygon2D.new()
	water.polygon = PackedVector2Array([Vector2(-10, -31), Vector2(10, -31), Vector2(10, -28), Vector2(-10, -28)])
	water.color = Color("#6fb7d6")
	barrel.add_child(water)
	flood_water = Polygon2D.new()
	flood_water.polygon = PackedVector2Array([Vector2(500, 458), Vector2(640, 458), Vector2(640, 470), Vector2(500, 470)])
	flood_water.color = Color(0.45, 0.72, 0.86, 0.0)
	flood_water.z_index = 3
	add_child(flood_water)


# --- Frame update --------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var can_move := not complete and reaction_caption.is_empty() and not restarting_after_death
	human.is_active = active == human and can_move
	ginger.is_active = active == ginger and can_move
	var push := Vector2(human.movement_axis() * human.move_speed * delta, 0.0) if can_move else Vector2.ZERO
	if active == human and not push.is_zero_approx():
		var bump := human.move_and_collide(push, true)
		if bump and bump.get_collider() in [house_crate, garden_crate]:
			var crate := bump.get_collider() as CharacterBody2D
			var limits := Vector2(60, 455) if crate == house_crate else Vector2(684, 1030)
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

	if can_move and chain_b_done and $Exit.overlaps_body(active):
		complete = true
		_leave_level()
	sync_campaign_state([chain_a_done, chain_b_done, mouse_choice, dog_petted, flooded])
	if not restarting_after_death:
		_update_prompt()


func _process(delta: float) -> void:
	ambient_time += delta
	for mote: Polygon2D in $Ambient.get_children():
		var phase := ambient_time + mote.position.x * 0.31
		mote.offset = Vector2(sin(phase * 0.63) * 9.0, cos(phase * 0.87) * 7.0)
		mote.modulate.a = 0.25 + 0.55 * (0.5 + 0.5 * sin(phase * 1.8))
	# Little signs of life: the mouse nibbles, the dog breathes in its sleep.
	if mouse_choice == "" and mouse.visible:
		mouse.offset.y = -absf(sin(ambient_time * 6.0)) * 1.5
	if not chain_b_done and reaction_caption.is_empty():
		dog.scale.y = 1.0625 * (1.0 + 0.04 * sin(ambient_time * (5.0 if dog_petted else 2.0)))


# --- Input and prompts ---------------------------------------------------------

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or complete:
		return
	if reaction_caption.is_empty() and event.is_action_pressed("interact") and active.get_interaction_target() != null:
		active.interact()
		return
	if reaction_caption.is_empty() and event.is_action_pressed("interact") and near_supply(active):
		$Supply.interact(active)
		return
	if not reaction_caption.is_empty() and not event.is_action_pressed("restart"):
		return
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif event.is_action_pressed("switch_character"):
		active = ginger if active == human else human
	elif event.is_action_pressed("interact"):
		var t := _story_target()
		if not t.is_empty():
			StoryState.last_actor = &"human" if active == human else &"ginger"
			call(t.action)


func _near(actor: Node2D, thing: Node2D, reach: float = 32.0) -> bool:
	return actor.global_position.distance_to(thing.global_position) < reach


## What the active character can do right now (label + method to call).
func _story_target() -> Dictionary:
	if not reaction_caption.is_empty():
		return {}
	var is_human := active == human
	if mouse_choice == "" and mouse.visible and _near(active, mouse, 30.0):
		return {"node": mouse, "label": "Share crumbs" if is_human else "Pounce", "action": "_mouse_choice"}
	if not chain_a_done and not is_human and _near(active, house_pot, 30.0):
		return {"node": house_pot, "label": "Nudge pot", "action": "_seesaw_chain"}
	if chain_a_done and not chain_b_done and is_human and not dog_petted and _near(active, dog, 34.0):
		return {"node": dog, "label": "Pet", "action": "_pet_dog"}
	if chain_a_done and not chain_b_done and not is_human and _near(active, garden_pot, 30.0):
		return {"node": garden_pot, "label": "Nudge pot", "action": "_garden_chain"}
	return {}


func puzzle_interaction_prompt() -> Dictionary:
	var t := _story_target()
	return {} if t.is_empty() else {"target": t.node, "label": t.label}


func _update_prompt() -> void:
	refresh_controls()
	var character: Label = $HUD/Card/Rows/Header/Character
	character.text = str(active.name)
	character.modulate = Color("#ffc890") if active == ginger else Color.WHITE
	if complete:
		prompt.text = "Next stop: Deepwood Swamp."
		return
	if not reaction_caption.is_empty():
		prompt.text = ""
		return
	var objective := "Push the crate onto the seesaw. Then Ginger can nudge the pot off the high shelf."
	if chain_b_done:
		objective = "Cross the logs and go through the gate."
	elif chain_a_done:
		objective = "Ginger can nudge the pot above the sleeping dog. Pet the dog first so it stays calm, or shield the rain barrel with the crate."
	if $Platforming.feedback_time > 0.0:
		objective = "Watch the spikes."
	prompt.text = campaign_objective(active, objective)


# --- Butterfly choices -----------------------------------------------------------

func _mouse_choice() -> void:
	ButterflySignal.spawn(mouse)
	if active == human:
		mouse_choice = "shared"
		StoryState.set_choice("x_mouse", "mice_help", 1.0, "You shared your crumbs with a hungry mouse, so the swamp mice came to help you.")
		StoryFX.hearts(mouse)
		ReactionJuice.startle(self, mouse, 6.0)
	else:
		mouse_choice = "pounced"
		StoryState.set_choice("x_mouse", "happy_ending", -0.1, "Ginger pounced on the mouse, so the swamp mice hid from you.")
		ReactionJuice.startle(self, mouse, 10.0)
		var t := create_tween()
		t.tween_interval(0.25)
		t.tween_property(mouse, "position:x", mouse.position.x - 60.0, 0.4)
		t.parallel().tween_property(mouse, "modulate:a", 0.0, 0.4)
		t.tween_callback(mouse.hide)
	mouse.offset.y = 0.0


func _pet_dog() -> void:
	dog_petted = true
	StoryFX.hearts(dog)
	ButterflySignal.spawn(dog)
	ReactionJuice.squash(self, dog, 0.12)


# --- Chain A: the seesaw ---------------------------------------------------------

func _crate_on_seesaw() -> bool:
	return absf(house_crate.position.x - CRATE_ON_SEESAW_X) <= 10.0 and absf(house_crate.position.y - 402.0) < 4.0


func _seesaw_chain() -> void:
	attempts += 1
	var pot_home := house_pot.position
	var loaded := _crate_on_seesaw()
	var left_end := SEESAW_PIVOT + Vector2(-SEESAW_HALF + 4, -14)

	await present_reaction("The pot teeters...", house_pot)
	await ReactionJuice.wobble(self, house_pot, 0.25)
	await ReactionJuice.fall(self, house_pot, left_end, 1.0, 0.5, 0.8)
	# Slam! The far end of the seesaw kicks up.
	var slam := reaction_tween()
	slam.tween_property(_seesaw_plank(), "rotation", -0.3, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	StoryFX.shards(house_pot, Color(0.78, 0.42, 0.25), 8)
	house_pot.hide()
	ReactionJuice.hitstop(self, 0.07)
	StoryFX.shake(self, 2.5, 0.2)

	if not loaded:
		await slam.finished
		await present_reaction("Nothing on the other end... the seesaw just flaps.", seesaw)
		await create_tween().tween_interval(0.6).finished
		await _time_rewind([[house_pot, pot_home, 0.0]])
		house_pot.show()
		_seesaw_plank().rotation = SEESAW_REST
		_end_reaction()
		return

	# The crate is flung into the tall shelf.
	house_crate.collision_layer = 0
	house_crate.collision_mask = 0
	var from := house_crate.position
	var hit := Vector2(484, 290)
	var fly := reaction_tween()
	reaction_focus = house_crate
	fly.tween_method(func(t: float) -> void:
		house_crate.position = from.bezier_interpolate(from + Vector2(-10, -120), hit + Vector2(-40, -60), hit, t)
		house_crate.rotation = t * 2.5
	, 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await fly.finished
	ReactionJuice.impact(self, tall_shelf, 1.6)
	StoryFX.shards(tall_shelf, Color(0.7, 0.55, 0.35), 6)
	# The crate drops into the water with a splash.
	var drop := reaction_tween().set_parallel()
	drop.tween_property(house_crate, "position", Vector2(530, 470), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_property(house_crate, "rotation", 4.0, 0.5)
	await present_reaction("The shelf is going over!", tall_shelf)
	await ReactionJuice.wobble(self, tall_shelf, 0.05, 2)
	await ReactionJuice.fall(self, tall_shelf, Vector2(570, 424), 0.0, 0.7, 1.8)
	StoryFX.dust(self, Vector2(530, 455), 10, Color(0.55, 0.75, 0.9, 0.9))
	house_crate.hide()
	tall_shelf.collision_layer = 1
	_seesaw_plank().rotation = -0.3
	await ReactionJuice.reveal(self, tall_shelf)
	chain_a_done = true
	_end_reaction()


## The chain failed: time visibly rewinds, putting the pieces back.
func _time_rewind(pieces: Array) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 45
	add_child(layer)
	var tint := ColorRect.new()
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.4, 0.85, 1.0, 0.0)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tint)
	var t := create_tween()
	t.tween_property(tint, "color:a", 0.28, 0.15)
	t.set_parallel()
	for p in pieces:
		var node: Node2D = p[0]
		node.show()
		node.modulate = Color(0.6, 0.95, 1.0)
		t.tween_property(node, "position", p[1], 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(node, "rotation", p[2], 0.6)
	t.tween_property(_seesaw_plank(), "rotation", SEESAW_REST, 0.6)
	t.chain().tween_property(tint, "color:a", 0.0, 0.25)
	await t.finished
	for p in pieces:
		(p[0] as Node2D).modulate = Color.WHITE
	layer.queue_free()


# --- Chain B: the garden ----------------------------------------------------------

func _barrel_guarded() -> bool:
	return garden_crate.position.x >= BARREL_GUARD.x and garden_crate.position.x <= BARREL_GUARD.y


func _garden_chain() -> void:
	var fence: StaticBody2D = $PotChain/Fence
	var logs: Sprite2D = $PotChain/Logs
	var lever: Sprite2D = $PotChain/GateLever
	var gate: StaticBody2D = $PotChain/ExitGate

	await present_reaction("The pot tips toward the sleeping dog...", garden_pot)
	await ReactionJuice.wobble(self, garden_pot, 0.2)
	await ReactionJuice.fall(self, garden_pot, Vector2(1012, 405), 1.2, 0.5, 1.0)
	StoryFX.shards(garden_pot, Color(0.78, 0.42, 0.25), 8)
	garden_pot.hide()

	if dog_petted:
		# A friendly dog wakes up calm and gives the fence a shove for you.
		await present_reaction("The dog wakes up, wagging.", dog)
		await StoryFX.hop(dog, 6.0, 2).finished
		await ReactionJuice.scurry(self, dog, Vector2(1055, 404.1875), 0.6, 3.0)
		await ReactionJuice.wobble(self, fence, 0.1, 2)
	else:
		# A startled dog bolts straight through the fence.
		await present_reaction("The dog jolts awake!", dog)
		await ReactionJuice.startle(self, dog, 16.0)
		await ReactionJuice.swoop(self, dog, Vector2(1060, 400), 0.35, -20.0)
		ReactionJuice.impact(self, dog, 1.2)

	fence.collision_layer = 0
	await ReactionJuice.fall(self, fence, Vector2(1083, 413), -1.4, 0.5, 1.2)
	var drop := reaction_tween()
	drop.tween_property(logs, "position", Vector2(1080, 395), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await drop.finished
	await present_reaction("Here come the logs!", logs)
	await ReactionJuice.roll(self, logs, Vector2(1158, 422), TAU, 0.75)
	ReactionJuice.impact(self, logs, 1.4)
	var flip := reaction_tween()
	flip.tween_property(lever, "rotation", 1.1, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await flip.finished
	await ReactionJuice.roll(self, logs, log_bridge.position, 0.5, 0.35)
	logs.hide()
	log_bridge.show()
	log_bridge.collision_layer = 1
	await present_reaction("The gate!", gate)
	reaction_focus = lever
	await ReactionJuice.heave(self, gate, gate.position + Vector2(0, -140), 0.7)
	gate.collision_layer = 0

	if dog_petted:
		StoryState.set_choice("x_dog", "dog_follows", 1.0, "You made friends with the dog, so it followed you and held the pedal.")
		ReactionJuice.scurry(self, dog, Vector2(1100, 404.1875), 0.6, 3.0)
		StoryFX.hearts(dog)
	else:
		await _panicked_dog_runs_back()

	await ReactionJuice.reveal(self, log_bridge)
	chain_b_done = true
	_end_reaction()


func _panicked_dog_runs_back() -> void:
	await present_reaction("The dog bolts back across the garden!", dog)
	ReactionJuice.face(dog, -1.0)
	if _barrel_guarded():
		await ReactionJuice.scurry(self, dog, Vector2(garden_crate.position.x + 30.0, 404.1875), 0.7, 5.0)
		ReactionJuice.impact(self, garden_crate, 1.0)
		var shove := reaction_tween()
		shove.tween_property(garden_crate, "position:x", garden_crate.position.x - 5.0, 0.1)
		StoryState.set_choice("x_barrel", "happy_ending", 0.05, "You shielded the rain barrel with a crate, so the swamp stayed calm.")
		await ReactionJuice.startle(self, dog, 10.0)
	else:
		await ReactionJuice.scurry(self, dog, Vector2(690, 404.1875), 0.8, 5.0)
		await present_reaction("Not the rain barrel!", barrel)
		ReactionJuice.impact(self, barrel, 1.4)
		await ReactionJuice.fall(self, barrel, barrel.position + Vector2(-26, -6), -1.5, 0.45, 1.2)
		# Water gushes out over the edge and down toward the swamp.
		for i in 4:
			StoryFX.dust(self, barrel.global_position + Vector2(-16, -4), 8, Color(0.45, 0.72, 0.86, 0.95))
			await create_tween().tween_interval(0.12).finished
		var rise := reaction_tween()
		rise.tween_property(flood_water, "color:a", 0.85, 0.6)
		await rise.finished
		flooded = true
		StoryState.set_choice("x_barrel", "flood", 1.0, "The dog knocked over the rain barrel, and the flood ran all the way to the swamp.")
	# The dog runs off, never to be seen again.
	var off := reaction_tween().set_parallel()
	ReactionJuice.face(dog, 1.0)
	off.tween_property(dog, "position:x", 1460.0, 1.4)
	off.tween_property(dog, "modulate:a", 0.0, 1.4)
	await off.finished
	dog.hide()


# --- Leaving -----------------------------------------------------------------------

func _leave_level() -> void:
	var next := "res://scenes/level_2_flash_flood.tscn" if StoryState.happens("flood") else "res://scenes/level_2.tscn"
	await create_tween().tween_interval(1.6).finished
	continue_campaign(next)


func _end_reaction() -> void:
	reaction_caption = ""
	reaction_focus = null


func _resize_hud() -> void:
	$HUD/Card.offset_right = minf(465.0, get_viewport_rect().size.x - 14.0)
