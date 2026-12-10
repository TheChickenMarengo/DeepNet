extends SceneTree
## Balance check (rules sheet v1.2): plays RUNS rules-level runs of the Halvorsen
## job and prints the win rate. POLICY = deceive | attack | mixed | evade (how
## IC are handled); ANALYZE=1 also analyzes the host. IC in your room always
## find you, so it is a little harsher than real play.
## HOST=res://data/host_x.tres picks another host (a size-2 encrypted job).
## CAREER=1 plays whole careers instead: 10 jobs each, always the best job
## on offer, healing when affordable (rules sheet §10 numbers).
## godot --headless -s tools/balance_sim.gd
var outcomes := {}
var tallies := []
var encounters := 0

func _initialize():
	var runs := int(OS.get_environment("RUNS")) if OS.get_environment("RUNS") != "" else 2000
	var policy := OS.get_environment("POLICY") if OS.get_environment("POLICY") != "" else "deceive"
	var analyze := OS.get_environment("ANALYZE") == "1"
	if OS.get_environment("CAREER") == "1":
		_careers(runs, policy)
		quit()
		return
	var job: JobDef = load("res://data/job_halvorsen_ledger.tres")
	if OS.get_environment("HOST") != "":
		# HOST=res://data/host_x.tres: a size-2 encrypted job on that host.
		var h: HostDef = load(OS.get_environment("HOST"))
		job = JobDef.new()
		job.host = h
		job.file_node = h.vault_node()
		job.file_size = 2
		job.encrypted = true
	var decker := load("res://data/decker_premade.tres")
	var deck := load("res://data/deck_premade.tres")
	for seed in runs:
		var rs := RunState.new(job, decker, deck, Dice.new(seed + 1))
		var why := _play(rs, policy, analyze)
		outcomes[why] = outcomes.get(why, 0) + 1
		tallies.append(rs.tally.value)
	var keys := outcomes.keys(); keys.sort()
	var s := 0.0
	for t in tallies: s += t
	print("policy=%s analyze=%s runs=%d avg_tally=%.1f encounters/run=%.2f" % [policy, analyze, runs, s / runs, float(encounters) / runs])
	for k in keys:
		print("  %-28s %5.1f%%" % [k, 100.0 * outcomes[k] / runs])
	quit()

func _careers(count: int, policy: String) -> void:
	var first_upgrade := []      # job number when 1,600 Credits were first banked
	var kessler_at := []         # job number when Kessler-Mori jobs opened
	var credits_end := 0.0
	var rep_end := 0.0
	var wins := 0
	var jobs_played := 0
	var flatlined := 0
	var per_grade := {}
	for k in count:
		var c := Career.create("Sim", CareerRules.recommended_decker(), &"balanced")
		var got_upgrade := -1
		var got_kessler := -1
		for n in 10:
			if got_kessler < 0 and c.reputation >= 10:
				got_kessler = n
			var offers := JobBoard.offers(c)
			if offers.is_empty():
				break
			offers.sort_custom(func(a, b): return a.host.grade > b.host.grade)
			var job: JobDef = offers[0]
			var rs := RunState.new(job, c.decker, c.deck, Dice.new(k * 100 + n + 1))
			rs.persona.filled = c.persona_damage
			rs.body.filled = c.body_damage
			var why := _play(rs, policy, false)
			var outcome := &"success" if why == "WIN" else (&"flatlined" if why.begins_with("flatlined") else (&"dumpshocked" if why.begins_with("dumpshocked") else &"failed"))
			Payout.apply(c, job, rs, outcome)
			jobs_played += 1
			var g := job.host.grade
			per_grade[g] = per_grade.get(g, [0, 0])
			per_grade[g][1] += 1
			if outcome == &"success":
				wins += 1
				per_grade[g][0] += 1
			if outcome == &"flatlined":
				flatlined += 1
				break
			c.heal()
			c.repair()
			if got_upgrade < 0 and c.credits >= 1600:
				got_upgrade = n + 1
		first_upgrade.append(got_upgrade)
		kessler_at.append(got_kessler)
		credits_end += c.credits
		rep_end += c.reputation
	var up := first_upgrade.filter(func(x): return x > 0)
	var ke := kessler_at.filter(func(x): return x >= 0)
	print("careers=%d policy=%s jobs=%d win=%.1f%% flatlined=%.1f%%" % [count, policy, jobs_played, 100.0 * wins / maxi(jobs_played, 1), 100.0 * flatlined / count])
	print("  first 1600 Credits banked after %.1f jobs (%.0f%% of careers)" % [_avg(up), 100.0 * up.size() / count])
	print("  Kessler-Mori jobs open after %.1f jobs (%.0f%% of careers within 10)" % [_avg(ke), 100.0 * ke.size() / count])
	print("  after 10 jobs: %.0f Credits, reputation %.1f" % [credits_end / count, rep_end / count])
	for g in per_grade:
		print("  grade %d: %d jobs, %.1f%% won" % [g, per_grade[g][1], 100.0 * per_grade[g][0] / maxi(per_grade[g][1], 1)])


