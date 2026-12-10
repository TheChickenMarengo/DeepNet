extends GutTest
## Paydata, free runs, complications and the Broker's leads.

var c: Career

func before_each():
	c = Career.create("Vex", CareerRules.recommended_decker(), &"balanced")

func _job(h: String) -> JobDef:
	var j := JobBoard.side_job(load(h), Dice.new(5))
	j.complication_id = &""
	return j

func test_paydata_sits_only_in_side_rooms_never_with_the_file():
	for path in ["res://data/host_redline.tres", "res://data/host_rustjaw.tres", "res://data/host_kessler_mori.tres"]:
		var h: HostDef = load(path)
		for seed in 6:
			var j := JobBoard.side_job(h, Dice.new(seed + 1))
			var rs := RunState.new(j, c.decker, c.deck, Dice.new(1))
			var side := JobBoard.side_rooms(h)
			side.append(h.vault_node())    # an empty vault (file moved out) may hold paydata
			for id in rs.paydata:
				assert_true(side.has(id) and id != j.file_node, "%s: %s is a side room" % [h.display_name, id])

func test_grabbing_paydata_and_bringing_it_home():
	var rs := RunState.new(_job("res://data/host_redline.tres"), c.decker, c.deck, Dice.new(1))
	rs.paydata = {&"records": 2}
	rs.logged_on = true
	rs.current_node = &"records"
	assert_true(rs.available_operations().has(&"paydata"))
	var vals: Array[int] = []
	for i in 5:
		vals.append_array([6, 1] as Array[int])
	vals.append_array([1, 1, 1, 1, 1] as Array[int])
	rs.dice.force_next(vals)
	rs.start_operation(&"paydata", 0)
	rs.tick(10.0)
	assert_eq(rs.paydata_units, 2)
	assert_false(rs.paydata.has(&"records"))
	Payout.apply(c, rs.job, rs, &"failed")
	assert_eq(c.loot().size(), 1)
	assert_eq(c.loot_price(c.loot()[0]), CareerRules.paydata_value(1, 2))

func test_paydata_is_lost_when_forced_out():
	var rs := RunState.new(_job("res://data/host_redline.tres"), c.decker, c.deck, Dice.new(1))
	rs.paydata_units = 2
	Payout.apply(c, rs.job, rs, &"dumpshocked")
	assert_eq(c.loot().size(), 0)

func test_free_runs_pay_nothing_and_end_as_success():
	var j := JobBoard.free_job(load("res://data/host_rustjaw.tres"))
	var rs := RunState.new(j, c.decker, c.deck, Dice.new(1))
	rs.logged_on = true
	rs.jack_out()
	assert_true(rs.ended)
	var p := Payout.apply(c, j, rs, &"success")
	assert_eq([p.credits, p.reputation], [0, 0])
	assert_eq(c.credits, 500)

func test_complications_change_the_pay():
	var j := _job("res://data/host_rustjaw.tres")
	j.complication_id = &"clean"
	assert_eq(CareerRules.job_pay(j, true), int(round(1200 * 1.25)))
	assert_eq(CareerRules.job_pay(j, false), 600, "noisy: half pay")
	j.complication_id = &"rival"
	assert_eq(CareerRules.job_pay(j, false), 1500)

func test_moved_files_are_in_a_side_room():
	var h: HostDef = load("res://data/host_kessler_mori.tres")
	var found := false
	for seed in 60:
		var j := JobBoard.side_job(h, Dice.new(seed + 1))
		if j.complication_id == &"moved":
			found = true
			assert_true(JobBoard.side_rooms(h).has(j.file_node))
	assert_true(found, "some side job has the file moved")

func test_broker_leads_need_data_brokerage_3():
	var lead := BrokerPanel.broker_lead(load("res://data/host_redline.tres"), &"gate_redline", 0)
	assert_eq(int(lead.size), 3)
	c.decker.data_brokerage = 2
	var p := NodePanels.make(&"broker", {"id": &"harbour_broker", "label": "Broker"}, c)
	add_child_autofree(p)
	assert_null(p.find_child("Lead_redline", true, false))
	c.decker.data_brokerage = 3
	p.rebuild()
	var b := p.find_child("Lead_redline", true, false) as Button
	assert_not_null(b)
	b.pressed.emit()
	assert_eq(c.leads.size(), 1)
	assert_eq(c.credits, 400)
