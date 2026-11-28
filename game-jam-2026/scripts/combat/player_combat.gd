extends Node2D

const HumanPose = preload("res://scripts/combat/human_weapon_pose.gd")
const WeaponData = preload("res://scripts/combat/weapon_data.gd")
const Rewind = preload("res://scripts/rewind/rewind_manager.gd")
const Vision = preload("res://scripts/enemies/enemy_vision.gd")
const PAW_SWIPE = preload("res://assets/sounds/sword_slash.mp3")
const PUNCH = preload("res://assets/sounds/punch.mp3")
const IMPACT = preload("res://assets/sounds/hurt.wav")
const ENEMY_MASK := 2 | 16

@export var unarmed_damage := 16.0
@export var unarmed_range := 23.0
@export var unarmed_cooldown := 0.43
@export var unarmed_duration := 0.27
@export var unarmed_knockback := 65.0

@onready var actor = get_parent()
@onready var held_sprite: Sprite2D = $HeldWeapon
@onready var swing_sound: AudioStreamPlayer2D = $SwingSound
@onready var impact_sound: AudioStreamPlayer2D = $ImpactSound

var carried_weapons: Array[Area2D] = []
var equipped_weapon: Area2D:
	get:
		var index: int = actor.selected_inventory_slot - 1
		if index >= 0 and index < carried_weapons.size() and is_instance_valid(carried_weapons[index]):
			return carried_weapons[index]
		return null
var recent_hit_enemy: Node2D
var recent_hit_time := 0.0
var _profile: WeaponData
var _remaining := 0.0
var _duration := 0.0
var _cooldown := 0.0
var _direction := 1.0
var _hit_done := false
var _attack_requested := false
var _drop_requested := false
var _impact_points: PackedVector2Array = []
var _trail_origin := Vector2.ZERO
var _trail_end := Vector2.ZERO

func _ready() -> void:
	if actor.is_in_group(&"human"):
		# AnimatedSprite2D can advance between physics steps.
		var animated_sprite := actor.get_node("AnimatedSprite2D") as AnimatedSprite2D
		animated_sprite.frame_changed.connect(_sync_weapon)

func rewind_properties() -> Array:
	return [
		&"recent_hit_enemy", &"recent_hit_time", &"carried_weapons", &"_profile", &"_remaining", &"_duration", &"_cooldown",
		&"_direction", &"_hit_done", &"_trail_origin", &"_trail_end",
	]

func capture_rewind_state() -> PackedVector2Array:
	return _impact_points.duplicate()

func restore_rewind_state(points: PackedVector2Array) -> void:
	_impact_points = points.duplicate()
	swing_sound.stop()
	impact_sound.stop()
	_attack_requested = false
	_drop_requested = false
	_sync_weapon()
	queue_redraw()

func is_attacking() -> bool:
	return _remaining > 0.0

func _unhandled_input(event: InputEvent) -> void:
	if not actor.is_active or not actor.is_alive() or Rewind.blocks_events(self):
		return
	if event.is_action_pressed(&"attack"):
		_attack_requested = true
		get_viewport().set_input_as_handled()
	elif actor.is_in_group(&"human") and event.is_action_pressed(&"drop_weapon"):
		_drop_requested = true
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	recent_hit_time = maxf(0.0, recent_hit_time - delta)
	if recent_hit_time == 0.0:
		recent_hit_enemy = null
	if not actor.is_active or not actor.is_alive():
		cancel_attack()
	else:
		if _drop_requested:
			drop_weapon()
		var started := false
		if _attack_requested and _cooldown == 0.0 and not is_attacking() and not actor.is_using_consumable():
			_begin_attack()
			started = true
		if is_attacking() and not started:
			_remaining = maxf(0.0, _remaining - delta)
			var progress := _progress()
			if is_attacking():
				_pose(progress)
			if not _hit_done and progress >= _impact_progress() and not Rewind.blocks_contacts(self):
				_hit_done = true
				if _profile == null:
					_play_unarmed_contact()
				_resolve_hit()
			if not is_attacking():
				_reset_pose()
	_attack_requested = false
	_drop_requested = false
	_sync_weapon()
	queue_redraw()

