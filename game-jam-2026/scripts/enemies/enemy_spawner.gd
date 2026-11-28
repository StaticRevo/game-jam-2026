@tool
extends Marker2D

## Spawn only once when the level loads. Nothing is spawned in the editor.
@export var enabled := true
@export_range(0.0, 1.0, 0.01) var spawn_chance := 0.70
@export var guarantee_spawn := false
@export var enemy_pool: Array[PackedScene] = []
## Weights match the pool by index. Zero disables a scene. Missing weights use 1.
@export var enemy_weights := PackedFloat32Array()
@export_range(0, 12) var max_enemies := 1
## Set to zero to use the marker X exactly. Y is snapped to safe ground below.
@export_range(0.0, 500.0) var spawn_radius := 32.0:
	set(value):
		spawn_radius = value
		queue_redraw()
@export_range(0.0, 500.0) var player_clearance := 120.0
@export_flags_2d_physics var solid_mask := 5
@export_range(8.0, 256.0) var ground_search := 72.0

var _rolled := false
var _random := RandomNumberGenerator.new()

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group(&"enemy_spawner")
	_spawn_without_manager.call_deferred()

func _spawn_without_manager() -> void:
	if get_tree().get_first_node_in_group(&"rewind_manager") == null:
		spawn_for_attempt()

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_arc(Vector2.ZERO, maxf(5.0, spawn_radius), 0.0, TAU, 40, Color(0.95, 0.65, 0.25, 0.8), 1.0)
		draw_line(Vector2(0, -6), Vector2(0, 6), Color.GOLD)
		draw_line(Vector2(-6, 0), Vector2(6, 0), Color.GOLD)
		draw_string(ThemeDB.fallback_font, Vector2(8, -9), "ENEMY SPAWN", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.GOLD)

func spawn_for_attempt() -> void:
	if _rolled or Engine.is_editor_hint():
		return
	_rolled = true
	if not enabled:
		return
	_random.randomize()
	for index in max_enemies:
		if not (guarantee_spawn and index == 0) and _random.randf() >= spawn_chance:
			continue
		var scene := _pick_enemy()
		if scene != null:
			_place_enemy(scene)

func _pick_enemy() -> PackedScene:
	var total := 0.0
	var weights := PackedFloat32Array()
	for index in enemy_pool.size():
		var weight := maxf(0.0, enemy_weights[index]) if index < enemy_weights.size() else 1.0
		weights.append(weight if enemy_pool[index] != null else 0.0)
		total += weights[index]
	if total <= 0.0:
		return null
	var pick := _random.randf() * total
	for index in weights.size():
		pick -= weights[index]
		if weights[index] > 0.0 and pick <= 0.0:
			return enemy_pool[index]
	return null

func _place_enemy(scene: PackedScene) -> void:
	var enemy := scene.instantiate()
	var collider := enemy.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if not enemy is Node2D or collider == null or collider.shape == null:
		enemy.free()
		return
	var players := get_tree().get_nodes_in_group(&"playable_character")
	var excluded: Array[RID] = []
	var player_layers := 0
	for player in players:
		if player is CollisionObject2D:
			excluded.append(player.get_rid())
			player_layers |= player.collision_layer

	var world := get_world_2d().direct_space_state
	for attempt in 16:
		var x := global_position.x if attempt == 0 else global_position.x + _random.randf_range(-spawn_radius, spawn_radius)
		var start := Vector2(x, global_position.y - 12.0)
		var ground_query := PhysicsRayQueryParameters2D.create(start, start + Vector2(0, ground_search), solid_mask, excluded)
		var floor_hit := world.intersect_ray(ground_query)
		if floor_hit.is_empty() or floor_hit.normal.y > -0.7:
			continue
		if not (floor_hit.collider is StaticBody2D or floor_hit.collider is TileMapLayer or floor_hit.collider is TileMap):
			continue
		var collider_bottom := (collider.transform * collider.shape.get_rect().end).y
		var feet: Vector2 = floor_hit.position - Vector2(0, collider_bottom + 0.3)
		if not _clear_of_actors(feet, players):
			continue
		var probe := PhysicsShapeQueryParameters2D.new()
		probe.shape = collider.shape
		probe.transform = Transform2D(0.0, feet) * collider.transform
		probe.collision_mask = solid_mask | 2 | 16
		probe.collide_with_areas = true
		var obstructed := false
		for hit in world.intersect_shape(probe, 32):
			if not hit.collider is Area2D or hit.collider.is_in_group(&"enemy") or hit.collider.has_signal(&"character_fell"):
				obstructed = true
				break
		if obstructed:
			continue
		var detector := enemy.get_node_or_null("DetectionArea") as Area2D
		if detector == null and enemy is Area2D:
			detector = enemy
		if detector != null:
			detector.collision_mask |= player_layers
		enemy.position = get_parent().to_local(feet) if get_parent() is Node2D else feet
		get_parent().add_child(enemy, true)
		return
	enemy.free()

func _clear_of_actors(feet: Vector2, players: Array[Node]) -> bool:
	for player in players:
		if player is Node2D and player.global_position.distance_to(feet) < player_clearance:
			return false
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if enemy is Node2D and enemy.global_position.distance_to(feet) < 32.0:
			return false
	return true
