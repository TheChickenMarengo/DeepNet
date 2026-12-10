class_name MovePrograms
extends RefCounted
## Movement programs (rules sheet §3a, v1.1 draft): numbers and the host test.

## duration(r) = base + per_rating × r; cooldown in seconds; loud = alerts IC.
const DEFS := {
	&"blink": {label = "Blink", base = 0.0, per = 0.0, cooldown = 6.0, loud = true},
	&"overclock": {label = "Overclock", base = 2.0, per = 0.5, cooldown = 12.0, loud = true},
	&"gravity": {label = "Gravity Hack", base = 4.0, per = 1.0, cooldown = 12.0, loud = false},
	&"wallwalker": {label = "Wallwalker", base = 3.0, per = 1.0, cooldown = 12.0, loud = false},
	&"tether": {label = "Tether", base = 0.0, per = 0.0, cooldown = 5.0, loud = false},
	&"railrider": {label = "Rail Rider", base = 5.0, per = 1.0, cooldown = 10.0, loud = true},
}
const NOTICED_TALLY := 2


static func is_movement(id: StringName) -> bool:
	return DEFS.has(id)


static func label(id: StringName) -> String:
	return DEFS[id].label if DEFS.has(id) else String(id)


static func duration(id: StringName, rating: int) -> float:
	var d: Dictionary = DEFS[id]
	return d.base + d.per * rating


static func cooldown(id: StringName) -> float:
	return DEFS[id].cooldown


static func is_loud(id: StringName) -> bool:
	return DEFS[id].loud


static func blink_distance(rating: int) -> float:
	return 3.0 + rating


static func speed_multiplier(rating: int) -> float:
	return 1.2 + 0.05 * rating


static func jump_multiplier(rating: int) -> float:
	return 1.2 + 0.05 * rating


static func tether_range(rating: int) -> float:
	return 10.0 + 2.0 * rating


## Host Control − floor(rating ÷ 2) + wounds + alert, at least 2.
static func target_number(id: StringName, deck: DeckDef, host: HostDef, wound_penalty: int, alert_mod: int) -> int:
	var rating := deck.program_rating(id)
	return maxi(2, host.subsystem(&"control") - rating / 2 + wound_penalty + alert_mod)


static func resolve(id: StringName, dice: Dice, deck: DeckDef, host: HostDef, wound_penalty: int, alert_mod: int) -> MoveResult:
	var r := MoveResult.new()
	r.program = id
	r.rating = deck.program_rating(id)
	if not is_movement(id) or r.rating <= 0:
		return r
	r.roll = dice.roll(r.rating, target_number(id, deck, host, wound_penalty, alert_mod))
	r.ran = not r.roll.critical_failure
	if r.roll.successes == 0:
		r.tally_added = NOTICED_TALLY
	return r
