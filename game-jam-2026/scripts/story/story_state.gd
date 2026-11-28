class_name StoryState
extends RefCounted
## The game's "memory" for the butterfly effect.
##
## Every future event has a chance from 0.0 to 1.0. Player actions nudge the
## chances up or down. Later levels ask happens("event") to roll the dice.
## It is a static class, so it survives scene changes and needs no autoload.
##
##   StoryState.nudge("kitten_helps", 0.5, "You fed the hungry kitten")
##   if StoryState.happens("kitten_helps"): ...
##
## Rules (from the team plan):
##  - A chance of ALWAYS_AT (80%) or more always happens.
##  - Never roll on something the player needs to finish a level.

const ALWAYS_AT := 0.8

## Starting chances. Add new events here (or just nudge a new name: it starts at 0).
const STARTING_ODDS := {
	"kitten_helps": 0.0,
	"extra_mice": 0.3,
	"fairy_helps": 0.2,
	"birds_help": 0.2,
	"rainbow_appears": 0.1,
	"happy_ending": 0.3,
}

## Who did the last action: &"ginger", &"human" or &"" (set by InteractionZone).
static var last_actor: StringName = &""

static var _odds: Dictionary = STARTING_ODDS.duplicate()
## Rewind-safe choices: id -> {"event", "amount"}. Setting the same id twice
## replaces it instead of adding up, so rewinding and redoing can't double it.
static var _choices: Dictionary = {}
## Recap lines in order: [id, line] ("" id = a plain nudge).
static var _log: Array = []
static var _rolled: Dictionary = {}          # event -> bool, so a roll gives the same answer all game
static var _level_recap_start := 0
static var _level_id := ""
static var _snapshot := {}


## Change an event's chance. amount is -1.0..1.0 (0.2 = +20%).
## recap_line is shown on the "Because of you..." screen. Leave empty to hide it.
static func nudge(event: String, amount: float, recap_line: String = "") -> void:
	_odds[event] = clampf(float(_odds.get(event, 0.0)) + amount, 0.0, 1.0)
	_rolled.erase(event)
	if recap_line != "":
		_log.append(["", recap_line])


## Like nudge(), but remembered under an id: calling it again with the same id
## replaces the old value. StoryNudge uses this so rewinding (T) stays correct.
static func set_choice(id: String, event: String, amount: float, recap_line: String = "") -> void:
	clear_choice(id)
	_choices[id] = {"event": event, "amount": amount}
	_rolled.erase(event)
	if recap_line != "":
		_log.append([id, recap_line])


## Undo a choice (e.g. the player rewound time to before it happened).
static func clear_choice(id: String) -> void:
	if _choices.has(id):
		_rolled.erase(_choices[id].event)
		_choices.erase(id)
	_log = _log.filter(func(entry): return entry[0] != id)


static func has_choice(id: String) -> bool:
	return _choices.has(id)


## Current chance of an event, 0.0..1.0.
static func chance(event: String) -> float:
	var c := float(_odds.get(event, 0.0))
	for choice in _choices.values():
		if choice.event == event:
			c += choice.amount
	return clampf(c, 0.0, 1.0)


## Roll the dice for an event. The first roll is remembered, so asking again
## gives the same answer (until the event is nudged again).
static func happens(event: String) -> bool:
	if not _rolled.has(event):
		var c := chance(event)
		_rolled[event] = c >= ALWAYS_AT or randf() < c
	return _rolled[event]


## All "Because of you..." lines this game.
static func recap() -> Array[String]:
	var lines: Array[String] = []
	for entry in _log:
		lines.append(entry[1])
	return lines


## Only the lines added in the current level (for the end-of-level recap).
static func level_recap() -> Array[String]:
	return recap().slice(_level_recap_start)


## Called by StoryLevelStart when a level loads. Restarting the same level
## undoes that attempt's nudges, so dying and retrying doesn't stack them.
static func begin_level(level_id: String) -> void:
	if level_id == _level_id and not _snapshot.is_empty():
		_odds = _snapshot.odds.duplicate()
		_choices = _snapshot.choices.duplicate(true)
		_rolled = _snapshot.rolled.duplicate()
		_log = _snapshot.log.duplicate(true)
	else:
		_level_id = level_id
		_snapshot = {"odds": _odds.duplicate(), "choices": _choices.duplicate(true), "rolled": _rolled.duplicate(), "log": _log.duplicate(true)}
	_level_recap_start = _log.size()
	last_actor = &""


## New game: forget everything.
static func reset_all() -> void:
	_odds = STARTING_ODDS.duplicate()
	_choices.clear()
	_rolled.clear()
	_log.clear()
	_snapshot = {}
	_level_id = ""
	_level_recap_start = 0
	last_actor = &""


## Text dump for debugging: print(StoryState.debug_text())
static func debug_text() -> String:
	var lines: Array[String] = []
	var events := _odds.keys()
	for choice in _choices.values():
		if not events.has(choice.event): events.append(choice.event)
	for e in events:
		lines.append("%s: %d%%" % [e, roundi(chance(e) * 100)])
	return "\n".join(lines)
