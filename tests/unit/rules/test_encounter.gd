extends GutTest

var decker: DeckerDef
var deck: DeckDef
var host: HostDef
var tally: SecurityTally
var persona: ConditionTrack
var body: ConditionTrack

func before_each():
	decker = load("res://data/decker_premade.tres")
	deck = load("res://data/deck_premade.tres")
	host = load("res://data/host_kessler_mori.tres")
	tally = SecurityTally.new(host.tally_sheet)
	persona = ConditionTrack.new(10)
	body = ConditionTrack.new(10)

func _ic(id: String) -> ICInstance:
	return ICInstance.new(load("res://data/ic_%s.tres" % id), host.ic_rating(), &"nave")

func _enc(ic: Array[ICInstance], forced: Array[int]) -> Encounter:
	var d := Dice.new(1)
	d.force_next(forced)
	return Encounter.new(d, decker, deck, host, tally, persona, body, ic)

func _ones(n: int) -> Array[int]:
	var a: Array[int] = []
	for i in n:
		a.append(1)
	return a

func test_decker_initiative_dice_count():
	var d := Dice.new(1)
	d.force_next([1, 1])
	assert_eq(Encounter.decker_initiative(d, decker, deck), 6)   # 4 + 2d6
	var hot: DeckDef = deck.duplicate(true)
	hot.hot = true
	d.force_next([1, 1, 1])
	assert_eq(Encounter.decker_initiative(d, decker, hot), 7)    # 4 + 3d6

func test_ic_initiative():
	var d := Dice.new(1)
	d.force_next([1, 1])
	assert_eq(Encounter.ic_initiative(d, 5, 3), 7)               # 5 + 2d6 (v1.2)

func test_passes_drop_by_ten():
	assert_eq(Encounter.action_sequence(23, [12]), [&"decker", 0, &"decker", 0, &"decker"])

func test_tie_decker_first():
	assert_eq(Encounter.action_sequence(10, [10]), [&"decker", 0])

func test_zero_scores_act_never():
	assert_eq(Encounter.action_sequence(0, [0]), [])

func test_pool_refreshes_each_turn():
	var w := _ic("watcher")
	var e := _enc([w], _ones(60))
	watch_signals(e)
	e.start()
	assert_eq(e.pool_remaining(), 3)
	e.player_action(&"attack", w, 3)
	assert_signal_emitted(e, "turn_started")
	assert_eq(e.turn, 2)
	assert_eq(e.pool_remaining(), 3)

func test_attack_destroys_ic():
	var w := _ic("watcher")
	var e := _enc([w], [6, 6, 1, 1, 5, 5, 5, 5, 5, 1, 1, 1, 1, 1] as Array[int])
	watch_signals(e)
	e.start()
	e.player_action(&"attack", w, 0)
	assert_eq(w.state, &"destroyed")
	assert_signal_emitted_with_parameters(e, "ended", [&"cleared"])

func test_watcher_adds_tally_on_its_pass():
	var w := _ic("watcher")
	var vals: Array[int] = [1, 1, 1, 1, 5, 5, 1, 1, 1]
	var e := _enc([w], vals)
	e.start()
	assert_eq(tally.value, 2)

func test_deceive_success_adds_one_tally_and_releases_ic():
	var w := _ic("watcher")
	var e := _enc([w], [6, 6, 1, 1, 5, 1, 1, 1, 1] as Array[int])
	watch_signals(e)
	e.start()
	e.player_action(&"deceive", w, 0)
	assert_eq(w.state, &"deceived")
	assert_eq(tally.value, 1)
	assert_signal_emitted_with_parameters(e, "ended", [&"cleared"])

func test_evade_sets_lost_track():
	var w := _ic("watcher")
	var vals: Array[int] = [6, 6, 1, 1, 5, 5, 1, 1, 1, 1, 1, 1, 1]
	var e := _enc([w], vals)
	e.start()
	e.player_action(&"evade", w, 0)
	assert_eq(w.state, &"lost_track")

