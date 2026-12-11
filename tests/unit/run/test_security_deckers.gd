extends GutTest
## Security deckers: on the alarm ladder, how they fight, what beating or
## losing to them does, and standing them down with blackmail.

var c: Career


func before_each():
	c = Career.new()


func _run(host_path := "res://data/host_kessler_mori.tres") -> RunState:
	var job := JobBoard.free_job(load(host_path))
	return RunState.new(job, c.decker, c.deck, Dice.new(5))


func test_data_points_at_real_people_and_hosts():
	for h in SecurityDeckers.data():
		assert_true(NetMap.HOSTS.has(StringName(h)), h)
		var p := String(SecurityDeckers.for_host(h).person)
		assert_false(Lore.person(p).is_empty(), p)
		var owner: String = {"registry": "deed_registry", "saint_heart": "wardens"}.get(h, "wardens" if h.begins_with("ruin_") else h)
		assert_eq(String(Lore.person(p).entity), owner)


func test_joins_the_alarm_ladder():
	var run := _run()
	SecurityDeckers.add_to(run, c)
	var spawned := []
	run.ic_spawned.connect(func(w): spawned.append(w))
	run.tally.add(14)
	assert_true(spawned.filter(func(w): return w.def.family == &"decker").is_empty())
	run.tally.add(1)
	var deckers := spawned.filter(func(w): return w.def.family == &"decker")
	assert_eq(deckers.size(), 1)
	assert_eq(deckers[0].def.person, "rafael_quintero")
	assert_eq(deckers[0].rating, run.host.ic_rating() + int(SecurityDeckers.for_host("kessler_mori").rating_bonus))


func test_bounty_brings_them_online_at_once():
	Intel.add_heat(c, "rustjaw", 9)
	var run := _run("res://data/host_rustjaw.tres")
	var spawned := []
	run.ic_spawned.connect(func(w): spawned.append(w))
	var line := SecurityDeckers.add_to(run, c)
	assert_string_contains(line, "Bounty")
	run.tally.add(1)
	assert_eq(spawned.filter(func(w): return w.def.family == &"decker").size(), 1)


func test_standing_down_keeps_them_offline():
	var sd := {"redline": c.runs}
	c.flags["stand_down"] = sd
	var run := _run("res://data/host_redline.tres")
	var line := SecurityDeckers.add_to(run, c)
	assert_string_contains(line, "standing down")
	var spawned := []
	run.ic_spawned.connect(func(w): spawned.append(w))
	run.tally.add(30)
	assert_true(spawned.filter(func(w): return w.def.family == &"decker").is_empty())


func test_decker_fights_with_attack_trace_and_lockdown():
	var run := _run()
	var def := SecurityDeckers.make_def("kessler_mori")
	var who := ICInstance.new(def, 6, &"entry")
	var fighters: Array[ICInstance] = [who]
	var enc := Encounter.new(Dice.new(3), c.decker, c.deck, run.host, run.tally, run.persona, run.body, fighters)
	var actions := []
	enc.resolved.connect(func(ev): if ev.actor is ICInstance: actions.append(ev.action))
	for i in 4:
		enc._decker_act(who)
	assert_has(actions, &"strike")
	assert_has(actions, &"trace")
	assert_has(actions, &"lockout")
	who.track.filled = who.track.boxes / 2
	enc._decker_act(who)
	assert_eq(actions[-1], &"repair")


func test_finished_trace_dumps_you_and_burns_you():
	var run := _run()
	var who := ICInstance.new(SecurityDeckers.make_def("kessler_mori"), 6, &"entry")
	who.trace = SecurityDeckers.TRACE_NEED - 1
	who.acts = 1          # next act is a trace
	var fighters: Array[ICInstance] = [who]
	var d := Dice.new()
	var faces: Array[int] = []
	for i in 6:
		faces.append(5)
	d.force_next(faces)
	run.encounter = Encounter.new(d, c.decker, c.deck, run.host, run.tally, run.persona, run.body, fighters)
	run.encounter.ended.connect(run._on_encounter_ended)
	run.encounter._decker_act(who)
	assert_eq(run.traced_by, "rafael_quintero")
	assert_true(run.ended)
	var p := Payout.apply(c, run.job, run, &"dumpshocked")
	assert_eq(Intel.heat(c, "kessler_mori"), SecurityDeckers.TRACED_HEAT - 0)
	assert_true(" ".join(p.lines).contains("traced"))


func test_beating_one_pays_in_reputation_and_they_remember():
	var run := _run()
	run.deckers_beaten.append("rafael_quintero")
	var p := Payout.apply(c, run.job, run, &"success")
	assert_gte(p.reputation, SecurityDeckers.BEAT_REP)
	assert_true(c.has_item("deckers_beaten", "rafael_quintero"))
	var run2 := _run()
	var spawned := []
	run2.ic_spawned.connect(func(w): spawned.append(w))
	SecurityDeckers.add_to(run2, c)
	run2.tally.add(12)
	assert_eq(spawned.filter(func(w): return w.def.family == &"decker").size(), 1, "logs in sooner next time")


func test_blackmail_can_make_them_stand_down():
	Intel.add_fact(c, "rafael_password", "t")
	assert_has(Intel.demands("rafael_password").map(func(d): return d.id), "stand_down")
	c.decker.data_brokerage = 6
	var d := Dice.new()
	var faces: Array[int] = []
	for i in Intel.pressure_pool(c, "rafael_password"):
		faces.append(5)
	for i in 10:
		faces.append(1)
	d.force_next(faces)
	var r := Intel.blackmail(c, "rafael_password", "stand_down", d)
	assert_eq(r.reaction, "paid")
	assert_true(SecurityDeckers.stands_down(c, "kessler_mori"))


func test_avatar_is_a_tagged_persona():
	var who := ICInstance.new(SecurityDeckers.make_def("rustjaw"), 5, &"entry")
	var av := ICAvatar.new()
	add_child_autofree(av)
	av.setup(who, Vector3.ZERO, &"junkyard")
	assert_not_null(av.find_child("Persona", true, false))
	assert_string_contains((av.find_child("Tag", true, false) as Label3D).text, "SECURITY DECKER")
