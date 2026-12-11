class_name Operations
extends RefCounted
## System operations: the decker's roll, the host's tally roll, and timing (rules sheet §5).

## download's base is per size unit.
const DEFS := {
	&"log_on": {"sub": &"gate", "prog": &"spoof", "base": 6.0, "label": "Log on"},
	&"analyze": {"sub": &"control", "prog": &"probe", "base": 8.0, "label": "Analyze host"},
	&"locate": {"sub": &"index", "prog": &"siphon", "base": 8.0, "label": "Locate file"},
	&"decrypt": {"sub": &"vault", "prog": &"breach", "base": 10.0, "label": "Decrypt file"},
	&"download": {"sub": &"vault", "prog": &"siphon", "base": 4.0, "label": "Download file"},
	&"log_off": {"sub": &"gate", "prog": &"spoof", "base": 4.0, "label": "Log off"},
	&"paydata": {"sub": &"index", "prog": &"siphon", "base": 3.0, "label": "Grab paydata"},
	&"dig": {"sub": &"control", "prog": &"probe", "base": 5.0, "label": "Dig for dirt"},
}
const CRIT_FAIL_TALLY := {&"log_on": 3}


static func hacking_pool(decker: DeckerDef, deck: DeckDef) -> int:
	return int(floor((decker.intelligence + deck.core) / 3.0))


static func target_number(op: StringName, deck: DeckDef, host: HostDef, wound_penalty: int, alert_mod: int) -> int:
	var d: Dictionary = DEFS[op]
	var tn := host.subsystem(d.sub) - int(floor(deck.program_rating(d.prog) / 2.0)) + wound_penalty + alert_mod
	return maxi(tn, 2)


static func resolve(op: StringName, dice: Dice, decker: DeckerDef, deck: DeckDef, host: HostDef,
		pool_spent: int, wound_penalty: int, alert_mod: int, size: int = 1, extra_dice: int = 0) -> OpResult:
	var d: Dictionary = DEFS[op]
	var r := OpResult.new()
	r.op = op
	var spent := Dice.clamp_pool_spend(pool_spent, hacking_pool(decker, deck))
	r.decker_roll = dice.roll(decker.computer + spent + extra_dice, target_number(op, deck, host, wound_penalty, alert_mod))
	r.host_roll = dice.roll(host.security_dice(), deck.detection())
	r.success = r.decker_roll.successes >= 1
	r.tally_added = r.host_roll.successes
	if r.decker_roll.critical_failure:
		r.tally_added += CRIT_FAIL_TALLY.get(op, 0)
	var base: float = d.base * (maxi(size, 1) if op == &"download" or op == &"paydata" else 1)
	r.duration = base if not r.success else maxf(1.0, base / r.decker_roll.successes)
	return r


## First visit to a node: the host rolls half its security dice against your Detection.
static func node_entry_roll(dice: Dice, deck: DeckDef, host: HostDef) -> RollResult:
	return dice.roll(int(floor(host.security_dice() / 2.0)), deck.detection())
