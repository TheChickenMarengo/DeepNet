extends GutTest

var job: JobDef
var decker: DeckerDef
var deck: DeckDef
var dice: Dice
var rs: RunState

func before_each():
	job = load("res://data/job_halvorsen_ledger.tres")
	decker = load("res://data/decker_premade.tres")
	deck = load("res://data/deck_premade.tres")
	dice = Dice.new(1)
	rs = RunState.new(job, decker, deck, dice)

func _rep(v: int, n: int) -> Array[int]:
	var a: Array[int] = []
	for i in n:
		a.append(v)
	return a

# Five decker dice that each come up 7 (6 then 1), then the host's 6 dice all 1s.
func _force_success_op():
	var vals: Array[int] = []
	for i in 5:
		vals.append_array([6, 1] as Array[int])
	vals.append_array(_rep(1, 6))
	dice.force_next(vals)

func _op(op: StringName):
	_force_success_op()
	assert_true(rs.start_operation(op, 0), "start %s" % op)
	rs.tick(3.0)

func _move(node: StringName):
	dice.force_next(_rep(1, 3))
	assert_true(rs.move_to(node), "move to %s" % node)

func _log_on():
	_op(&"log_on")
	assert_true(rs.logged_on)

func test_detection_radius_premade():
	assert_eq(rs.detection_radius(), 9.0)

func test_cannot_move_before_log_on():
	assert_false(rs.move_to(&"nave"))

func test_cannot_move_to_unlinked_node():
	_log_on()
	assert_false(rs.move_to(&"vault"))

func test_first_visit_rolls_tally_revisit_free():
	_log_on()
	dice.force_next([5, 5, 1] as Array[int])
	rs.move_to(&"nave")
	assert_eq(rs.tally.value, 2)
	rs.move_to(&"entry")
	rs.move_to(&"nave")
	assert_eq(rs.tally.value, 2)

func test_operation_effect_lands_after_duration():
	_log_on()
	_move(&"nave")
	_move(&"index")
	dice.force_next([5, 5, 5, 5, 5, 1, 1, 1, 1, 1, 1] as Array[int])   # 5 successes → 1.6 s
	rs.start_operation(&"locate", 0)
	rs.tick(1.0)
	assert_false(rs.file_located)
	rs.tick(1.0)
	assert_true(rs.file_located)

func test_cannot_start_second_operation():
	_log_on()
	_force_success_op()
	assert_true(rs.start_operation(&"analyze", 0))
	assert_false(rs.start_operation(&"analyze", 0))

func test_cannot_move_while_operating():
	_log_on()
	_force_success_op()
	rs.start_operation(&"analyze", 0)
	assert_false(rs.move_to(&"nave"))

func test_decrypt_only_in_file_node():
	_log_on()
	assert_false(rs.start_operation(&"decrypt", 0))

func test_tick_ignored_while_paused():
	_log_on()
	_force_success_op()
	rs.start_operation(&"analyze", 0)
	var left := rs.operation_time_left
	rs.paused = true
	rs.tick(10.0)
	assert_eq(rs.operation_time_left, left)
	assert_false(rs.analyzed)

func _start_encounter_during_slow_locate():
	_log_on()
	_move(&"nave")
	_move(&"index")
	dice.force_next([5, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1] as Array[int])  # 1 success → 8 s
	rs.start_operation(&"locate", 0)
	rs.tally.add(6)
	var w: ICInstance = rs.ic[0]
	rs.report_proximity(w, true)
	dice.force_next([5, 1, 1, 1, 1] as Array[int])
	rs.tick(2.0)

func test_detection_success_starts_encounter():
	watch_signals(rs)
	_start_encounter_during_slow_locate()
	assert_not_null(rs.encounter)
	assert_signal_emitted(rs, "encounter_started")

func test_tick_ignored_during_encounter():
	_start_encounter_during_slow_locate()
	assert_almost_eq(rs.operation_time_left, 6.0, 0.001)
	rs.tick(10.0)
	assert_almost_eq(rs.operation_time_left, 6.0, 0.001)
	assert_false(rs.file_located)

func test_tally_launch_spawns_hunting_ic_at_entry():
	_log_on()
	watch_signals(rs)
	rs.tally.add(6)
	assert_eq(rs.ic.size(), 1)
	assert_eq(rs.ic[0].node, &"entry")
	assert_eq(rs.ic[0].state, &"hunting")
	assert_eq(rs.ic[0].rating, 5)
	assert_signal_emitted(rs, "ic_spawned")

func test_hunting_ic_moves_one_node_per_four_seconds():
	_log_on()
	_move(&"nave")
	_move(&"index")
	rs.tally.add(6)
	var w: ICInstance = rs.ic[0]
	rs.tick(3.9)
	assert_eq(w.node, &"entry")
	rs.tick(0.2)
	assert_eq(w.node, &"nave")
	rs.tick(4.0)
	assert_eq(w.node, &"index")

