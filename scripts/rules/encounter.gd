class_name Encounter
extends RefCounted
## Turn-based fight with initiative passes (rules sheet §8). Real time is frozen while one runs.

signal turn_started(turn: int)
signal pass_started(pass_index: int)
signal actor_turn(actor: Variant)   # &"decker" or an ICInstance
signal log(text: String)
signal ended(outcome: StringName)   # &"cleared", &"jacked_out", &"persona_crashed", &"flatlined"
## Every resolved action, for the battle director: {actor: &"decker" or the
## ICInstance, action, target, hit, level (Damage.Level), boxes, crit,
## destroyed, crashed, roll (RollResult), text}.
signal resolved(event: Dictionary)

var dice: Dice
var decker: DeckerDef
var deck: DeckDef
var host: HostDef
var tally: SecurityTally
var persona: ConditionTrack
var body: ConditionTrack
var ic: Array[ICInstance] = []
var turn: int = 0
var pass_index: int = 0
var last_decker_roll: RollResult
var outcome: StringName = &""
var decker_score: int = 0
## Security deckers: whoever finished a trace on you, and those you beat.
var traced_by := ""
var trace_shield := 0
var deckers_beaten: Array[String] = []
var ic_scores: Array[int] = []

var _pool: int = 0
var _sequence: Array = []
var _waiting_for_decker := false


func _init(p_dice: Dice, p_decker: DeckerDef, p_deck: DeckDef, p_host: HostDef, p_tally: SecurityTally,
		p_persona: ConditionTrack, p_body: ConditionTrack, p_ic: Array[ICInstance]) -> void:
	dice = p_dice
	decker = p_decker
	deck = p_deck
	host = p_host
	tally = p_tally
	persona = p_persona
	body = p_body
	ic = p_ic
	for i in ic:
		if i.is_active():
			i.state = &"engaged"


static func decker_initiative(d: Dice, p_decker: DeckerDef, p_deck: DeckDef) -> int:
	var n := 1 + p_deck.response_boost + (1 if p_deck.hot else 0)
	var total := p_decker.reaction
	for i in n:
		total += d.d6()
	return total


static func ic_initiative(d: Dice, rating: int, grade: int) -> int:
	var total := rating
	for i in 1 + int(floor(grade / 2.0)):
		total += d.d6()
	return total


## Who acts, in order, over one turn. &"decker" or the IC's index. Decker wins ties.
static func action_sequence(p_decker_score: int, p_ic_scores: Array) -> Array:
	var seq := []
	var offset := 0
	while true:
		var acted := false
		var actors := []
		if p_decker_score - offset > 0:
			actors.append([p_decker_score - offset, 1, &"decker"])
		for i in p_ic_scores.size():
			if p_ic_scores[i] - offset > 0:
				actors.append([p_ic_scores[i] - offset, 0, i])
		if actors.is_empty():
			break
		actors.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] > b[1]))
		for a in actors:
			seq.append(a[2])
		offset += 10
	return seq


func pool_remaining() -> int:
	return _pool


func is_over() -> bool:
	return outcome != &""


func wound_penalty() -> int:
	return persona.wound_penalty() + body.wound_penalty()


func engaged_ic() -> Array[ICInstance]:
	var out: Array[ICInstance] = []
	for i in ic:
		if i.is_engaged():
			out.append(i)
	return out


func start() -> void:
	_new_turn()
	_advance()


## One decker action per pass: &"attack", &"evade", &"deceive", &"jack_out".
## True when it's your turn and the action has a legal target.
func can_act(action: StringName, target: ICInstance) -> bool:
	return not is_over() and _waiting_for_decker \
		and (action == &"jack_out" or engaged_ic().has(target))


func player_action(action: StringName, target: ICInstance, pool_spent: int) -> void:
	if is_over() or not _waiting_for_decker:
		return
	if action != &"jack_out" and not engaged_ic().has(target):
		log.emit("Pick a target that's still in the fight.")
		return   # still your turn; no pool spent
	_waiting_for_decker = false
	var spent := Dice.clamp_pool_spend(pool_spent, _pool)
	_pool -= spent
	match action:
		&"attack":
			_attack(target, spent)
		&"evade":
			_evade(target, spent)
		&"deceive":
			_deceive(target, spent)
		&"jack_out":
			_jack_out()
		_:
			push_error("Unknown encounter action %s" % action)
	if not is_over():
		_check_cleared()
	if not is_over():
		_advance()


