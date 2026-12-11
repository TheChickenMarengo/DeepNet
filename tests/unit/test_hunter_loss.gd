extends GutTest
## Losing to a bounty hunter hurts: they rob you and the feedback hits your body.

var c: Career
var info := {"name": "SNARE", "entity": "halberd", "company": "Halberd Security", "rating": 6, "boxes": 5}


func before_each():
	c = Career.create("Vex", load("res://data/decker_premade.tres"), &"balanced")
	c.credits = 10000
	c.add_loot("Ledger file", 3, 2)
	c.add_loot("Payroll", 2, 1)


func test_a_loss_robs_you_and_burns_your_body():
	var r := Hunters.lose(c, info)
	assert_false(r.won)
	assert_false(r.flatlined)
	assert_eq(c.credits, 7000, "30% gone")
	assert_eq(c.loot().size(), 0, "every file taken")
	assert_eq(c.body_damage, 4, "elite hunters hit harder (3 +1)")
	assert_string_contains(r.text, "2 files")


func test_paying_is_cheaper_than_losing():
	assert_lt(Hunters.payoff(c), int(c.credits * Hunters.LOSS_CUT))


func test_a_bad_loss_flatlines_you():
	c.body_damage = 7
	var r := Hunters.lose(c, info)
	assert_true(r.flatlined)
	assert_eq(c.body_damage, 10)


func test_panel_shows_flatlined_and_warns_before_the_fight():
	var p := HunterPanel.new().for_hunter(info)
	p.setup("Caught", c)
	add_child_autofree(p)
	await wait_process_frames(1)
	var warned := false
	for l in p.find_children("*", "Label", true, false):
		if (l as Label).text.contains("30%") and (l as Label).text.contains("flatline"):
			warned = true
	assert_true(warned, "the fight row says what's at stake")
	p._result = {"won": false, "flatlined": true, "text": "dead"}
	p.rebuild()
	assert_not_null(p.find_child("Flatlined", true, false))
	assert_null(p.find_child("Home", true, false))
