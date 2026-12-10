extends GutTest

var c: Career

func before_each():
	c = Career.create("Vex", CareerRules.recommended_decker(), &"ghost")

func test_recommended_build_is_legal_and_spends_everything():
	var d := CareerRules.recommended_decker()
	assert_eq(CareerRules.validate_creation(d), PackedStringArray())
	assert_eq(CareerRules.points_left(d), Vector2i(0, 0))

func test_creation_catches_overspending():
	var d := CareerRules.recommended_decker()
	d.computer = 6
	d.electronics = 6
	assert_eq(CareerRules.validate_creation(d).size(), 1)

func test_new_career_starts_per_the_rules():
	assert_eq(c.name, "Vex")
	assert_eq(c.credits, 500)
	assert_eq([c.deck.armor, c.deck.evasion, c.deck.mask, c.deck.sensors], [2, 3, 6, 4])
	assert_eq(c.owned.size(), 6)
	assert_eq(c.deck.validate(), PackedStringArray())

func test_buying_and_upgrading_programs():
	c.credits = 5000
	assert_true(c.buy_program(&"blink", 3))
	assert_eq(c.credits, 4100)
	assert_true(c.buy_program(&"blink", 4))
	assert_eq(c.credits, 4100 - 700)
	assert_false(c.buy_program(&"blink", 4), "already that rating")
	assert_false(c.buy_program(&"spike", 7), "never above Core")

func test_cannot_buy_what_you_cant_afford():
	assert_false(c.buy_program(&"blink", 4))
	assert_eq(c.credits, 500)

func test_memory_limits_loaded_programs():
	c.credits = 5000
	c.buy_program(&"blink", 2)
	assert_false(c.load_program(&"blink"), "deck full at Core 6")
	assert_true(c.unload_program(&"overclock"))
	assert_true(c.load_program(&"blink"))
	assert_true(c.is_loaded(&"blink"))

func test_training_costs_karma():
	c.karma = 12
	assert_true(c.train(&"computer"))          # 5 -> 6 costs 12
	assert_eq(c.decker.computer, 6)
	assert_eq(c.karma, 0)
	assert_false(c.train(&"computer"))

func test_deck_upgrades_get_electronics_discount():
	c.credits = 10000
	var before := c.credits
	assert_true(c.raise_core())
	assert_eq(before - c.credits, int(round(7 * 7 * 150 * 0.8)))   # Electronics 2: 20% off
	assert_eq(c.deck.core, 7)

func test_healing_and_repair():
	c.body_damage = 3
	c.persona_damage = 4
	assert_true(c.heal())
	assert_eq(c.credits, 200)
	assert_true(c.repair())
	assert_eq(c.credits, 200 - int(round(4 * 50 * 0.8)))

func test_round_trips_through_a_dictionary():
	c.credits = 1234
	c.karma = 7
	c.reputation = 5
	c.discovered[&"sprawl_chat"] = true
	c.finished_jobs.append(&"job_a")
	c.look.kit = &"punk"
	var d := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq([d.name, d.credits, d.karma, d.reputation], ["Vex", 1234, 7, 5])
	assert_eq(d.deck.mask, 6)
	assert_eq(d.deck.programs.size(), 6)
	assert_true(d.discovered.has(&"sprawl_chat"))
	assert_eq(d.finished_jobs, [&"job_a"] as Array[StringName])
	assert_eq(d.look.kit, &"punk")
	assert_eq(d.decker.data_brokerage, 3)

func test_reputation_gates_jobs():
	var j: JobDef = load("res://data/job_halvorsen_ledger.tres")
	assert_false(c.can_take(j), "grade 3 needs reputation 10")
	c.reputation = 10
	assert_true(c.can_take(j))

func test_prices_match_the_rules_sheet():
	assert_eq(CareerRules.program_price(4), 1600)
	assert_eq(CareerRules.core_price(7), 7350)
	assert_eq(CareerRules.fence_price(2, 2, 0), 1200)
	assert_eq(CareerRules.fence_price(2, 2, 3), int(round(2000 * 0.75)))
	assert_eq(CareerRules.paydata_value(3, 2), 900)
