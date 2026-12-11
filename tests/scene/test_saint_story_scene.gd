extends GutTest
## Story chapter A in the running game: Benali finds you in the Dead Zone, and
## the Registry's claim closes Friendloop's gate.

var c: Career


func before_each():
	c = Career.create("Vex", load("res://data/decker_premade.tres"), &"balanced")


func _main() -> Main:
	var main: Main = load("res://scenes/main/main.tscn").instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	main.career = c
	main.look = c.look
	main.enter_deepnet()
	await wait_process_frames(2)
	return main


func test_benali_steps_out_in_the_dead_zone():
	c.flags["saint"] = {"step": SaintStory.BENALI, "rom": "lies"}
	c.discovered[&"dead_landing"] = true
	var main: Main = await _main()
	var g: Grid = main.world
	await wait_seconds(2.5)
	assert_false(main.node_panel is StoryPanel, "not in the Core")
	assert_true(g.travel_to(&"dead_landing"))
	await wait_process_frames(3)
	await wait_seconds(2.5)
	assert_true(main.node_panel is StoryPanel, "Benali appears")
	(main.node_panel.find_child("Refuse", true, false) as Button).pressed.emit()
	assert_eq(SaintStory.step(c), SaintStory.RAID)
	assert_eq(SaintStory.choice(c, "benali"), "refused")


func test_friendloop_is_closed_once_claimed():
	c.flags["saint"] = {"step": SaintStory.INFORMANT, "claimed": true}
	c.discovered[&"gate_friendloop"] = true
	var main: Main = await _main()
	var g: Grid = main.world
	var label: Label3D = null
	for l in g.find_children("*", "Label3D", true, false):
		if (l as Label3D).text.begins_with("REGISTRY LAND"):
			label = l
	assert_not_null(label, "the gate says it's closed")
	var said := []
	g.message.connect(func(t): said.append(t))
	var ran := []
	g.free_run.connect(func(h): ran.append(h))
	g.set_near("Friendloop")
	g.try_interact()
	assert_true(ran.is_empty(), "no way in")
	assert_string_contains(said[0], "Closed by Warden order")


func test_the_hud_shows_the_story_objective():
	c.flags["saint"] = {"step": SaintStory.COMMONS}
	var main: Main = await _main()
	await wait_process_frames(2)
	var s := main.city_hud.find_child("Story", true, false) as Label
	assert_true(s.visible)
	assert_string_contains(s.text, "Commons")


func test_every_story_run_starts():
	for s in [SaintStory.REGISTRY, SaintStory.COMMONS, SaintStory.RAID]:
		c.flags["saint"] = {"step": s, "benali": "refused"}
		var main: Main = await _main()
		var j := SaintStory.job(c)
		main.current_job = j
		main.start_run(j)
		await wait_process_frames(5)
		assert_eq(main.state, &"run", String(j.id))
		assert_not_null(main.run, String(j.id))
		assert_eq(main.run.host.id, j.host.id)
		main.queue_free()
		await wait_process_frames(2)