func _new_turn() -> void:
	turn += 1
	_pool = Operations.hacking_pool(decker, deck)
	decker_score = decker_initiative(dice, decker, deck)
	ic_scores.clear()
	for i in ic:
		ic_scores.append(ic_initiative(dice, i.rating, host.grade))
	_sequence = action_sequence(decker_score, ic_scores)
	pass_index = 0
	log.emit("Turn %d: initiative decker %d, IC %s" % [turn, decker_score, str(ic_scores)])
	turn_started.emit(turn)


func _advance() -> void:
	var guard := 0
	while not is_over():
		guard += 1
		if guard > 1000:
			push_error("Encounter loop guard hit")
			return
		if _sequence.is_empty():
			_new_turn()
			if _sequence.is_empty():
				continue
		var actor = _sequence.pop_front()
		if actor is StringName and actor == &"decker":
			_waiting_for_decker = true
			actor_turn.emit(&"decker")
			return
		var who: ICInstance = ic[actor]
		if who.is_engaged():
			actor_turn.emit(who)
			_ic_act(who)


func _check_cleared() -> void:
	if engaged_ic().is_empty():
		_end(&"cleared")


func _end(p_outcome: StringName) -> void:
	if is_over():
		return
	outcome = p_outcome
	ended.emit(p_outcome)


func _decker_roll(pool: int, base_tn: int) -> RollResult:
	last_decker_roll = dice.roll(pool, base_tn + wound_penalty())
	return last_decker_roll


func _attack(target: ICInstance, spent: int) -> void:
	if target == null or not target.is_engaged():
		return
	var tn := target.rating + wound_penalty()
	var r := Damage.resolve_attack(dice, decker.computer + spent, tn, deck.program_rating(&"spike"),
		Damage.Level.MODERATE, 0, target.rating)
	last_decker_roll = r.attack_roll
	log.emit("Attack %s: %s → %s" % [target.def.display_name, r.attack_roll.describe(), Damage.NAMES[r.final_level]])
	target.track.apply(r.boxes)
	if target.track.is_full():
		target.state = &"destroyed"
		log.emit("%s destroyed" % target.def.display_name if target.def.family != &"decker" else "%s is thrown offline" % target.def.display_name)
		if target.def.family == &"decker":
			deckers_beaten.append(target.def.person)
	resolved.emit({"actor": &"decker", "action": &"attack", "target": target, "hit": r.boxes > 0, "level": r.final_level,
		"boxes": r.boxes, "crit": r.final_level >= Damage.Level.SERIOUS, "destroyed": target.state == &"destroyed",
		"roll": r.attack_roll, "text": Damage.NAMES[r.final_level]})


func _evade(target: ICInstance, spent: int) -> void:
	if target == null or not target.is_engaged():
		return
	var mine := _decker_roll(deck.evasion + spent, target.rating)
	var theirs := dice.roll(target.rating, deck.evasion)
	log.emit("Evade %s: %s vs %s" % [target.def.display_name, mine.describe(), theirs.describe()])
	var ok := mine.successes - theirs.successes >= 1
	if ok:
		target.state = &"lost_track"
	resolved.emit({"actor": &"decker", "action": &"evade", "target": target, "hit": ok, "crit": ok and mine.successes - theirs.successes >= 3,
		"roll": mine, "text": "EVADED" if ok else "CAUGHT"})


func _deceive(target: ICInstance, spent: int) -> void:
	if target == null or not target.is_engaged():
		return
	# A person sees through a fake far more easily than a program does.
	var r := _decker_roll(decker.computer + spent, target.rating + (3 if target.def.family == &"decker" else 0))
	log.emit("Deceive %s: %s" % [target.def.display_name, r.describe()])
	if r.critical_failure:
		tally.add(3)
	elif r.successes >= 1:
		target.state = &"deceived"
		tally.add(1)
	resolved.emit({"actor": &"decker", "action": &"deceive", "target": target, "hit": r.successes >= 1 and not r.critical_failure,
		"crit": r.critical_failure, "roll": r, "text": "DECEIVED" if r.successes >= 1 else ("BACKFIRE" if r.critical_failure else "SEEN THROUGH")})


