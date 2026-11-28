extends RefCounted

const WeaponData = preload("res://scripts/combat/weapon_data.gd")

# Front hand in sprite pixels relative to the center of the 128px animation cell.
const HANDS := {
	&"idle": [Vector2(5, 1)],
	&"walk": [Vector2(10, -3), Vector2(8, -2), Vector2(11, -1), Vector2(17, -5), Vector2(16, -3)],
	&"run": [Vector2(10, -3), Vector2(8, -2), Vector2(11, -1), Vector2(17, -5), Vector2(16, -3)],
	&"jump": [Vector2(7, -3), Vector2(4, -3), Vector2(10, -8), Vector2(10, -8)],
	&"fall_start": [Vector2(8, -7), Vector2(8, -11)],
	&"fall": [Vector2(7, -12)],
	&"attack_light": [Vector2(11, -1), Vector2(17, -5), Vector2(16, -3), Vector2(5, 1)],
	&"attack_heavy": [Vector2(5, 1), Vector2(8, -11), Vector2(7, -12), Vector2(17, -5), Vector2(16, -3), Vector2(5, 1)],
	&"attack_aim": [Vector2(5, 1), Vector2(10, -8), Vector2(16, -3), Vector2(16, -3), Vector2(5, 1)],
	&"attack_thrust": [Vector2(5, 1), Vector2(11, -1), Vector2(17, -5), Vector2(17, -5), Vector2(5, 1)],
	&"attack_cast": [Vector2(5, 1), Vector2(8, -11), Vector2(10, -8), Vector2(17, -5), Vector2(5, 1)],
}

static func grip(sprite: AnimatedSprite2D, side: float) -> Vector2:
	var hands: Array = HANDS.get(sprite.animation, HANDS[&"idle"])
	var point: Vector2 = hands[mini(sprite.frame, hands.size() - 1)]
	return sprite.position + Vector2(point.x * side, point.y) * sprite.scale

static func degrees(weapon: WeaponData, progress: float) -> float:
	var carry := weapon.hand_rotation_degrees
	if progress < 0.0:
		return carry
	match weapon.attack_animation:
		WeaponData.AttackStyle.SHOOT:
			return _stroke(carry, 45.0, 45.0, progress, 0.60)
		WeaponData.AttackStyle.HEAVY:
			return _stroke(carry, -85.0, 76.0, progress, 0.55)
		WeaponData.AttackStyle.THRUST:
			return _stroke(carry, 29.0, 43.0, progress, 0.42)
		WeaponData.AttackStyle.CAST:
			return _stroke(carry, -55.0, 0.0, progress, 0.50)
		_:
			return _stroke(carry, -55.0, 47.0, progress, 0.42)

static func _stroke(carry: float, windup: float, strike: float, progress: float, hit: float) -> float:
	var windup_end := hit * 0.67
	if progress < windup_end:
		return lerpf(carry, windup, smoothstep(0.0, windup_end, progress))
	if progress < hit:
		return lerpf(windup, strike, smoothstep(windup_end, hit, progress))
	return lerpf(strike, carry, smoothstep(hit, 1.0, progress))