func equip(pickup: Area2D) -> bool:
	if pickup == null or not pickup.can_interact(actor) or Rewind.blocks_events(self):
		return false
	if actor.backpack_slots_used() >= 8:
		pickup.notify_inventory_full()
		return false
	carried_weapons.append(pickup)
	pickup.equip_to(actor)
	_apply_inventory_selection(carried_weapons.size())
	return true

func select_inventory_slot(index: int) -> void:
	if not actor.is_in_group(&"human") or not actor.is_alive() or not actor.is_active or Rewind.blocks_events(self):
		return
	if index < 0 or index > actor.backpack_slots_used() or index == actor.selected_inventory_slot:
		return
	_apply_inventory_selection(index)

func reconcile_inventory_selection() -> void:
	if actor.selected_inventory_slot > actor.backpack_slots_used():
		_apply_inventory_selection(0)

func _apply_inventory_selection(index: int) -> void:
	cancel_attack()
	actor.selected_inventory_slot = index
	_refresh_selection()

func _refresh_selection() -> void:
	_profile = null
	_hit_done = false
	_impact_points.clear()
	_trail_end = Vector2.ZERO
	var weapon := equipped_weapon
	var recovery: float = weapon.data.attack_cooldown if weapon != null else unarmed_cooldown
	_cooldown = minf(_cooldown, recovery)
	_sync_weapon()
	queue_redraw()

func drop_weapon() -> void:
	var weapon := equipped_weapon
	if not actor.is_in_group(&"human") or not actor.is_alive() or weapon == null:
		return
	var side := -1.0 if actor.sprite.flip_h else 1.0
	carried_weapons.erase(weapon)
	_apply_inventory_selection(0)
	weapon.drop_at(actor.global_position + Vector2(20.0 * side, 0))

func cancel_attack() -> void:
	if _remaining > 0.0:
		_remaining = 0.0
		swing_sound.stop()
		impact_sound.stop()
		_reset_pose()
	_attack_requested = false
	_drop_requested = false

func _begin_attack() -> void:
	_profile = equipped_weapon.data if equipped_weapon != null else null
	_duration = _profile.attack_duration if _profile != null else unarmed_duration
	_cooldown = _profile.attack_cooldown if _profile != null else unarmed_cooldown
	_remaining = _duration
	actor.update_facing(actor.movement_axis())
	_direction = -1.0 if actor.sprite.flip_h else 1.0
	_hit_done = false
	_impact_points.clear()
	_trail_end = Vector2.ZERO
	actor._cancel_interaction_animation()
	var clip := _attack_clip()
	if clip != &"" and actor.sprite.sprite_frames.has_animation(clip):
		var frames: SpriteFrames = actor.sprite.sprite_frames
		var speed := frames.get_frame_count(clip) / (frames.get_animation_speed(clip) * _duration)
		actor.sprite.play(clip, speed)
		actor.sprite.set_frame_and_progress(0, 0.0)
		if _profile == null:
			actor.sprite.pause()
	else:
		actor.sprite.pause()
	_pose(0.0)
	var sound: AudioStream = _profile.attack_sound if _profile != null else null
	if sound != null:
		swing_sound.pitch_scale = 1.0
		swing_sound.stream = sound
		swing_sound.play()

func _uses_sword_clip() -> bool:
	return _profile != null and _profile.use_soldier_slash and actor.sprite.sprite_frames.has_animation(&"attack_slash")

func _attack_clip() -> StringName:
	if actor.is_in_group(&"ginger"):
		return &"attack" if actor.sprite.sprite_frames.has_animation(&"attack") else &""
	if _uses_sword_clip():
		return &"attack_slash"
	if _profile == null:
		return &"attack_fists"
	match _profile.attack_animation:
		WeaponData.AttackStyle.SHOOT:
			return &"attack_aim"
		WeaponData.AttackStyle.HEAVY:
			return &"attack_heavy"
		WeaponData.AttackStyle.THRUST:
			return &"attack_thrust"
		WeaponData.AttackStyle.CAST:
			return &"attack_cast"
		_:
			return &"attack_light"

func _impact_progress() -> float:
	if _uses_sword_clip():
		return 0.28
	if _profile == null:
		var frames: SpriteFrames = actor.sprite.sprite_frames
		var clip := _attack_clip()
		if not frames.has_animation(clip):
			return 0.50
		var contact := 4 if actor.is_in_group(&"ginger") else 2
		var before := 0.0
		for frame in mini(contact, frames.get_frame_count(clip) - 1):
			before += frames.get_frame_duration(clip, frame)
		return before / _clip_weight(frames, clip)
	match _profile.attack_animation:
		WeaponData.AttackStyle.SHOOT:
			return 0.60
		WeaponData.AttackStyle.HEAVY:
			return 0.55
		WeaponData.AttackStyle.THRUST, WeaponData.AttackStyle.SWING:
			return 0.42
		_:
			return 0.50