func _avg(a: Array) -> float:
	var t := 0.0
	for x in a:
		t += x
	return t / maxf(a.size(), 1.0)


func _op(rs: RunState, op: StringName, policy: String) -> bool:
	for attempt in 6:
		if rs.ended: return false
		if not rs.start_operation(op, rs.hacking_pool()): return false
		while rs.is_operating() and not rs.ended:
			_step(rs, policy)
		var done := {&"log_on": rs.logged_on, &"analyze": rs.analyzed, &"locate": rs.file_located,
			&"decrypt": rs.file_decrypted, &"download": rs.has_file, &"log_off": rs.ended}
		if done[op]: return true
	return false

func _step(rs: RunState, policy: String):
	for who in rs.ic:
		rs.report_proximity(who, who.is_active() and who.node == rs.current_node)
	rs.tick(0.1)
	if rs.encounter != null:
		encounters += 1
		_fight(rs, policy)

func _fight(rs: RunState, policy: String):
	var guard := 0
	while rs.encounter != null and guard < 500:
		guard += 1
		var e := rs.encounter
		var targets := e.engaged_ic()
		if targets.is_empty(): break
		# Most dangerous first.
		targets.sort_custom(func(a, b): return _danger(a) > _danger(b))
		var t: ICInstance = targets[0]
		var act := &"deceive"
		match policy:
			"attack": act = &"attack"
			"evade": act = &"evade"
			"mixed": act = &"attack" if t.def.id != &"watcher" else &"deceive"
		e.player_action(act, t, e.pool_remaining())

func _danger(i: ICInstance) -> int:
	return {&"neuroburn": 3, &"shredder": 2, &"watcher": 1}.get(i.def.id, 0)

func _play(rs: RunState, policy: String, analyze: bool) -> String:
	if not _op(rs, &"log_on", policy): return _end(rs, "fail:log_on")
	if analyze and not _op(rs, &"analyze", policy): return _end(rs, "fail:analyze")
	if not _op(rs, &"locate", policy): return _end(rs, "fail:locate")
	for node in rs.host.path_between(rs.host.entry_node, rs.job.file_node):
		rs.move_to(node)
		for i in 20: _step(rs, policy)
		if rs.ended: return _end(rs, "ended:walking")
	if rs.job.encrypted and not _op(rs, &"decrypt", policy): return _end(rs, "fail:decrypt")
	if not _op(rs, &"download", policy): return _end(rs, "fail:download")
	if not _op(rs, &"log_off", policy): return _end(rs, "fail:log_off")
	return _end(rs, "")

func _end(rs: RunState, where: String) -> String:
	if rs.ended and rs.has_file: return "WIN"
	var out := "?"
	# RunState doesn't keep the outcome; infer.
	if rs.body.is_full(): out = "flatlined"
	elif rs.ended and rs.body.filled > 0: out = "dumpshocked"
	elif rs.ended: out = "ended_no_file"
	else: out = "stuck"
	return "%s (%s)" % [out, where]