func _jack_out() -> void:
	resolved.emit({"actor": &"decker", "action": &"jack_out", "target": null, "hit": true, "text": "JACKED OUT"})
	for i in engaged_ic():
		if i.def.family == &"lethal":
			log.emit("%s strikes as you jack out" % i.def.display_name)
			_ic_attack(i)
			if is_over():
				return
	_end(&"jacked_out")


func _ic_act(who: ICInstance) -> void:
	match who.def.family:
		&"decker":
			_decker_act(who)
		&"nuisance":
			var r := dice.roll(who.rating, deck.detection())
			log.emit("%s scans: %s" % [who.def.display_name, r.describe()])
			tally.add(r.successes)
			resolved.emit({"actor": who, "action": &"scan", "target": null, "hit": r.successes > 0, "roll": r,
				"text": "+%d TALLY" % r.successes if r.successes > 0 else "NOTHING"})
		_:
			_ic_attack(who)


## A security decker's turn: attack, trace, attack, lock the host down; and
## repair once when badly hurt.
func _decker_act(who: ICInstance) -> void:
	who.acts += 1
	if who.repairs > 0 and who.track.filled * 2 >= who.track.boxes:
		who.repairs -= 1
		var healed := mini(3, who.track.filled)
		who.track.filled -= healed
		log.emit("%s repairs %d boxes" % [who.def.display_name, healed])
		resolved.emit({"actor": who, "action": &"repair", "target": null, "hit": true, "boxes": healed, "text": "REPAIR +%d" % healed})
		return
	match who.acts % 4:
		1, 3:
			var r := Damage.resolve_attack(dice, who.rating, deck.evasion, who.rating, Damage.Level.MODERATE, deck.evasion, deck.armor)
			log.emit("%s attacks: %s → %s" % [who.def.display_name, r.attack_roll.describe(), Damage.NAMES[r.final_level]])
			persona.apply(r.boxes)
			resolved.emit({"actor": who, "action": &"strike", "target": null, "hit": r.boxes > 0, "level": r.final_level, "boxes": r.boxes,
				"crit": r.final_level >= Damage.Level.SERIOUS, "crashed": persona.is_full(), "roll": r.attack_roll, "text": Damage.NAMES[r.final_level]})
			if r.boxes > 0 and persona.is_full():
				_end(&"persona_crashed")
		2:
			var tr := dice.roll(who.rating, deck.mask + trace_shield)
			who.trace += tr.successes
			log.emit("%s traces you: %s (%d/%d)" % [who.def.display_name, tr.describe(), who.trace, SecurityDeckers.TRACE_NEED])
			resolved.emit({"actor": who, "action": &"trace", "target": null, "hit": tr.successes > 0, "roll": tr,
				"text": "TRACE %d/%d" % [mini(who.trace, SecurityDeckers.TRACE_NEED), SecurityDeckers.TRACE_NEED]})
			if who.trace >= SecurityDeckers.TRACE_NEED:
				traced_by = who.def.person
				_end(&"traced")
		0:
			tally.add(2)
			log.emit("%s locks the host down (+2 tally)" % who.def.display_name)
			resolved.emit({"actor": who, "action": &"lockout", "target": null, "hit": true, "text": "LOCKDOWN +2"})


func _ic_attack(who: ICInstance) -> void:
	var lethal := who.def.family == &"lethal"
	var base := Damage.Level.MODERATE
	if lethal:
		base = Damage.Level.MODERATE if deck.hot else Damage.Level.LIGHT
	var resist := decker.willpower if lethal else deck.armor
	var r := Damage.resolve_attack(dice, who.rating, deck.evasion, who.rating, base, deck.evasion, resist)
	log.emit("%s attacks: %s → %s" % [who.def.display_name, r.attack_roll.describe(), Damage.NAMES[r.final_level]])
	var track := body if lethal else persona
	track.apply(r.boxes)
	resolved.emit({"actor": who, "action": &"lethal" if lethal else &"strike", "target": null, "hit": r.boxes > 0,
		"level": r.final_level, "boxes": r.boxes, "crit": r.final_level >= Damage.Level.SERIOUS,
		"crashed": persona.is_full() or body.is_full(), "roll": r.attack_roll, "text": Damage.NAMES[r.final_level]})
	if r.boxes <= 0:
		return       # a miss never crashes you, however hurt you are
	if body.is_full():
		_end(&"flatlined")
	elif persona.is_full():
		_end(&"persona_crashed")