func _progress() -> float:
	return 1.0 - _remaining / _duration if _duration > 0.0 else 1.0

func _clip_weight(frames: SpriteFrames, clip: StringName) -> float:
	var total := 0.0
	for frame in frames.get_frame_count(clip):
		total += frames.get_frame_duration(clip, frame)
	return total

func _play_unarmed_contact() -> void:
	var paw: bool = actor.is_in_group(&"ginger")
	swing_sound.stream = PAW_SWIPE if paw else PUNCH
	swing_sound.pitch_scale = 1.35 if paw else 1.0
	swing_sound.play()

func _pose(progress: float) -> void:
	actor.sprite.flip_h = _direction < 0.0
	var frames: SpriteFrames = actor.sprite.sprite_frames
	var clip := _attack_clip()
	if frames.has_animation(clip):
		if _profile == null:
			var weight := progress * _clip_weight(frames, clip)
			for frame in frames.get_frame_count(clip):
				var length := frames.get_frame_duration(clip, frame)
				if weight < length:
					actor.sprite.set_frame_and_progress(frame, weight / length)
					break
				weight -= length
			var cat: bool = actor.is_in_group(&"ginger")
			var punch := smoothstep(0.18, 0.43, progress) * (1.0 - smoothstep(0.53, 0.88, progress))
			actor.sprite.position = actor.sprite_rest_position + Vector2(_direction * punch * (1.6 if cat else 3.0), 0.0)
		return
	var lunge := sin(progress * PI)
	var amount := 3.0
	actor.sprite.position = actor.sprite_rest_position + Vector2(_direction * lunge * amount, -lunge)
	actor.sprite.rotation = _direction * lunge * 0.06

func _reset_pose() -> void:
	actor.sprite.position = actor.sprite_rest_position
	actor.sprite.rotation = 0.0
	# The controller selects the current locomotion clip on its next physics step.
	actor.sprite.play(&"idle")

func _sync_weapon() -> void:
	var pickup := equipped_weapon
	var drawn_blade: bool = is_attacking() and _uses_sword_clip() and actor.sprite.frame > 0
	held_sprite.visible = actor.is_alive() and pickup != null and not drawn_blade and not actor.is_using_consumable()
	if pickup == null:
		held_sprite.texture = null
		return
	var weapon: WeaponData = pickup.data
	var side := -1.0 if actor.sprite.flip_h else 1.0
	var grip := HumanPose.grip(actor.sprite, side)
	var angle := deg_to_rad(HumanPose.degrees(weapon, _progress() if is_attacking() else -1.0))
	var local_grip := weapon.grip_offset * held_sprite.scale
	local_grip.x *= side
	held_sprite.texture = weapon.texture
	held_sprite.flip_h = side < 0.0
	held_sprite.rotation = side * angle
	held_sprite.position = grip - local_grip.rotated(held_sprite.rotation)
	held_sprite.z_index = 1

