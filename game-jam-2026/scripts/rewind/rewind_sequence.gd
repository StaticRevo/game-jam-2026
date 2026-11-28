extends RefCounted
## A sequence of timed steps. Each step can animate several properties in parallel.
## Definitions remain immutable once started. Snapshots only need the playhead.

var steps: Array = []
var index := 0
var elapsed := 0.0

static func track(target: Object, property: NodePath, end: Variant, duration: float,
		transition := Tween.TRANS_LINEAR, ease_type := Tween.EASE_IN) -> Dictionary:
	return {"target": target, "property": property, "from": target.get_indexed(property),
		"to": end, "duration": duration, "transition": transition, "ease": ease_type}

static func step(duration: float, tracks: Array = [], enter := Callable(),
		exit := Callable()) -> Dictionary:
	return {"duration": maxf(0.0, duration), "tracks": tracks, "enter": enter, "exit": exit}

func start(definition: Array) -> void:
	steps = definition
	index = 0
	elapsed = 0.0
	if is_running():
		_call(steps[0].enter)

func is_running() -> bool:
	return index < steps.size()

func advance(delta: float) -> bool:
	if not is_running():
		return false
	while is_running():
		var current: Dictionary = steps[index]
		var spent := minf(delta, float(current.duration) - elapsed)
		elapsed += spent
		delta -= spent
		for animation in current.tracks:
			if is_instance_valid(animation.target):
				var duration: float = animation.duration
				var value: Variant = animation.to
				if duration > 0.0 and elapsed < duration:
					value = Tween.interpolate_value(animation.from, animation.to - animation.from,
						elapsed, duration, animation.transition, animation.ease)
				animation.target.set_indexed(animation.property, value)
		if elapsed < float(current.duration):
			return false
		_call(current.exit)
		index += 1
		elapsed = 0.0
		if is_running():
			_call(steps[index].enter)
			if delta <= 0.0 and float(steps[index].duration) > 0.0:
				return false
	return true

func capture() -> Array:
	return [steps, index, elapsed]

func restore(state: Array) -> void:
	steps = state[0]
	index = state[1]
	elapsed = state[2]

static func _call(action: Callable) -> void:
	if action.is_valid():
		action.call()
