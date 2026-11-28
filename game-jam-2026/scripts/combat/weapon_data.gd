extends Resource

enum WeaponType { MELEE, RANGED }
enum AttackStyle { SWING, HEAVY, THRUST, SHOOT, CAST }

@export var weapon_name := "Weapon"
@export var texture: Texture2D
@export var weapon_type: WeaponType
@export var attack_animation: AttackStyle
@export var use_soldier_slash := false
@export_range(0.0, 200.0) var damage := 20.0
@export_range(1.0, 1024.0) var attack_range := 24.0
@export_range(0.05, 5.0) var attack_cooldown := 0.5
@export_range(0.05, 5.0) var attack_duration := 0.35
@export_range(0.0, 600.0) var knockback := 80.0
@export var hand_offset := Vector2(10, -5)
@export_range(-180.0, 180.0) var hand_rotation_degrees := 0.0
@export var attack_sound: AudioStream
