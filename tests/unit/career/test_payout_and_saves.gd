extends GutTest

var c: Career
var job: JobDef

func before_each():
	SaveGame.dir = "user://test_saves"
	for i in SaveGame.SLOTS:
		SaveGame.delete(i)
	c = Career.create("Vex", CareerRules.recommended_decker(), &"balanced")
	job = load("res://data/job_halvorsen_ledger.tres")

func after_each():
	for i in SaveGame.SLOTS:
		SaveGame.delete(i)
	SaveGame.dir = "user://saves"

func _run(tally: int, has_file: bool) -> RunState:
	var rs := RunState.new(job, c.decker, c.deck, Dice.new(1))
	rs.tally.value = tally
	rs.has_file = has_file
	return rs

func test_clean_success_pays_bonus_karma_and_reputation():
	var p := Payout.apply(c, job, _run(3, true), &"success")
	assert_true(p.clean)
	assert_eq(p.credits, int(round(1800 * 1.25)))
	assert_eq(p.karma, 5)
	assert_eq(c.credits, 500 + p.credits)
	assert_eq(c.reputation, 3)
	assert_true(c.finished_jobs.has(job.id) or job.id == &"")

func test_noisy_success_pays_base():
	var p := Payout.apply(c, job, _run(14, true), &"success")
	assert_false(p.clean)
	assert_eq(p.credits, 1800)
	assert_eq(p.karma, 4)

func test_failure_and_dumpshock_cost_reputation():
	c.reputation = 5
	Payout.apply(c, job, _run(10, false), &"failed")
	assert_eq(c.reputation, 3)
	Payout.apply(c, job, _run(36, false), &"dumpshocked")
	assert_eq(c.reputation, 0)
	assert_eq(c.credits, 500)

func test_damage_comes_home():
	var rs := _run(5, false)
	rs.body.apply(2)
	rs.persona.apply(4)
	Payout.apply(c, job, rs, &"failed")
	assert_eq([c.body_damage, c.persona_damage], [2, 4])

func test_save_and_load_a_slot():
	c.credits = 999
	assert_eq(SaveGame.save(c, 1), OK)
	var l := SaveGame.load_slot(1)
	assert_not_null(l)
	assert_eq(l.credits, 999)
	assert_eq(l.slot, 1)
	assert_string_contains(SaveGame.describe(1), "Vex")
	assert_eq(SaveGame.latest(), 1)
	assert_eq(SaveGame.first_free(), 0)

func test_corrupt_save_is_not_loaded():
	DirAccess.make_dir_recursive_absolute(SaveGame.dir)
	var f := FileAccess.open(SaveGame.path(2), FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	assert_null(SaveGame.load_slot(2))
	assert_eq(SaveGame.describe(2), "(unreadable)")

func test_job_board_respects_reputation_and_has_side_jobs():
	var offers := JobBoard.offers(c)
	for j in offers:
		assert_true(c.can_take(j))
	assert_gt(JobBoard.all_jobs(c).size(), offers.size(), "Kessler-Mori jobs need reputation")
	var dice := Dice.new(3)
	var sj := JobBoard.side_job(load("res://data/host_kessler_mori.tres"), dice)
	assert_eq(sj.file_node, &"vault")
	assert_ne(sj.title, "")

func test_finished_heist_leads_cannot_come_back():
	var lead := {"id": "lead_x", "gate": "gate_redline", "title": "x", "data": "trial data", "size": 2}
	c.add_lead(lead)
	var j := JobBoard.heist_job(lead)
	var rs := RunState.new(j, c.decker, c.deck, Dice.new(1))
	rs.has_file = true
	Payout.apply(c, j, rs, &"success")
	assert_false(c.add_lead(lead))
	assert_eq(c.leads.size(), 0)

func test_failed_heist_costs_reputation():
	c.reputation = 5
	var j := JobBoard.heist_job({"id": "lead_y", "gate": "gate_redline", "data": "d", "size": 1})
	Payout.apply(c, j, RunState.new(j, c.decker, c.deck, Dice.new(1)), &"failed")
	assert_eq(c.reputation, 3)

func test_a_crash_spends_the_persona_track():
	var rs := _run(5, false)
	rs.persona.apply(10)
	Payout.apply(c, job, rs, &"dumpshocked")
	assert_eq(c.persona_damage, 0)
