extends GutTest
## Bounty hunters: they only come when a company has a bounty on you, chase
## you, can be outrun, and when they catch you, you pay or fight.

var c: Career


func before_each():
	c = Career.create("Vex", load("res://data/decker_premade.tres"), &"balanced")


func _grid() -> Grid:
	var g: Grid = preload("res://scenes/grid/grid.tscn").instantiate()
	g.setup(null)
	g.career = c
	add_child_autofree(g)
	return g


func test_no_bounty_no_hunters():
	var g := _grid()
	await wait_process_frames(2)
	g.hunters._wait = 0.0
	await wait_process_frames(3)
	assert_false(g.hunters.active())


func test_a_bounty_sends_a_named_hunter():
	Intel.add_heat(c, "halberd", 9)
	var g := _grid()
	await wait_process_frames(2)
	assert_eq(g.hunters.bounties(), ["halberd"])
	g.hunters._wait = 0.0
	await wait_process_frames(3)
	assert_true(g.hunters.active())
	assert_eq(g.hunters.info.company, "Halberd Security")
	assert_string_contains((g.hunters.hunter.find_child("Tag", false, false) as Label3D).text, "BOUNTY HUNTER")


func test_standing_still_gets_you_caught():
	Intel.add_heat(c, "halberd", 9)
	var g := _grid()
	await wait_process_frames(2)
	g.hunters.spawn("halberd")
	g.hunters.hunter.global_position = g.persona.global_position + Vector3(1.0, 0, 0)
	var got := []
	g.hunters.caught.connect(func(i): got.append(i))
	await wait_seconds(1.2)
	assert_eq(got.size(), 1)
	assert_false(g.hunters.active())


func test_getting_far_away_loses_them():
	Intel.add_heat(c, "halberd", 9)
	var g := _grid()
	await wait_process_frames(2)
	g.hunters.spawn("halberd")
	g.hunters.hunter.global_position = g.persona.global_position + Vector3(500, 0, 0)
	g.hunters._far_t = Hunters.LOSE_SECONDS - 0.05
	await wait_process_frames(10)
	assert_false(g.hunters.active())


func test_paying_and_fighting():
	c.credits = 4000
	var info := {"name": "SNARE", "entity": "halberd", "company": "Halberd Security", "rating": 5, "boxes": 7}
	Intel.add_heat(c, "halberd", 9)
	assert_eq(Hunters.payoff(c), 600)
	assert_true(Hunters.pay(c, info))
	assert_eq(c.credits, 3400)
	var wins := 0
	for s in 40:
		var cc := Career.create("x", load("res://data/decker_premade.tres"), &"balanced")
		cc.credits = 1000
		if Hunters.fight(cc, info, Dice.new(s + 1)).won:
			wins += 1
		else:
			assert_lt(cc.credits, 1000, "they take a cut")
	assert_between(wins, 4, 36, "a real fight: winnable, not certain")


func test_main_offers_the_choice_and_losing_sends_you_home():
	var main: Main = load("res://scenes/main/main.tscn").instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	main.career = c
	main.look = c.look
	main.enter_deepnet()
	await wait_process_frames(2)
	main._on_hunter_caught({"name": "SNARE", "entity": "halberd", "company": "Halberd Security", "rating": 4})
	await wait_process_frames(1)
	assert_true(main.node_panel is HunterPanel)
	(main.node_panel as HunterPanel).sent_home.emit()
	await wait_process_frames(2)
	assert_eq(main.state, &"interior")
	assert_eq(main.interior_node, &"sprawl_safehouse")


func test_a_hunter_can_flatline_you():
	var main: Main = load("res://scenes/main/main.tscn").instantiate()
	add_child_autofree(main)
	await wait_process_frames(1)
	main.career = c
	main.look = c.look
	main.enter_deepnet()
	await wait_process_frames(2)
	main._on_hunter_caught({"name": "SNARE", "entity": "halberd", "company": "Halberd Security", "rating": 6})
	await wait_process_frames(1)
	(main.node_panel as HunterPanel).flatlined.emit()
	await wait_process_frames(2)
	assert_eq(main.state, &"result")
	assert_eq(main.result_title(), "Flatlined")
	assert_null(main.career, "the career ends here")
