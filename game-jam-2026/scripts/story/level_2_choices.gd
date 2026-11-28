extends Node
## Level 2 also has one choice that changes Level 3: a lost owlet on the east
## bank. The human lifts it back to its branch ("owl_helps": its mother carries
## off a Sky Ruins guard) or Ginger chases it ("owl_angry": an extra guard).
## Makes Level 2 easier or harder depending on the choices made in Level 1.
##   Both choices -> easy, one -> medium, none -> hard (the normal Level 2).
##   "mice_help": the ledge mouse is already at the hanging rock (guide only one).
##   "dog_follows": the dog walks in and holds the orange pedal for you.

## For testing: pretend Level 1 went a certain way (only in this scene's
## Inspector; "From Level 1" uses the real choices).
@export_enum("From Level 1", "Easy (both)", "Medium (mouse only)", "Medium (dog only)", "Hard (none)") var test_choices := 0

const DOG_TEXTURE := preload("res://assets/sprites/level_1/dog.png")

@onready var level: Node2D = get_parent()
var mice_help := false
var dog_follows := false
var dog: Sprite2D
var owlet: Sprite2D
var owlet_choice := ""   # "", "helped" or "chased"
const OWLET_SPOT := Vector2(1045, 407)
const REACH := 34.0


func _ready() -> void:
	StoryState.begin_level("level_2")
	match test_choices:
		1: _pretend(true, true)
		2: _pretend(true, false)
		3: _pretend(false, true)
		4: _pretend(false, false)
	mice_help = StoryState.happens("mice_help")
	dog_follows = StoryState.happens("dog_follows")
	level.ready.connect(_apply, CONNECT_ONE_SHOT)


func _pretend(mice: bool, has_dog: bool) -> void:
	StoryState.clear_choice("l1_mouse")
	StoryState.clear_choice("l1_dog")
	if mice:
		StoryState.set_choice("l1_mouse", "mice_help", 1.0, "(test) You shared your lunch with a mouse.")
	if has_dog:
		StoryState.set_choice("l1_dog", "dog_follows", 1.0, "(test) You made friends with the dog.")
	StoryState._rolled.clear()


func _apply() -> void:
	_make_owlet()
	if mice_help:
		var mouse: Node2D = level.get_node("Sluice/CanopyMouse")
		mouse.position = Vector2(1374, 410.5)
		level.set("canopy_home", true)
	if dog_follows:
		var pedal: Node2D = level.get_node("Crossing/Pedal")
		dog = Sprite2D.new()
		dog.name = "FollowingDog"
		dog.texture = DOG_TEXTURE
		dog.scale = Vector2(1.0625, 1.0625)
		dog.z_index = 1
		dog.position = Vector2(60, 404.1875)
		level.get_node("Crossing").add_child(dog)
		var t := dog.create_tween()
		t.tween_property(dog, "position:x", pedal.position.x, 2.2)
		t.tween_callback(ButterflySignal.spawn.bind(dog))
	if mice_help or dog_follows or StoryState.happens("startled_dog") or StoryState.happens("frightened_mouse") or StoryState.happens("flood"):
		level.set("reaction_caption", "memory")
		_opening.call_deferred()


## True once the dog is sitting on the orange pedal.
func dog_on_pedal() -> bool:
	if dog == null:
		return false
	var pedal: Node2D = level.get_node("Crossing/Pedal")
	return absf(dog.position.x - pedal.position.x) < 2.0


## Swaps the hint text when a helper has done part of the job.
func objective(text: String) -> String:
	if dog_follows and text.contains("Hold the orange pedal with the human. Send Ginger into the mouse passage."):
		return text.replace("Hold the orange pedal with the human. Send Ginger into the mouse passage.", "The dog is holding the orange pedal. Send Ginger into the mouse passage.")
	return text


# --- Butterfly effect: show what Level 1 caused (no text) -------------------

