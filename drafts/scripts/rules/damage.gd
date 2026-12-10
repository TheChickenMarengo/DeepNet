class_name Damage
extends RefCounted
## Staged damage (rules sheet §6).

enum Level { NONE, LIGHT, MODERATE, SERIOUS, DEADLY }
const BOXES := {Level.NONE: 0, Level.LIGHT: 1, Level.MODERATE: 3, Level.SERIOUS: 6, Level.DEADLY: 10}
const NAMES := {Level.NONE: "none", Level.LIGHT: "Light", Level.MODERATE: "Moderate", Level.SERIOUS: "Serious", Level.DEADLY: "Deadly"}


static func stage(level: int, steps: int) -> int:
	return clampi(level + steps, Level.NONE, Level.DEADLY)


## Steps 1–4 of rules sheet §6. evasion_pool 0 means the defender cannot dodge.
static func resolve_attack(dice: Dice, attack_pool: int, attack_tn: int, power: int, base: int,
		evasion_pool: int, resist_pool: int) -> AttackResult:
	var r := AttackResult.new()
	r.attack_roll = dice.roll(attack_pool, attack_tn)
	if r.attack_roll.successes == 0:
		return r
	r.evasion_roll = dice.roll(evasion_pool, power)
	var net := r.attack_roll.successes - r.evasion_roll.successes
	if net <= 0:
		return r
	r.hit = true
	var level := stage(base, int(floor(net / 2.0)))
	r.resist_roll = dice.roll(resist_pool, power)
	level = stage(level, -int(floor(r.resist_roll.successes / 2.0)))
	r.final_level = level
	r.boxes = BOXES[level]
	return r


static func dumpshock(dice: Dice, willpower: int, hot: bool, grade: int) -> AttackResult:
	var r := AttackResult.new()
	r.hit = true
	var power := grade * 2
	r.resist_roll = dice.roll(willpower, power)
	var base := Level.SERIOUS if hot else Level.MODERATE
	r.final_level = stage(base, -int(floor(r.resist_roll.successes / 2.0)))
	r.boxes = BOXES[r.final_level]
	return r