func _resolve_hit() -> void:
	var hit_scale: float = actor.campaign_combat_scale
	var reach := (_profile.attack_range if _profile != null else unarmed_range) * hit_scale
	var damage := _profile.damage if _profile != null else unarmed_damage
	var knockback := _profile.knockback if _profile != null else unarmed_knockback
	var body: CollisionShape2D = actor.get_node("CollisionShape2D")
	var feet := body.global_position + Vector2.DOWN * body.shape.get_rect().size.y * 0.5
	var origin := feet + Vector2.UP * (15.0 if actor.is_in_group(&"human") else 7.0) * hit_scale
	var space := get_world_2d().direct_space_state
	if _profile != null and _profile.weapon_type == WeaponData.WeaponType.RANGED:
		var endpoint := origin + Vector2(_direction * reach, 0)
		var closest: Dictionary = {}
		var closest_distance := INF
		var excluded := _player_bodies()
		# A narrow shot band covers short enemies without reaching the floor.
		for offset in [-5.0, 0.0, 6.0]:
			var lane := Vector2(0, offset * hit_scale)
			var query := PhysicsRayQueryParameters2D.create(origin + lane, endpoint + lane, ENEMY_MASK | 1, excluded)
			query.collide_with_areas = true
			query.hit_from_inside = true
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				var distance := absf(hit.position.x - origin.x)
				if distance < closest_distance:
					closest = hit
					closest_distance = distance
		_trail_origin = to_global(HumanPose.grip(actor.sprite, _direction))
		_trail_end = closest.get("position", endpoint)
		if not closest.is_empty():
			_damage_enemy(closest.collider, damage, knockback, closest.position)
	else:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(reach, 24.0 * hit_scale)
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = shape
		query.collision_mask = ENEMY_MASK
		query.collide_with_areas = true
		query.transform.origin = origin + Vector2(_direction * reach * 0.5, 0)
		var struck: Dictionary = {}
		for hit in space.intersect_shape(query, 32):
			var enemy := hit.collider as Node2D
			if enemy != null and enemy.is_in_group(&"enemy") and not struck.has(enemy.get_instance_id()):
				struck[enemy.get_instance_id()] = true
				if Vision.can_see(actor, origin, enemy, 1):
					_damage_enemy(enemy, damage, knockback, enemy.global_position + Vector2(0, -8))
	if not _impact_points.is_empty():
		impact_sound.stream = IMPACT
		impact_sound.play()

func _player_bodies() -> Array[RID]:
	var bodies: Array[RID] = []
	for player in get_tree().get_nodes_in_group(&"playable_character"):
		if player is CollisionObject2D:
			bodies.append(player.get_rid())
	return bodies

func _damage_enemy(enemy: Node2D, damage: float, knockback: float, point: Vector2) -> void:
	if enemy == null or not enemy.is_in_group(&"enemy") or not enemy.has_method(&"take_damage"):
		return
	if enemy.has_method(&"is_alive") and not enemy.is_alive():
		return
	# For a swing hitting several enemies, focus the nearest target.
	if _impact_points.is_empty() or not is_instance_valid(recent_hit_enemy) or not recent_hit_enemy.is_alive() or global_position.distance_squared_to(enemy.global_position) < global_position.distance_squared_to(recent_hit_enemy.global_position):
		recent_hit_enemy = enemy
	recent_hit_time = 0.95
	enemy.take_damage(damage, Vector2(_direction * knockback, -knockback * 0.25))
	_impact_points.append(point)

func _draw() -> void:
	if not is_attacking() or not _hit_done:
		return
	var fade := clampf((1.0 - _progress()) * 2.0, 0.0, 1.0)
	var tint := Color(0.94, 0.87, 1.0, fade) if actor.is_in_group(&"ginger") else Color(1, 0.87, 0.57, fade)
	var y := -15.0 if actor.is_in_group(&"human") else -7.0
	if _trail_end != Vector2.ZERO:
		var start := to_local(_trail_origin)
		var end := to_local(_trail_end)
		if _profile != null and _profile.attack_animation == WeaponData.AttackStyle.SHOOT:
			var travel := clampf((_progress() - _impact_progress()) * 8.0, 0.0, 1.0)
			var tip := start.lerp(end, travel)
			var shaft := (end - start).normalized()
			draw_line(tip - shaft * minf(9.0, start.distance_to(tip)), tip, tint, 1.0)
			if travel > 0.0:
				var head := shaft * 3.0
				draw_polyline(PackedVector2Array([tip - head.rotated(0.55), tip, tip - head.rotated(-0.55)]), tint)
		else:
			draw_line(start, end, Color(tint, tint.a * 0.55), 1.0)
	elif _profile != null and not _uses_sword_clip():
		var range_px := (_profile.attack_range if _profile != null else unarmed_range) * float(actor.campaign_combat_scale)
		draw_polyline(PackedVector2Array([
			Vector2(_direction * range_px * 0.55, y - 7),
			Vector2(_direction * range_px, y - 2),
			Vector2(_direction * range_px * 0.78, y + 6),
		]), tint, 2.0)
	for point in _impact_points:
		for i in 5:
			var offset := Vector2.from_angle(TAU * i / 5.0) * lerpf(1.0, 10.0, 1.0 - fade)
			draw_rect(Rect2(to_local(point) + offset, Vector2(2, 2)), tint)