## A short opening shot for each thing Level 1 changed: a sepia "memory"
## bubble of the cause pops above the effect, and a butterfly links them.
func _opening() -> void:
	if not is_inside_tree():
		return
	if level.has_node("Platforming/Runoff0"):
		if StoryState.happens("startled_dog"):
			await _show_spillway(DOG_TEXTURE, false)
		elif StoryState.happens("frightened_mouse"):
			await _show_spillway(preload("res://assets/sprites/level_1/mouse.png"), true)
		elif StoryState.happens("flood"):
			await _memory(level.get_node("Platforming/Runoff0"), _barrel_icon())
	if mice_help:
		var mouse: Sprite2D = level.get_node("Sluice/CanopyMouse")
		var landing := mouse.position
		mouse.position -= Vector2(54, 0)
		await _memory(mouse, _crumbs_icon())
		var scurry := mouse.create_tween()
		scurry.tween_property(mouse, "position", landing, 0.9)
		await scurry.finished
		await level._take_up_slack(mouse)
		await create_tween().tween_interval(0.7).finished
	if dog_follows and is_instance_valid(dog):
		await _memory(dog, _heart_icon(), 2.3)
	level.set("reaction_caption", "")
	level.set("reaction_focus", null)


func _show_spillway(animal_texture: Texture2D, high_water: bool) -> void:
	var pool: Area2D = level.get_node("Platforming/Runoff0")
	level.set("reaction_focus", pool)
	var gate := Sprite2D.new()
	gate.texture = preload("res://assets/sprites/level_1/gate.png")
	gate.position = Vector2(-38, -20)
	gate.z_index = 4
	pool.add_child(gate)
	var animal := Sprite2D.new()
	animal.texture = animal_texture
	animal.position = gate.position + Vector2(-72, 5)
	animal.z_index = 5
	pool.add_child(animal)
	var water := pool.get_node("Water") as Polygon2D
	var foam := pool.get_node("Foam") as Line2D
	water.scale.x = 0.12
	foam.scale.x = 0.12
	var action := pool.create_tween()
	action.tween_interval(0.7)
	action.tween_property(animal, "position:x", gate.position.x, 0.9)
	action.tween_callback(ButterflySignal.travel.bind(animal, gate, 0.6))
	action.tween_interval(0.65)
	action.tween_property(gate, "rotation", 1.55 if high_water else 0.85, 0.45)
	action.tween_property(animal, "position", Vector2(105, -12), 0.72)
	action.parallel().tween_property(water, "scale:x", 1.0, 1.05)
	action.parallel().tween_property(foam, "scale:x", 1.0, 1.05)
	action.tween_interval(1.2)
	action.tween_property(gate, "modulate:a", 0.0, 0.25)
	action.parallel().tween_property(animal, "modulate:a", 0.0, 0.25)
	await action.finished
	gate.queue_free()
	animal.queue_free()