func test_jack_out_mid_download_no_file():
	_log_on()
	_move(&"nave")
	_move(&"index")
	_op(&"locate")
	_move(&"nave")
	_move(&"vault")
	_op(&"decrypt")
	_force_success_op()
	rs.start_operation(&"download", 0)
	watch_signals(rs)
	rs.jack_out()
	assert_signal_emitted_with_parameters(rs, "run_ended", [&"failed", false])

func test_full_happy_path():
	_log_on()
	_move(&"nave")
	_move(&"index")
	_op(&"locate")
	assert_true(rs.file_located)
	assert_true(rs.move_to(&"nave"))   # revisit: no entry roll, so no forced dice
	_move(&"vault")
	_op(&"decrypt")
	assert_true(rs.file_decrypted)
	_op(&"download")
	assert_true(rs.has_file)
	watch_signals(rs)
	_op(&"log_off")
	assert_signal_emitted_with_parameters(rs, "run_ended", [&"success", true])

func test_shutdown_countdown_dumpshocks():
	_log_on()
	watch_signals(rs)
	dice.force_next([1] as Array[int])        # countdown 1 × 10 s
	rs.tally.add(36)
	rs.tick(9.9)
	assert_signal_not_emitted(rs, "run_ended")
	dice.force_next(_rep(1, 4))              # dumpshock resist: no successes
	rs.tick(0.2)
	assert_eq(rs.body.filled, 3)
	assert_signal_emitted_with_parameters(rs, "run_ended", [&"dumpshocked", false])

func test_no_moves_or_operations_while_paused():
	_log_on()
	rs.paused = true
	dice.force_next(_rep(1, 4))
	assert_false(rs.move_to(&"nave"))
	assert_eq(rs.current_node, &"entry")
	assert_false(rs.start_operation(&"analyze", 0))

func test_encounter_does_not_leak_run_state():
	_start_encounter_during_slow_locate()
	assert_not_null(rs.encounter)
	var ref: WeakRef = weakref(rs)
	rs = null
	assert_null(ref.get_ref(), "RunState freed while an encounter is open")

func _with_blink():
	var p := ProgramDef.new()
	p.id = &"blink"
	p.rating = 4
	var d: DeckDef = deck.duplicate(true)
	d.programs.append(p)
	rs = RunState.new(job, decker, d, dice)

func test_move_program_failure_raises_tally():
	_with_blink()
	_log_on()
	watch_signals(rs)
	var before := rs.tally.value
	dice.force_next([2, 3, 2, 3] as Array[int])
	var r := rs.run_move_program(&"blink")
	assert_true(r.ran)
	assert_eq(rs.tally.value, before + 2)
	assert_signal_emitted(rs, "move_program_ran")

func test_move_program_not_loaded():
	_log_on()
	assert_false(rs.run_move_program(&"blink").ran)

func test_move_program_refused_while_paused():
	_with_blink()
	_log_on()
	rs.paused = true
	dice.force_next([5, 5, 5, 5] as Array[int])
	assert_false(rs.run_move_program(&"blink").ran)

func test_loud_move_doubles_detection_radius_briefly():
	rs.make_noise()
	assert_eq(rs.detection_radius(), 18.0)
	rs.tick(1.6)
	assert_eq(rs.detection_radius(), 9.0)

func test_loud_move_makes_ic_roll_at_once():
	_log_on()
	rs.tally.add(6)
	var w: ICInstance = rs.ic[0]
	rs.report_proximity(w, true)
	rs.tick(0.5)                              # not yet 2 s: no roll
	assert_null(rs.encounter)
	dice.force_next([5, 1, 1, 1, 1] as Array[int])
	rs.make_noise()
	rs.tick(0.01)
	assert_not_null(rs.encounter)

func test_loud_move_catches_ic_in_the_doubled_radius():
	_log_on()
	rs.tally.add(6)
	var w: ICInstance = rs.ic[0]
	rs.report_proximity(w, false)            # outside the normal radius
	rs.make_noise()
	rs.report_proximity(w, true)             # inside the doubled one
	dice.force_next([5, 1, 1, 1, 1] as Array[int])
	rs.tick(0.01)
	assert_not_null(rs.encounter)

func test_premade_deck_carries_a_movement_program():
	var d: DeckDef = load("res://data/deck_premade.tres")
	assert_eq(d.validate().size(), 0)
	assert_true(d.programs.any(func(p): return MovePrograms.is_movement(p.id)))

func test_password_bonus_dice_join_the_roll():
	rs.bonus_dice = {&"log_on": 2}
	_force_success_op()
	rs.start_operation(&"log_on", 0)
	assert_eq(rs._pending.decker_roll.dice.size(), 7, "Computer 5 + 2 password dice")