func test_jack_out_with_neuroburn_takes_free_attack():
	var n := _ic("neuroburn")
	var vals: Array[int] = [6, 6, 1, 1, 5, 5, 5, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
	var e := _enc([n], vals)
	watch_signals(e)
	e.start()
	e.player_action(&"jack_out", null, 0)
	assert_eq(body.filled, 3)
	assert_signal_emitted_with_parameters(e, "ended", [&"jacked_out"])

func test_jack_out_free_attack_can_flatline():
	body.apply(9)
	var n := _ic("neuroburn")
	var vals: Array[int] = [6, 6, 1, 1, 5, 5, 5, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
	var e := _enc([n], vals)
	watch_signals(e)
	e.start()
	e.player_action(&"jack_out", null, 0)
	assert_signal_emitted_with_parameters(e, "ended", [&"flatlined"])

func test_jack_out_without_lethal_ic_is_free():
	var s := _ic("shredder")
	var e := _enc([s], [6, 6, 1, 1] as Array[int])
	watch_signals(e)
	e.start()
	e.player_action(&"jack_out", null, 0)
	assert_eq(persona.filled, 0)
	assert_signal_emitted_with_parameters(e, "ended", [&"jacked_out"])

func test_persona_full_ends_crashed():
	var s := _ic("shredder")
	var vals: Array[int] = [1, 1, 1, 1, 5, 5, 5, 5, 5, 1, 1, 1, 1, 1, 1, 1]
	var e := _enc([s], vals)
	watch_signals(e)
	e.start()
	assert_true(persona.is_full())
	assert_signal_emitted_with_parameters(e, "ended", [&"persona_crashed"])

func test_wound_penalty_raises_tns():
	persona.apply(3)
	body.apply(3)
	var w := _ic("watcher")
	var e := _enc([w], _ones(40))
	e.start()
	e.player_action(&"attack", w, 0)
	assert_eq(e.last_decker_roll.tn, 7)

func test_invalid_target_keeps_turn_and_pool():
	# Initiative: you 4 + [6, 6] = 16, Shredder 10 + [1, 1] = 12, so you act first.
	var enc := _enc([_ic("shredder")] as Array[ICInstance], [6, 6, 1, 1] as Array[int])
	enc.start()
	assert_true(enc._waiting_for_decker)
	var before := enc.pool_remaining()
	enc.player_action(&"attack", null, 2)
	assert_eq(enc.pool_remaining(), before)
	assert_true(enc._waiting_for_decker)

func test_resolved_events_describe_each_action():
	var events := []
	var d := Dice.new(4)
	var t := SecurityTally.new(load("res://data/host_kessler_mori.tres").tally_sheet)
	var w := ICInstance.new(load("res://data/ic_shredder.tres"), 5, &"entry")
	var e := Encounter.new(d, load("res://data/decker_premade.tres"), load("res://data/deck_premade.tres"),
		load("res://data/host_kessler_mori.tres"), t, ConditionTrack.new(10), ConditionTrack.new(10), [w] as Array[ICInstance])
	e.resolved.connect(func(ev): events.append(ev))
	e.start()
	for i in 6:
		if e.is_over():
			break
		e.player_action(&"attack", w, 0)
	assert_gt(events.size(), 0)
	var mine := events.filter(func(ev): return ev.actor is StringName and ev.action == &"attack")
	assert_gt(mine.size(), 0)
	for ev in mine:
		assert_true(ev.has("level") and ev.has("roll") and ev.has("destroyed"))
	var theirs := events.filter(func(ev): return ev.actor is ICInstance)
	for ev in theirs:
		assert_eq(ev.action, &"strike")

func test_a_miss_never_crashes_a_full_persona():
	var p := ConditionTrack.new(10)
	p.apply(10)
	var w := ICInstance.new(load("res://data/ic_shredder.tres"), 1, &"entry")
	var d := Dice.new(1)
	var e := Encounter.new(d, load("res://data/decker_premade.tres"), load("res://data/deck_premade.tres"),
		load("res://data/host_kessler_mori.tres"), SecurityTally.new(load("res://data/host_kessler_mori.tres").tally_sheet),
		p, ConditionTrack.new(10), [w] as Array[ICInstance])
	d.force_next([1] as Array[int])      # rating-1 IC rolls a 1: a miss
	e._ic_attack(w)
	assert_ne(e.outcome, &"persona_crashed")
