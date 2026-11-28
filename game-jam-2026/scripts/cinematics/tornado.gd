extends Node2D

const BREAK_SOUND = preload("res://assets/sounds/explosion.wav")
const DURATION := 8.4
const STRIKE := 4.1
const MIX_RATE := 16000

var _clock := -1.0
var _extent := Vector2.ZERO
var _house := Vector2.ZERO
var _unit := 1.0
var _thunder_played := false
var _break_played := false
@onready var _wind: AudioStreamPlayer = $Wind
@onready var _thunder: AudioStreamPlayer = $Thunder
@onready var _break: AudioStreamPlayer = $Break

func _ready() -> void:
	_wind.stream = _rumble(2.0, true)
	_thunder.stream = _rumble(0.95, false)
	_break.stream = BREAK_SOUND

func intensity(time: float) -> float:
	return smoothstep(0.0, 3.7, time) * (1.0 - smoothstep(5.0, DURATION, time))

func funnel_at(time: float, extent: Vector2, house: Vector2, unit: float) -> Vector2:
	var approach := smoothstep(1.4, STRIKE, time)
	var departure := smoothstep(4.65, 7.2, time)
	return Vector2(lerpf(extent.x + 28.0 * unit, house.x - 7.0 * unit, approach) - departure * (house.x + 95.0 * unit), house.y - 4.0 * unit)

func stop_audio() -> void:
	for sound in [_wind, _thunder, _break]:
		sound.stop()

func present(time: float, extent: Vector2, house: Vector2, unit: float) -> void:
	_clock = time
	_extent = extent
	_house = house
	_unit = maxf(unit, 0.1)
	if time >= 0.0 and time < DURATION:
		if not _wind.playing:
			_wind.play()
		_wind.volume_db = lerpf(-48.0, -25.0, intensity(time))
		if time > 0.8 and not _thunder_played:
			_thunder_played = true
			_thunder.play()
		if time >= STRIKE and not _break_played:
			_break_played = true
			_break.play()
	elif _wind.playing:
		_wind.stop()
	queue_redraw()

func _draw() -> void:
	if _clock < 0.0 or _clock >= DURATION:
		return
	var gust := intensity(_clock)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _unit)
	var screen := _extent / _unit
	for i in 5:
		var drift := fposmod(i * 121.0 - _clock * (11.0 + i * 4.0), screen.x + 190.0) - 95.0
		var cloud := Vector2(drift, 16.0 + i % 3 * 16.0)
		var tone := Color(0.13, 0.16, 0.25, gust * 0.55)
		for row in 5:
			draw_rect(Rect2((cloud + Vector2(row * 3, row * 3)).round(), Vector2(92 - row * 7, 5)), tone)
	for i in 38:
		var x := fposmod(i * 37.0 - _clock * (76.0 + (i % 4) * 21.0), screen.x + 35.0)
		var y := fposmod(i * 23.0 - _clock * 9.0, maxf(1.0, _house.y / _unit))
		var point := Vector2(x, y).round()
		draw_line(point, point + Vector2(5 + i % 12, -2), Color(0.72, 0.75, 0.77, gust * 0.32))

	var strength := smoothstep(1.35, 2.2, _clock) * (1.0 - smoothstep(6.1, 7.5, _clock))
	if strength <= 0.0:
		return
	var foot := funnel_at(_clock, _extent, _house, _unit) / _unit
	for row in 39:
		var height := float(row) / 38.0
		var half := lerpf(28.0, 4.5, pow(height, 0.74))
		var bend := sin(height * 6.8 + _clock * 3.2) * (5.0 - height * 4.0) - (1.0 - height) * 12.0
		var at := (foot + Vector2(-half + bend, (height - 1.0) * 114.0)).round()
		var stripe := 0.5 + 0.5 * sin(_clock * 9.0 - height * 28.0)
		var gray := lerpf(0.27, 0.49, stripe)
		draw_rect(Rect2(at, Vector2(roundf(half * 2), 3)), Color(gray * 0.89, gray * 0.96, gray, strength * 0.91))
		draw_rect(Rect2(at + Vector2(roundf(half * 0.4), 0), Vector2(roundf(half * 0.4), 2)), Color(0.72, 0.73, 0.78, strength * stripe * 0.32))
	for i in 32:
		var lift := fposmod(float(i) / 32.0 + _clock * (0.55 + float(i % 3) * 0.1), 1.0)
		var angle := _clock * (9.0 + float(i % 4)) + i * 0.72
		var at := foot + Vector2(cos(angle) * (10.0 + lift * 27.0), -lift * 115.0 + sin(angle) * 4.0)
		var tint := Color(0.67, 0.61, 0.52, strength * 0.75) if i % 4 == 0 else Color(0.77, 0.77, 0.80, strength * 0.42)
		draw_rect(Rect2(at.round(), Vector2(2 + i % 3, 1 + i % 2)), tint)
	draw_set_transform(Vector2.ZERO)

func _rumble(seconds: float, loop: bool) -> AudioStreamWAV:
	var count := int(seconds * MIX_RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 1940
	var low := 0.0
	for i in count:
		var t := float(i) / MIX_RATE
		var progress := t / seconds
		low = lerpf(low, random.randf_range(-1, 1), 0.035 if loop else 0.018)
		var envelope := smoothstep(0.0, 0.10, progress) * (1.0 - smoothstep(0.78 if loop else 0.14, 1.0, progress))
		var wave := low * 0.66 + sin(TAU * (32.0 * t - 2.0 * t * t)) * (0.05 if loop else 0.19)
		bytes.encode_s16(i * 2, roundi(clampf(wave * envelope, -1.0, 1.0) * 32767))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = MIX_RATE
	sound.data = bytes
	if loop:
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = count
	return sound
