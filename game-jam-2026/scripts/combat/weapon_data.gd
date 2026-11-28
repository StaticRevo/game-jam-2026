extends "res://scripts/items/item_data.gd"

enum WeaponType { MELEE, RANGED }
enum AttackStyle { SWING, HEAVY, THRUST, SHOOT, CAST }

@export var weapon_name := "Weapon"
@export var weapon_type: WeaponType
@export var attack_animation: AttackStyle
@export var use_soldier_slash := false
@export_range(0.0, 200.0) var damage := 20.0
@export_range(1.0, 1024.0) var attack_range := 24.0
@export_range(0.05, 5.0) var attack_cooldown := 0.5
@export_range(0.05, 5.0) var attack_duration := 0.35
@export_range(0.0, 600.0) var knockback := 80.0
## Pixel offset from the center of the unflipped blade or bow image to the grip.
@export var grip_offset := Vector2(-8, 8)
@export_range(-180.0, 180.0) var hand_rotation_degrees := 0.0
@export var attack_sound: AudioStream


func item_label() -> String:
	return display_name if not display_name.is_empty() else weapon_name

func combat_stats() -> Dictionary:
	return attack_stats(damage, attack_cooldown, attack_duration, attack_range, knockback)

static func attack_stats(power: float, cooldown: float, duration: float, reach: float, impulse: float) -> Dictionary:
	var rate := 1.0 / maxf(maxf(cooldown, duration), 0.001)
	return {"damage": power, "speed": rate, "cooldown": cooldown, "range": reach, "dps": power * rate, "knockback": impulse}
