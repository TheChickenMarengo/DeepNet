extends SceneTree
## Balance check (rules sheet v1.2): plays RUNS rules-level runs of the Halvorsen
## job and prints the win rate. POLICY = deceive | attack | mixed | evade (how
## IC are handled); ANALYZE=1 also analyzes the host. IC in your room always
## find you, so it is a little harsher than real play.
## godot --headless -s tools/balance_sim.gd
var outcomes := {}
var tallies := []
var encounters := 0

func _initialize():
	var runs := int(OS.get_environment("RUNS")) if OS.get_environment("RUNS") != "" else 2000
	var policy := OS.get_environment("POLICY") if OS.get_environment("POLICY") != "" else "deceive"
	var analyze := OS.get_environment("ANALYZE") == "1"
	var job := load("res://data/job_halvorsen_ledger.tres")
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
	rs.move_to(&"nave")
	for i in 20: _step(rs, policy)
	if rs.ended: return _end(rs, "ended:walking")
	rs.move_to(rs.job.file_node)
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
