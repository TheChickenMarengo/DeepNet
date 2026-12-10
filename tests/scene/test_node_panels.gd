extends GutTest

var c: Career

func before_each():
	SaveGame.dir = "user://test_saves_panels"
	for i in SaveGame.SLOTS:
		SaveGame.delete(i)
	c = Career.create("Vex", CareerRules.recommended_decker(), &"balanced")

func after_each():
	for i in SaveGame.SLOTS:
		SaveGame.delete(i)
	SaveGame.dir = "user://saves"

func _panel(kind: StringName, nid: StringName) -> NodePanel:
	var p := NodePanels.make(kind, {"id": nid, "label": String(nid)}, c)
	add_child_autofree(p)
	return p

func _press(p: Node, name: String) -> void:
	var b := p.find_child(name, true, false) as BaseButton
	assert_not_null(b, "button %s" % name)
	if b:
		assert_false(b.disabled, "%s enabled" % name)
		b.pressed.emit()

func test_safe_house_saves_heals_and_swaps_programs():
	c.body_damage = 2
	var p := _panel(&"safehouse", &"sprawl_safehouse")
	_press(p, "Save1")
	assert_not_null(SaveGame.load_slot(1))
	_press(p, "Heal")
	assert_eq(c.body_damage, 0)
	assert_eq(c.credits, 300)
	_press(p, "Prog_overclock")
	assert_false(c.is_loaded(&"overclock"))

func test_safe_house_trains_and_plans_heists():
	c.karma = 20
	c.add_lead({"id": "lead_k", "gate": "gate_kessler", "title": "Kessler test", "data": "test data", "size": 1})
	var p := _panel(&"safehouse", &"sprawl_safehouse")
	_press(p, "Train_willpower")
	assert_eq(c.decker.willpower, 5)
	watch_signals(p)
	_press(p, "Heist_0")
	assert_signal_emitted(p, "job_taken")
	var j: JobDef = get_signal_parameters(p, "job_taken")[0]
	assert_true(j.heist)

func test_job_kiosk_offers_and_couriers():
	c.reputation = 10
	var p := _panel(&"jobs", &"core_jobs")
	watch_signals(p)
	_press(p, "Take_0")
	assert_signal_emitted(p, "job_taken")
	_press(p, "Courier")
	assert_signal_emitted(p, "courier_requested")

func test_market_buys_and_fences():
	c.credits = 2000
	var p := _panel(&"market", &"harbour_market")
	_press(p, "Buy_blink")
	assert_eq(c.owned.get(&"blink", 0), 1)
	c.add_loot("test data", 2, 2)
	p.rebuild()
	var before := c.credits
	_press(p, "Sell_0")
	assert_eq(c.credits - before, CareerRules.fence_price(2, 2, 3))

func test_broker_sells_intel():
	var p := _panel(&"broker", &"harbour_broker")
	_press(p, "Intel_kessler_mori")
	assert_true(c.has_intel(&"kessler_mori"))
	assert_eq(c.credits, 500 - 450)

func test_info_nodes_give_passwords_leads_and_hide_secrets():
	_panel(&"info", &"core_info")
	assert_eq(c.bonus_dice(&"kessler_mori"), {&"log_on": 2})
	_panel(&"info", &"sprawl_info")
	assert_eq(c.leads.size(), 1)
	_panel(&"info", &"dead_info")
	assert_eq(c.bonus_dice(&"rustjaw"), {}, "Computer 5 can't read it")
	c.decker.computer = 6
	_panel(&"info", &"dead_info")
	assert_eq(c.bonus_dice(&"rustjaw"), {&"log_on": 3})

func test_chat_room_chatters_and_answers():
	var p := _panel(&"chat", &"sprawl_chat") as ChatPanel
	assert_gt(p.log_text.get_parsed_text().length(), 20)
	_press(p, "Ask_ask_rustjaw")
	assert_eq(c.leads.size(), 1)
	assert_true(c.has_item("asked", "ask_rustjaw"))
