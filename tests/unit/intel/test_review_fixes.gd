extends GutTest
## Regression tests for the review of the lore, intel, internet city and
## city life work (one per finding).

var c: Career


func before_each():
	c = Career.new()


func _force(d: Dice, you: int, them: int) -> void:
	var faces: Array[int] = []
	for i in you:
		faces.append(5)
	for i in them:
		faces.append(1)
	d.force_next(faces)


func test_stand_down_works_for_ruin_deckers():
	Intel.add_fact(c, "bex_ex_runner", "t")
	var ids := Intel.demands("bex_ex_runner").map(func(d): return d.id)
	assert_has(ids, "stand_down")
	assert_false(" ".join(Intel.demands("bex_ex_runner").map(func(d): return d.label)).contains("ruin_"), "shows a readable name")
	c.decker.data_brokerage = 6
	var d := Dice.new()
	_force(d, Intel.pressure_pool(c, "bex_ex_runner"), 10)
	var r := Intel.blackmail(c, "bex_ex_runner", "stand_down", d)
	assert_eq(r.reaction, "paid")
	assert_string_contains(r.text, "Friendloop")
	assert_true(SecurityDeckers.stands_down(c, "ruin_friendloop"))


func test_overflow_favours_the_house():
	var total := 0
	for a in range(1, 7):
		for b in range(1, 7):
			for h1 in range(1, 7):
				for h2 in range(1, 7):
					var d := Dice.new()
					d.force_next([a, b, h1, h2])
					total += int(CasinoPanel.overflow(1, d)[0])
	assert_lt(total, 0, "expected value per roll is negative")


func test_broker_stock_doesnt_refill_when_you_buy():
	var first := Intel.broker_stock(c)
	assert_eq(first.size(), 3)
	Intel.add_fact(c, first[0], "Bought from the Broker")
	var after := Intel.broker_stock(c)
	assert_eq(after.size(), 2)
	for f in after:
		assert_has(first, f)


func test_dirt_job_still_has_dirt_when_you_already_know_it():
	var j := JobBoard.intel_job(c)
	for f in Lore.person(j.dirt_on).facts:
		Intel.add_fact(c, f.id, "already known")
	var dirt := Intel.host_dirt(c, j.host, j)
	assert_true(dirt.has(j.file_node))
	assert_eq(Intel.subject(dirt[j.file_node]).person, j.dirt_on)


func test_shrine_offering_survives_closing_the_window():
	c.credits = 1000
	Intel.add_heat(c, "halberd", 5)
	assert_true(Shrines.offer(c, ""))
	assert_true(Shrines.pending(c))
	var p: ShrinePanel = NodePanels.make(&"shrine", {"id": &"shrine_landing", "label": "Shrine"}, c)
	add_child_autofree(p)
	await wait_process_frames(1)
	assert_not_null(p.find_child("Cool_halberd", true, false), "the favour is still waiting")
	(p.find_child("Cool_halberd", true, false) as Button).pressed.emit()
	assert_false(Shrines.pending(c))


func test_heist_heat_lands_in_full():
	var h: HostDef = load("res://data/host_kessler_mori.tres")
	var job := JobBoard.heist_job({"id": "x", "gate": "gate_kessler", "title": "t", "data": "files", "size": 1})
	var run := RunState.new(job, c.decker, c.deck, Dice.new(1))
	run.has_file = true
	Payout.apply(c, job, run, &"success")
	assert_eq(Intel.heat(c, "kessler_mori"), 3)


func test_inserted_alert_events_set_the_alert():
	var t := SecurityTally.new([])
	t.value = 10
	var e := TallyEvent.new()
	e.at = 5
	e.kind = &"active_alert"
	t.insert(e)
	assert_eq(t.alert, &"active")


func test_arena_favourites_pay_less():
	var strong := ArenaPanel.payouts(["X", 6, "res://data/ic_shredder.tres", 3])
	assert_lt(strong[0], strong[1], "backing the favourite pays less")
	assert_lt(strong[0], 2.0)


func test_offered_secrets_show_their_status():
	assert_true(IntelPanel.USED.has("offered"))