func _memory(effect: Node2D, icon: Node2D, wait: float = 0.0) -> void:
	level.set("reaction_caption", "memory")  # freezes play + letterbox
	level.set("reaction_focus", effect)
	if wait > 0.0:
		await level.get_tree().create_timer(wait).timeout
	var bubble := Node2D.new()
	bubble.name = "MemoryBubble"
	bubble.z_index = 60
	bubble.position = effect.global_position + Vector2(0, -62)
	var ring := Polygon2D.new()
	var back := Polygon2D.new()
	var pts := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(Vector2(cos(a), sin(a)) * 22.0)
		inner.append(Vector2(cos(a), sin(a)) * 20.0)
	ring.polygon = pts
	ring.color = Color(0.55, 0.4, 0.25, 0.95)
	back.polygon = inner
	back.color = Color(0.93, 0.85, 0.68, 0.95)
	bubble.add_child(ring)
	bubble.add_child(back)
	for d in [Vector2(-6, 28), Vector2(-2, 36)]:
		var dot := Polygon2D.new()
		var dp := PackedVector2Array()
		for i in 10:
			dp.append(d + Vector2(cos(TAU * i / 10.0), sin(TAU * i / 10.0)) * (3.0 if d.y < 30 else 2.0))
		dot.polygon = dp
		dot.color = ring.color
		bubble.add_child(dot)
	icon.modulate = Color(1.0, 0.86, 0.62)  # sepia, like a memory
	bubble.add_child(icon)
	level.add_child(bubble)
	bubble.scale = Vector2(0.2, 0.2)
	bubble.modulate.a = 0.0
	var t := bubble.create_tween().set_parallel()
	t.tween_property(bubble, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(bubble, "modulate:a", 1.0, 0.25)
	await t.finished
	if icon.has_meta("tip"):
		var tip := bubble.create_tween()
		tip.tween_property(icon, "rotation", -1.4, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tip.finished
	await level.get_tree().create_timer(0.8).timeout
	ButterflySignal.travel(bubble, effect, 0.85)
	await level.get_tree().create_timer(0.85).timeout
	ReactionJuice.flash(level, effect, 0.35)
	StoryFX.exclaim(effect)
	StoryFX.sparkles(effect, 6)
	await level.get_tree().create_timer(0.6).timeout
	var out := bubble.create_tween().set_parallel()
	out.tween_property(bubble, "modulate:a", 0.0, 0.3)
	out.tween_property(bubble, "position:y", bubble.position.y - 10.0, 0.3)
	await out.finished
	bubble.queue_free()


func _barrel_icon() -> Node2D:
	var icon := Node2D.new()
	icon.set_meta("tip", true)
	icon.position = Vector2(7, 8)
	icon.scale = Vector2(0.85, 0.85)
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([Vector2(-6, 0), Vector2(-7, -8), Vector2(-6, -16), Vector2(6, -16), Vector2(7, -8), Vector2(6, 0)])
	body.color = Color("#7a5236")
	icon.add_child(body)
	for y in [-4.0, -12.0]:
		var band := Polygon2D.new()
		band.polygon = PackedVector2Array([Vector2(-7, y - 1), Vector2(7, y - 1), Vector2(7, y + 1), Vector2(-7, y + 1)])
		band.color = Color("#3d3a40")
		icon.add_child(band)
	var water := Polygon2D.new()
	water.polygon = PackedVector2Array([Vector2(-5, -17), Vector2(5, -17), Vector2(9, -26), Vector2(-3, -24)])
	water.color = Color("#6fb7d6")
	icon.add_child(water)
	return icon


func _crumbs_icon() -> Node2D:
	var icon := Node2D.new()
	for p in [Vector2(-6, 2), Vector2(0, -3), Vector2(5, 3), Vector2(2, 7), Vector2(-3, 8)]:
		var c := Polygon2D.new()
		c.polygon = PackedVector2Array([p + Vector2(-2, -2), p + Vector2(2, -2), p + Vector2(2, 2), p + Vector2(-2, 2)])
		c.color = Color("#e8c16a")
		icon.add_child(c)
	return icon


func _heart_icon() -> Node2D:
	var icon := Node2D.new()
	var h := Polygon2D.new()
	h.polygon = PackedVector2Array([Vector2(0, 9), Vector2(-9, 0), Vector2(-9, -5), Vector2(-5, -9), Vector2(0, -5), Vector2(5, -9), Vector2(9, -5), Vector2(9, 0)])
	h.color = Color("#e86a7a")
	icon.add_child(h)
	return icon


# --- "Because of you..." card at the end of Level 2 --------------------------

## What-if lines for paths the player didn't take (shown faded).
func missed_lines() -> Array[String]:
	var out: Array[String] = []
	if not StoryState.happens("mice_help"):
		out.append("What if you had shared your food with the mouse?")
	if not StoryState.happens("startled_dog"):
		out.append("What if Ginger had startled the dog?")
	if not StoryState.happens("dog_follows"):
		out.append("What if you had petted the dog?")
	if not StoryState.happens("frightened_mouse"):
		out.append("What if Ginger had pounced on the mouse?")
	return out


## Called by Level 2 when the player reaches the exit.
func finish(next_scene: String) -> void:
	var lines := StoryState.recap()
	var missed := missed_lines()
	if lines.is_empty() and missed.is_empty():
		level.finish_after_pause(next_scene)
		return
	await level.get_tree().create_timer(1.0).timeout
	var layer := CanvasLayer.new()
	layer.name = "BecauseOfYou"
	layer.layer = 70
	level.add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.04, 0.08, 0.0)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.add_theme_constant_override("separation", 10)
	layer.add_child(box)
	var rows: Array[Label] = []
	rows.append(_card_line(box, "Because of you...", 30, Color(1.0, 0.72, 0.3)))
	for line in lines:
		rows.append(_card_line(box, line, 18, Color(0.96, 0.93, 0.86)))
	for line in missed:
		rows.append(_card_line(box, line, 16, Color(0.6, 0.62, 0.7, 0.55)))
	var press := _card_line(box, "Press E to continue", 14, Color(0.8, 0.8, 0.85, 0.8))
	rows.append(press)
	box.reset_size()
	box.position = (level.get_viewport_rect().size - box.size) / 2.0
	var t := create_tween()
	t.tween_property(shade, "color:a", 0.85, 0.5)
	for row in rows:
		t.tween_interval(0.7 if row != rows[0] else 0.2)
		t.tween_callback(_pop.bind(row))
	await t.finished
	_waiting_for_key = true
	var waited := 0.0
	while _waiting_for_key and waited < 12.0:
		await level.get_tree().process_frame
		waited += level.get_process_delta_time()
	_waiting_for_key = false
	level.continue_campaign(next_scene)


var _waiting_for_key := false


func _unhandled_input(event: InputEvent) -> void:
	if _waiting_for_key and event.is_action_pressed("interact"):
		_waiting_for_key = false


func _card_line(box: VBoxContainer, text: String, size: int, col: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", col)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = minf(760.0, level.get_viewport_rect().size.x - 80.0)
	label.modulate.a = 0.0
	box.add_child(label)
	return label


func _pop(label: Label) -> void:
	var t := label.create_tween()
	t.tween_property(label, "modulate:a", 1.0, 0.3)


# --- Level 2 choice: the lost owlet (changes Level 3) -------------------------

func _make_owlet() -> void:
	owlet = preload("res://scripts/story_owl.gd").new()
	owlet.name = "Owlet"
	owlet.z_index = 2
	level.add_child(owlet)
	owlet.scale = Vector2.ONE * 0.05
	owlet.position = OWLET_SPOT


## Used by level_2.gd to show the interaction prompt.
func prompt_for(actor: Node2D) -> Dictionary:
	if owlet == null or owlet_choice != "" or not owlet.visible or actor == null:
		return {}
	if level.get("complete") or not str(level.get("reaction_caption")).is_empty():
		return {}
	if actor.position.distance_to(owlet.position) > REACH:
		return {}
	return {"target": owlet, "label": "Lift to branch" if actor == level.get("human") else "Chase"}


func _unhandled_key_input(event: InputEvent) -> void:
	if _waiting_for_key or not event.is_action_pressed("interact") or event.is_echo():
		return
	var actor: Node2D = level.get("active")
	if prompt_for(actor).is_empty():
		return
	get_viewport().set_input_as_handled()
	choose_owlet(actor == level.get("human"))


func choose_owlet(by_human: bool) -> void:
	StoryState.last_actor = &"human" if by_human else &"ginger"
	ButterflySignal.spawn(owlet)
	if by_human:
		owlet_choice = "helped"
		StoryState.set_choice("l2_owlet", "owl_helps", 1.0, "You lifted a lost owlet back to its branch, so its mother flipped the high switch for you in the Sky Ruins.")
		StoryFX.hearts(owlet)
		owlet.set_flying(true)
		await ReactionJuice.swoop(level, owlet, OWLET_SPOT + Vector2(10, -110), 0.9, -30.0, false)
	else:
		owlet_choice = "chased"
		StoryState.set_choice("l2_owlet", "owl_angry", 1.0, "Ginger chased a lost owlet. Its cries woke an extra guard in the Sky Ruins.")
		StoryFX.exclaim(owlet)
		await ReactionJuice.startle(level, owlet, 8.0)
		owlet.set_flying(true)
		await ReactionJuice.swoop(level, owlet, OWLET_SPOT + Vector2(260, -90), 0.8, -20.0, false)
	var fade := owlet.create_tween()
	fade.tween_property(owlet, "modulate:a", 0.0, 0.3)
	await fade.finished
	owlet.hide()
	level.get("rewind").checkpoint()  # lock the choice in


func _owl_icon() -> Node2D:
	var icon := Node2D.new()
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([Vector2(-7, 8), Vector2(-9, -2), Vector2(-7, -9), Vector2(-3, -6), Vector2(3, -6), Vector2(7, -9), Vector2(9, -2), Vector2(7, 8)])
	body.color = Color("#8a5a34")
	icon.add_child(body)
	for x in [-3.5, 3.5]:
		var eye := Polygon2D.new()
		eye.polygon = PackedVector2Array([Vector2(x - 2, -3), Vector2(x + 2, -3), Vector2(x + 2, 1), Vector2(x - 2, 1)])
		eye.color = Color("#f4e3a1")
		icon.add_child(eye)
	return icon
