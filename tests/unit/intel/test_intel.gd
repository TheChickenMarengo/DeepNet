extends GutTest
## Intel rules: the dossier, connections, prices, buyers, blackmail, leaks, heat.

var c: Career


func before_each():
	c = Career.new()


func test_add_fact_and_connection_reveal():
	assert_eq(Intel.add_fact(c, "isolde_thursdays", "test"), ["isolde_thursdays"])
	assert_eq(Intel.add_fact(c, "isolde_thursdays", "test"), [], "no duplicates")
	var got := Intel.add_fact(c, "mbeki_hotel", "test")
	assert_eq(got, ["mbeki_hotel", "affair_proof"])
	assert_eq(Intel.tier("affair_proof"), "explosive")
	assert_eq(Intel.add_fact(c, "no_such_fact", "x"), [])


func test_subject_and_price_order():
	assert_eq(Intel.subject("lucien_debts"), {"person": "lucien_valcourt", "entity": "valcourt"})
	assert_eq(Intel.subject("valcourt_trials").person, "")
	assert_eq(Intel.subject("affair_proof").person, "isolde_valcourt_reyes")
	assert_gt(Intel.price("seraphine_backup"), Intel.price("lucien_debts"))
	assert_gt(Intel.price("lucien_debts"), Intel.price("felix_serials"))


func test_rivals_pay_most_and_fence_least():
	Intel.add_fact(c, "haruto_bond_loss", "t")
	var b := Intel.buyers(c, "haruto_bond_loss")
	assert_eq(b[0].kind, "rival")
	assert_eq(b[-1].kind, "fence")
	var before := c.credits
	var got := Intel.sell(c, "haruto_bond_loss", String(b[0].id))
	assert_eq(c.credits, before + got)
	assert_eq(Intel.used(c, "haruto_bond_loss"), "sold")
	assert_eq(Intel.sell(c, "haruto_bond_loss", String(b[0].id)), 0, "only once")
	assert_eq(Intel.heat(c, "kessler_mori"), 1)


func test_public_facts_cant_be_used():
	Intel.add_fact(c, "lucien_ceo", "t")
	assert_false(Intel.usable(c, "lucien_ceo"))


func test_leak_news_heat_and_firing():
	Intel.add_fact(c, "ivo_password", "t")   # private, importance 1
	Intel.add_fact(c, "june_copies", "t")    # damaging, importance 2
	Intel.leak(c, "june_copies")
	assert_true(Intel.is_fired(c, "june_okonkwo"))
	assert_eq(Intel.heat(c, "valcourt"), 3)
	assert_string_contains(String(c.news()[0]), "VALCOURT")
	assert_eq(c.reputation, 1)
	assert_false(Intel.can_blackmail(c, "june_copies"))


func test_blackmail_pays_with_good_dice():
	Intel.add_fact(c, "lucien_debts", "t")
	var d := Dice.new()
	var you := Intel.pressure_pool(c, "lucien_debts")
	var them := Intel.resist_pool(c, "lucien_debts", "credits")
	var faces: Array[int] = []
	for i in you:
		faces.append(5)
	for i in them:
		faces.append(1)
	d.force_next(faces)
	var r := Intel.blackmail(c, "lucien_debts", "credits", d)
	assert_eq(r.reaction, "paid")
	assert_eq(c.credits, CareerRules.START_CREDITS + r.credits)
	assert_eq(Intel.used(c, "lucien_debts"), "blackmailed")
	assert_false(Intel.messages(c).is_empty())


func test_blackmail_can_backfire_into_a_bounty():
	Intel.add_fact(c, "rasmussen_routes", "t")
	var d := Dice.new()
	var faces: Array[int] = []
	for i in Intel.pressure_pool(c, "rasmussen_routes"):
		faces.append(1)
	for i in Intel.resist_pool(c, "rasmussen_routes", "tribute"):
		faces.append(5)
	d.force_next(faces)
	var r := Intel.blackmail(c, "rasmussen_routes", "tribute", d)
	assert_true(r.reaction in ["retaliated", "called_bluff"], r.reaction)
	assert_eq(Intel.used(c, "rasmussen_routes"), "burned")
	assert_gt(Intel.heat(c, "halberd"), 0)


func test_tribute_and_heat_cool_after_runs():
	c.flags["tribute"] = [{"person": "hugo_brandt", "amount": 100, "runs_left": 2}]
	Intel.add_heat(c, "redline", 2)
	var before := c.credits
	Intel.after_run(c)
	Intel.after_run(c)
	Intel.after_run(c)
	assert_eq(c.credits, before + 200)
	assert_eq(Intel.heat(c, "redline"), 0)


func test_bounty_makes_hosts_start_hot():
	Intel.add_heat(c, "redline", 9)
	assert_true(Intel.has_bounty(c, "redline"))
	assert_eq(Intel.start_tally(c, &"redline"), 4)
	assert_string_contains(String(Intel.messages(c)[0].text), "bounty")


