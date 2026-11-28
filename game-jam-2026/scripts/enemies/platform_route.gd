extends RefCounted
## Local platform links are tested against current physics geometry rather than
## baking through puzzle bridges, gates, and other bodies that can move or rewind.

const STEP := 1.0 / 60.0
const MAX_STEPS := 65

static func plan(body: CharacterBody2D, goal: Vector2, direction: float, speed: float, jump: float, max_drop: float) -> Dictionary:
	if speed <= 0.0:
		return {}
	var origin := body.global_position
	var best: Dictionary = {}
	var best_cost := _cost(origin, goal) - 10.0
	var travel_options := [direction * speed, direction * speed * 0.62]
	if absf(goal.y - origin.y) > 18.0:
		travel_options.append(0.0)
		travel_options.append(-direction * speed * 0.62)
	var hit := KinematicCollision2D.new()
	for horizontal in travel_options:
		var options: Array[Vector2] = []
		if jump > 0.0:
			options.append(Vector2(jump, 0.0))
			if horizontal != 0.0:
				options.append(Vector2(jump, 0.10))
		if max_drop > 0.0 and horizontal != 0.0:
			options.append(Vector2.ZERO)
		for option in options:
			var route := _predict(body, hit, horizontal, option.x, option.y, max_drop)
			if route.is_empty():
				continue
			var cost: float = _cost(route.landing, goal) + route.elapsed * 8.0
			if cost < best_cost:
				best_cost = cost
				best = route
	return best

static func _cost(point: Vector2, goal: Vector2) -> float:
	return absf(point.x - goal.x) + absf(point.y - goal.y) * 1.30

static func _predict(body: CharacterBody2D, hit: KinematicCollision2D, horizontal: float, jump: float, delay: float, max_drop: float) -> Dictionary:
	var origin := body.global_position
	var at := body.global_transform
	at.origin.y -= 0.2
	var vertical := -jump
	var gravity := body.get_gravity().y
	if gravity <= 0.0:
		return {}
	var airborne := jump > 0.0
	var points := PackedVector2Array([origin])
	for index in MAX_STEPS:
		var elapsed := float(index) * STEP
		var dx := horizontal * STEP if elapsed >= delay else 0.0
		if dx != 0.0:
			var across := Vector2(dx, 0.0)
			if body.test_move(at, across, hit, 0.06):
				return {}
			at.origin += across
		vertical += gravity * STEP
		var motion := Vector2(0, vertical * STEP)
		if body.test_move(at, motion, hit, 0.06):
			if vertical < 0.0 or hit.get_normal().y > -0.65:
				return {}
			at.origin += hit.get_travel()
			if airborne and at.origin.distance_to(origin) >= 11.0:
				points.append(at.origin)
				return {"landing": at.origin, "elapsed": elapsed, "horizontal": horizontal, "jump": jump, "delay": delay, "points": points}
			if jump > 0.0 or elapsed > 0.40:
				return {}
			vertical = 0.0
		else:
			at.origin += motion
			airborne = true
		if at.origin.y > origin.y + max_drop + 0.5:
			return {}
		if index % 4 == 0:
			points.append(at.origin)
	return {}
