class_name SecurityTally
extends RefCounted
## The host's running suspicion. Crossing a threshold fires its sheet event (rules sheet §5).

signal event_fired(event: TallyEvent)

const ALERT_MODS := {&"none": 0, &"passive": 2, &"active": 4}

var value: int = 0
var alert: StringName = &"none"
var shutdown_triggered: bool = false
var _sheet: Array[TallyEvent] = []
var _next: int = 0


func _init(sheet: Array[TallyEvent]) -> void:
	_sheet = sheet.duplicate()
	_sheet.sort_custom(func(a, b): return a.at < b.at)


## Adds an event to the sheet mid-run (a security decker logging in). If the
## tally is already past it, it fires straight away.
func insert(e: TallyEvent) -> void:
	_sheet.append(e)
	var fired := _sheet.slice(0, _next)
	var rest := _sheet.slice(_next)
	rest.sort_custom(func(a, b): return a.at < b.at)
	_sheet.assign(fired + rest)
	while _next < _sheet.size() and _sheet[_next].at <= value:
		var ev := _sheet[_next]
		_next += 1
		_apply(ev)
		event_fired.emit(ev)


## What crossing an event does to the tally itself (alerts, shutdown).
func _apply(e: TallyEvent) -> void:
	match e.kind:
		&"passive_alert":
			if alert == &"none":
				alert = &"passive"
		&"active_alert":
			alert = &"active"
		&"shutdown":
			shutdown_triggered = true


## Adds points; returns every newly crossed event, in sheet order, and emits each.
func add(points: int) -> Array[TallyEvent]:
	var fired: Array[TallyEvent] = []
	if points <= 0:
		return fired
	value += points
	while _next < _sheet.size() and _sheet[_next].at <= value:
		var e := _sheet[_next]
		_next += 1
		_apply(e)
		fired.append(e)
	for e in fired:
		event_fired.emit(e)
	return fired


func alert_modifier() -> int:
	return ALERT_MODS[alert]


## Points until the shutdown event, for the flood effect's ratio. 0 when none.
func shutdown_at() -> int:
	for e in _sheet:
		if e.kind == &"shutdown":
			return e.at
	return 0