func test_password_demand_only_for_host_companies():
	Intel.add_fact(c, "ivo_password", "t")
	var ids := Intel.demands("ivo_password").map(func(d): return d.id)
	assert_has(ids, "password")
	Intel.add_fact(c, "chad_formula", "t")
	assert_does_not_have(Intel.demands("chad_formula").map(func(d): return d.id), "password")


func test_host_dirt_puts_the_worst_deepest():
	var h: HostDef = load("res://data/host_redline.tres")
	var dirt := Intel.host_dirt(c, h)
	assert_false(dirt.has(h.entry_node))
	assert_eq(dirt.size(), h.nodes.size() - 1)
	var max_depth := 0
	var worst := 0
	for n in dirt:
		max_depth = maxi(max_depth, h.path_between(h.entry_node, n).size())
		worst = maxi(worst, Intel.TIER_VALUE[Intel.tier(dirt[n])])
	var found := false
	for n in dirt:
		if h.path_between(h.entry_node, n).size() == max_depth and Intel.TIER_VALUE[Intel.tier(dirt[n])] == worst:
			found = true
	assert_true(found, "the worst secret sits in one of the deepest rooms")
	assert_eq(Intel.host_dirt(c, h), dirt, "same run, same stashes")


func test_dig_operation_and_payout_bring_dirt_home():
	var job: JobDef = load("res://data/job_halvorsen_ledger.tres")
	var run := RunState.new(job, c.decker, c.deck, Dice.new(7))
	run.dirt = {&"nave": "halvorsen_ledger"}
	run.logged_on = true
	assert_false(run.available_operations().has(&"dig"))
	run.current_node = &"nave"
	assert_true(run.available_operations().has(&"dig"))
	run.dug.append("halvorsen_ledger")
	var p := Payout.apply(c, job, run, &"failed")
	assert_true(Intel.has_fact(c, "halvorsen_ledger"))
	assert_true(" ".join(p.lines).contains("Dirt"))


func test_broker_stock_and_gossip():
	var stock := Intel.broker_stock(c)
	assert_eq(stock.size(), 3)
	for f in stock:
		assert_gt(Intel.broker_price(f), Intel.price(f))
	var g := Intel.gossip(c, "sprawl_chat")
	assert_eq(Intel.tier(g), "private")
	c.add_item("gossip", "sprawl_chat_%d" % c.runs)
	assert_eq(Intel.gossip(c, "sprawl_chat"), "")


func test_public_records():
	var n := Intel.public_records(c, "redline")
	assert_gte(n, 6)
	assert_true(Intel.has_fact(c, "obi_wards"))


func test_dossier_survives_save():
	Intel.add_fact(c, "lucien_debts", "t")
	Intel.add_heat(c, "valcourt", 2)
	var c2 := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_true(Intel.has_fact(c2, "lucien_debts"))
	assert_eq(Intel.heat(c2, "valcourt"), 2)


func test_intel_panel_builds_and_sells():
	Intel.add_fact(c, "haruto_bond_loss", "t")
	Intel.add_fact(c, "isolde_thursdays", "t")
	Intel.add_heat(c, "valcourt", 9)
	var p: IntelPanel = NodePanels.make(&"intel", {"id": &"intel", "label": "Intel files"}, c)
	add_child_autofree(p)
	await wait_process_frames(1)
	assert_not_null(p.find_child("Web", true, false))
	(p.find_child("Use_haruto_bond_loss", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	var sell := p.find_child("Sell_*", true, false) as Button
	assert_not_null(sell)
	sell.pressed.emit()
	await wait_process_frames(1)
	assert_eq(Intel.used(c, "haruto_bond_loss"), "sold")
	assert_string_contains(p.status.text, "Sold")


func test_intel_job_is_the_same_every_time_you_look():
	# Known answer: any order but the gates' spelling picks someone else.
	var names := {}
	for i in 5:
		names[JobBoard.intel_job(c).id] = true
	assert_eq(names.keys(), [&"dirt_hugo_brandt_0"])


func test_intel_job_dirt_is_the_objective():
	var j := JobBoard.intel_job(c)
	assert_not_null(j)
	assert_ne(j.dirt_on, "")
	assert_has(JobBoard.all_jobs(c).map(func(x): return x.id), j.id)
	var dirt := Intel.host_dirt(c, j.host, j)
	var f: String = dirt[j.file_node]
	assert_eq(Intel.subject(f).person, j.dirt_on)
	var run := RunState.new(j, c.decker, c.deck, Dice.new(3))
	run.dirt = dirt
	run.logged_on = true
	run.current_node = j.file_node
	assert_false(run.available_operations().has(&"locate"))
	assert_true(run.available_operations().has(&"dig"))
	var d := Dice.new()
	var faces: Array[int] = []
	for i in 40:
		faces.append(6 if i % 2 == 0 else 1)
	run.dice = d
	d.force_next(faces)
	run.start_operation(&"dig", 0)
	run.tick(60.0)
	assert_true(run.has_file)
	var p := Payout.apply(c, j, run, &"success")
	assert_gt(p.credits, 0)
	assert_eq(Intel.used(c, f), "sold")
