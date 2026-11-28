class_name ReactionJuice
extends RefCounted
## Livelier motion for chain reactions: things fall with gravity and land with
## dust and a thud, critters hop, flyers swoop in arcs, heavy things rumble.
## Every helper is a coroutine: `await ReactionJuice.fall(self, ...)`, or call
## it without await to run it alongside the next one.
## `level` is the campaign level (uses its reaction_tween so speed matches).


## Falls/tips over like gravity, then lands: dust, squash, bounce and a shake.
## heavy: 0.5 = light (cheese), 1 = normal, 2 = big (a bridge).
static func fall(level: Node, prop: Node2D, dest: Vector2, angle: float, secs: float, heavy: float = 1.0) -> void:
	var t: Tween = level.reaction_tween().set_parallel()
	t.tween_property(prop, "position", dest, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(prop, "rotation", angle, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await t.finished
	impact(level, prop, heavy)
	var b: Tween = level.reaction_tween()
	b.tween_property(prop, "position", dest + Vector2(0, -4.0 * heavy), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	b.tween_property(prop, "position", dest, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await b.finished


## The landing hit on its own: dust at its feet, a squash and a camera shake.
static func impact(level: Node, prop: Node2D, heavy: float = 1.0) -> void:
	StoryFX.dust(level, feet(prop), int(4 + 4 * heavy))
	if heavy >= 1.4:
		hitstop(level, 0.05 + 0.02 * heavy)
	StoryFX.shake(level, 1.2 + 1.8 * heavy, 0.12 + 0.1 * heavy)
	squash(level, prop, 0.12 + 0.08 * heavy)


## Wobbles in place, like it's about to go.
static func wobble(level: Node, prop: Node2D, amount: float = 0.12, times: int = 3) -> void:
	var base := prop.rotation
	var t: Tween = level.reaction_tween()
	for i in times:
		var k := 1.0 - float(i) / times
		t.tween_property(prop, "rotation", base + amount * k, 0.07)
		t.tween_property(prop, "rotation", base - amount * k, 0.07)
	t.tween_property(prop, "rotation", base, 0.05)
	await t.finished


## A critter runs there in little hops, facing the way it goes.
static func scurry(level: Node, prop: Node2D, dest: Vector2, secs: float, hop_height: float = 4.0) -> void:
	face(prop, dest.x - prop.position.x)
	var hops := maxi(2, int(prop.position.distance_to(dest) / 14.0))
	var t: Tween = level.reaction_tween().set_parallel()
	t.tween_property(prop, "position", dest, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var sprite := prop as Sprite2D
	if sprite != null:
		var lift := hop_height / maxf(absf(sprite.scale.y), 0.01)
		t.tween_method(func(k: float) -> void: sprite.offset.y = -absf(sin(k * PI * hops)) * lift, 0.0, 1.0, secs)
	await t.finished
	if sprite != null:
		sprite.offset.y = 0.0


## Flies or leaps along an arc. lift < 0 arcs up, lift > 0 dives down.
static func swoop(level: Node, prop: Node2D, dest: Vector2, secs: float, lift: float = -40.0, tilt: bool = true) -> void:
	var a := prop.position
	var c := (a + dest) / 2.0 + Vector2(0, lift)
	face(prop, dest.x - a.x)
	var base := prop.rotation
	var dir := signf(dest.x - a.x)
	var t: Tween = level.reaction_tween()
	t.tween_method(func(k: float) -> void:
		prop.position = a.lerp(c, k).lerp(c.lerp(dest, k), k)
		if tilt:
			prop.rotation = base + dir * 0.35 * (k - 0.5) * signf(lift)
	, 0.0, 1.0, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await t.finished
	if tilt:
		prop.rotation = base


## Rolls there (logs, stones), bouncing a little at the end.
static func roll(level: Node, prop: Node2D, dest: Vector2, spin: float, secs: float) -> void:
	var t: Tween = level.reaction_tween().set_parallel()
	t.tween_property(prop, "position", dest, secs).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.tween_property(prop, "rotation", prop.rotation + spin, secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await t.finished
	StoryFX.dust(level, feet(prop), 4)


## Something heavy moves into place with a rumble and settles with a small overshoot.
static func heave(level: Node, prop: Node2D, dest: Vector2, secs: float) -> void:
	StoryFX.dust(level, feet(prop), 5)
	StoryFX.shake(level, 1.4, secs * 0.8)
	var t: Tween = level.reaction_tween()
	t.tween_property(prop, "position", dest, secs).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await t.finished


## Startled jump on the spot.
static func startle(level: Node, prop: Node2D, height: float = 10.0) -> void:
	var base := prop.position
	var t: Tween = level.reaction_tween()
	t.tween_property(prop, "position", base + Vector2(0, -height), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(prop, "position", base, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await t.finished
	squash(level, prop, 0.15)


## Squash and stretch back (sprites only; bodies keep their collision size).
static func squash(level: Node, prop: Node2D, amount: float = 0.15) -> void:
	var sprite := prop as Sprite2D
	if sprite == null:
		sprite = prop.get_node_or_null("Visual") as Sprite2D
	if sprite == null:
		return
	var base := sprite.scale
	var t: Tween = level.reaction_tween()
	t.tween_property(sprite, "scale", base * Vector2(1.0 + amount, 1.0 - amount), 0.06)
	t.tween_property(sprite, "scale", base, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Faces a sprite left or right (the level art faces right).
static func face(prop: Node2D, dx: float) -> void:
	var sprite := prop as Sprite2D
	if sprite != null and absf(dx) > 1.0:
		sprite.flip_h = dx < 0.0


## World position of the bottom of a prop (where dust comes from).
static func feet(prop: Node2D) -> Vector2:
	var sprite := prop as Sprite2D
	if sprite == null:
		sprite = prop.get_node_or_null("Visual") as Sprite2D
	if sprite != null and sprite.texture != null:
		var h := (sprite.region_rect.size.y if sprite.region_enabled else float(sprite.texture.get_height())) * absf(sprite.global_scale.y)
		return sprite.global_position + Vector2(0, h / 2.0)
	return prop.global_position


## A split-second freeze on a big hit, so it lands with weight.
static func hitstop(level: Node, secs: float = 0.08) -> void:
	Engine.time_scale = 0.08
	await level.get_tree().create_timer(secs, true, false, true).timeout
	Engine.time_scale = 1.0


## Shows off the result of a chain: it flashes and sparkles ("use this!").
static func reveal(level: Node, prop: Node2D) -> void:
	flash(level, prop, 0.5)
	StoryFX.sparkles(prop, 10)
	await level.get_tree().create_timer(0.25).timeout
	StoryFX.sparkles(prop, 8)


## Brief bright flash (anticipation before something acts, or a reveal).
static func flash(level: Node, prop: Node2D, secs: float = 0.3) -> void:
	var base := prop.modulate
	var t: Tween = level.create_tween()
	t.tween_property(prop, "modulate", Color(base.r * 1.8, base.g * 1.8, base.b * 1.6, base.a), secs * 0.35)
	t.tween_property(prop, "modulate", base, secs * 0.65)
