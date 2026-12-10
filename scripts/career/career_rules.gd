class_name CareerRules
extends RefCounted
## The career numbers from rules sheet §10 (v1.3, approved), in one place.

const START_CREDITS := 500
const ATTRIBUTE_POINTS := 10       # Reaction, Intelligence, Willpower start at 1
const SKILL_POINTS := 10           # Computer, Electronics, Data Brokerage start at 0
const CREATION_MAX := 6
const ATTRIBUTES := [&"reaction", &"intelligence", &"willpower"]
const SKILLS := [&"computer", &"electronics", &"data_brokerage"]
const RATING_MAX := 12
const PAY_PER_GRADE := 600
const CLEAN_BONUS := 0.25
const HEIST_VALUE_PER_GRADE := 500
const FENCE_CUT := 0.60
const BROKERAGE_BONUS := 0.05      # per Data Brokerage point
const PAYDATA_PER_GRADE := 150
const ELECTRONICS_DISCOUNT := 0.10 # per point, on repairs and deck upgrades
const HEAL_PER_BOX := 100
const REPAIR_PER_BOX := 50
const REP_FAILED := -2
const REP_DUMPSHOCK := -3

## Starting decks: all Core 6, the same hacking programs plus Overclock.
const DECKS := {
	&"balanced": {"label": "Balanced", "armor": 3, "evasion": 4, "mask": 4, "sensors": 3,
		"blurb": "Today's pre-made deck. Good at everything, great at nothing."},
	&"ghost": {"label": "Ghost", "armor": 2, "evasion": 3, "mask": 6, "sensors": 4,
		"blurb": "Hard to notice, fragile in a fight."},
	&"bruiser": {"label": "Bruiser", "armor": 5, "evasion": 5, "mask": 2, "sensors": 3,
		"blurb": "Easy to notice, tough in a fight."},
}


const RIVAL_BONUS := 0.25          # "another crew is hitting it tonight"
const RIVAL_START_TALLY := 4
const NOISY_CLEAN_JOB := 0.5       # "the client wants it clean" and you weren't


static func job_pay(job: JobDef, clean: bool) -> int:
	if job.free or job.heist:
		return 0
	var base := job.pay if job.pay > 0 else PAY_PER_GRADE * job.host.grade
	var mult := 1.0 + CLEAN_BONUS if clean else 1.0
	match job.complication_id:
		&"clean":
			if not clean:
				mult = NOISY_CLEAN_JOB
		&"rival":
			mult *= 1.0 + RIVAL_BONUS
	return int(round(base * mult))


static func job_karma(job: JobDef, clean: bool) -> int:
	var k := job.karma if job.karma >= 0 else job.host.grade + 1
	return k + (1 if clean else 0)


static func min_reputation(job: JobDef) -> int:
	return job.min_reputation if job.min_reputation >= 0 else (job.host.grade - 1) * 5


static func heist_value(grade: int, size: int) -> int:
	return HEIST_VALUE_PER_GRADE * grade * clampi(size, 1, 3)


static func fence_price(grade: int, size: int, data_brokerage: int) -> int:
	return int(round(heist_value(grade, size) * (FENCE_CUT + BROKERAGE_BONUS * data_brokerage)))


static func paydata_value(grade: int, units: int) -> int:
	return PAYDATA_PER_GRADE * grade * units


static func skill_cost(new_rating: int) -> int:
	return new_rating * 2


static func attribute_cost(new_rating: int) -> int:
	return new_rating * 3


static func program_price(rating: int) -> int:
	return rating * rating * 100


static func upgrade_price(from_rating: int, to_rating: int) -> int:
	return program_price(to_rating) - program_price(from_rating)


static func discount(electronics: int) -> float:
	return clampf(1.0 - ELECTRONICS_DISCOUNT * electronics, 0.4, 1.0)


static func core_price(new_core: int, electronics := 0) -> int:
	return int(round(new_core * new_core * 150 * discount(electronics)))


static func stat_price(new_rating: int, electronics := 0) -> int:
	return int(round(new_rating * 500 * discount(electronics)))


static func heal_price(boxes: int) -> int:
	return boxes * HEAL_PER_BOX


static func repair_price(boxes: int, electronics := 0) -> int:
	return int(round(boxes * REPAIR_PER_BOX * discount(electronics)))


## Empty when a new decker is legal; one message per problem.
static func validate_creation(d: DeckerDef) -> PackedStringArray:
	var errors := PackedStringArray()
	var attr_used := 0
	for a in ATTRIBUTES:
		var v: int = d.get(a)
		if v < 1 or v > CREATION_MAX:
			errors.append("%s must be 1–%d" % [String(a).capitalize(), CREATION_MAX])
		attr_used += v - 1
	if attr_used > ATTRIBUTE_POINTS:
		errors.append("Attributes use %d of %d points" % [attr_used, ATTRIBUTE_POINTS])
	var skill_used := 0
	for s in SKILLS:
		var v: int = d.get(s)
		if v < 0 or v > CREATION_MAX:
			errors.append("%s must be 0–%d" % [String(s).capitalize(), CREATION_MAX])
		skill_used += v
	if skill_used > SKILL_POINTS:
		errors.append("Skills use %d of %d points" % [skill_used, SKILL_POINTS])
	return errors


static func points_left(d: DeckerDef) -> Vector2i:
	var a := ATTRIBUTE_POINTS
	for k in ATTRIBUTES:
		a -= int(d.get(k)) - 1
	var s := SKILL_POINTS
	for k in SKILLS:
		s -= int(d.get(k))
	return Vector2i(a, s)


## The milestone 1 decker: Computer 5, Reaction 4, Intelligence 5, Willpower 4.
static func recommended_decker() -> DeckerDef:
	var d := DeckerDef.new()
	d.computer = 5
	d.reaction = 4
	d.intelligence = 5
	d.willpower = 4
	d.electronics = 2
	d.data_brokerage = 3
	return d


static func starting_deck(kind: StringName) -> DeckDef:
	var base: DeckDef = (load("res://data/deck_premade.tres") as DeckDef).duplicate(true)
	var spec: Dictionary = DECKS.get(kind, DECKS[&"balanced"])
	base.armor = spec.armor
	base.evasion = spec.evasion
	base.mask = spec.mask
	base.sensors = spec.sensors
	return base
