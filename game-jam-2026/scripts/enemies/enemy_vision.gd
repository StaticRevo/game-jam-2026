extends RefCounted

const Life = preload("res://scripts/characters/character_life.gd")

static func can_see(observer: Node2D, origin: Vector2, target: Node2D, mask: int) -> bool:
	if not Life.is_alive(target):
		return false
	var endpoint := target.global_position + Vector2(0, -6)
	var shape := target.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null:
		endpoint = shape.global_position
	if origin.is_equal_approx(endpoint):
		return true

	# Players are targets, not cover. Only solid world bodies block the ray.
	var exclude: Array[RID] = []
	if observer is CollisionObject2D:
		exclude.append(observer.get_rid())
	for group in [&"human", &"ginger"]:
		for actor in observer.get_tree().get_nodes_in_group(group):
			if actor is CollisionObject2D:
				exclude.append(actor.get_rid())
	var query := PhysicsRayQueryParameters2D.create(origin, endpoint, mask, exclude)
	query.hit_from_inside = true
	return observer.get_world_2d().direct_space_state.intersect_ray(query).is_empty()
