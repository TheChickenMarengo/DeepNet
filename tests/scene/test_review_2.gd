extends GutTest
## Regression tests for the second review (home, hunters, atmosphere).

var c: Career


func before_each():
	c = Career.create("Vex", load("res://data/decker_premade.tres"), &"balanced")


func test_hunter_panel_cant_be_dismissed_and_a_loss_goes_home():
	var p := HunterPanel.new().for_hunter({"name": "SNARE", "entity": "halberd", "company": "Halberd Security", "rating": 6, "boxes": 5})
	p.setup("Caught", c)
	add_child_autofree(p)
	await wait_process_frames(1)
	assert_false((p.find_child("Close", true, false) as Button).visible, "no walking away")
	var closed := [false]
	p.closed.connect(func(): closed[0] = true)
	var ev := InputEventAction.new()
	ev.action = "menu"
	ev.pressed = true
	p._unhandled_input(ev)
	assert_false(closed[0], "Esc doesn't close it either")
	p._result = {"won": false, "text": "lost"}
	p.rebuild()
	assert_false((p.find_child("Close", true, false) as Button).visible)
	assert_not_null(p.find_child("Home", true, false))


func test_hunters_wait_while_you_are_in_a_menu():
	Intel.add_heat(c, "halberd", 9)
	var g: Grid = preload("res://scenes/grid/grid.tscn").instantiate()
	g.setup(null)
	g.career = c
	add_child_autofree(g)
	await wait_process_frames(2)
	g.hunters.spawn("halberd")
	g.hunters.hunter.global_position = g.persona.global_position + Vector3(1, 0, 0)
	g.persona.input_enabled = false
	var got := []
	g.hunters.caught.connect(func(i): got.append(i))
	await wait_seconds(1.2)
	assert_eq(got.size(), 0)


func test_pet_appears_right_after_decorating():
	var main: Main = load("res://scenes/main/main.tscn").instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	c.credits = 5000
	main.career = c
	main.look = c.look
	main.enter_interior(&"sprawl_safehouse")
	await wait_process_frames(2)
	assert_null(main.world.get_node_or_null("Pet"))
	Home.get_pet(c, "fox")
	main._refresh_pet()
	assert_not_null(main.world.get_node_or_null("Pet"))
	Home.dismiss_pet(c)
	main._refresh_pet()
	await wait_process_frames(1)
	assert_null(main.world.get_node_or_null("Pet"))


func test_signs_come_back_whole_when_you_leave():
	var g: Grid = preload("res://scenes/grid/grid.tscn").instantiate()
	g.setup(null)
	add_child_autofree(g)
	await wait_process_frames(3)
	var d: District = g.districts.get(g.current_district)
	var s: Label3D = d.signs[0]
	s.visible = false
	s.text = "BROKEN"
	g.touches._sign_district = g.current_district
	g.current_district = &"elsewhere"
	g.touches._sign_t = 1.0
	g.touches._tick_signs(0.1)
	assert_true(s.visible)
	assert_eq(s.text, String(s.get_meta("text")))
