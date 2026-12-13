extends GutTest
## City life: graffiti and sprays, your own sprays, trophies, storms and
## blackouts, and things that react to you.

var c: Career


func before_each():
	c = Career.new()


func _grid() -> Grid:
	var g: Grid = preload("res://scenes/grid/grid.tscn").instantiate()
	g.setup(null)
	g.career = c
	add_child_autofree(g)
	return g


func test_spray_designs_are_16px_pixel_art():
	for id in Graffiti.DESIGNS:
		var d: Dictionary = Graffiti.DESIGNS[id]
		assert_eq((d.rows as Array).size(), 16, id)
		for row in d.rows:
			assert_eq(String(row).length(), 16, "%s row" % id)
			for ch in String(row):
				assert_true(ch == "." or d.pal.has(ch), "%s uses %s" % [id, ch])
		assert_eq(Graffiti.texture(id).get_width(), 16)


func test_tangle_walls_get_street_art():
	var d := SprawlDistrict.new().setup(NetMap.load_default(), &"sprawl", 1001)
	add_child_autofree(d)
	d.build()
	assert_gt(d.get_children().filter(func(n): return n.is_in_group(&"tags")).size(), 10)
	assert_gt(d.get_children().filter(func(n): return n.is_in_group(&"sprays")).size(), 5)


func test_player_sprays_are_saved_and_come_back():
	var g := _grid()
	await wait_process_frames(2)
	g.persona.global_position = Vector3(-1100, 0.1, -100)
	g._update_streaming(true)
	await wait_process_frames(2)
	c.flags["spray_design"] = "duck"
	assert_true(g.place_player_spray(Vector3(-1110, 2, -120), Vector3(0, 0, 1)))
	var saved := Graffiti.player_sprays(c, &"sprawl")
	assert_eq(saved.size(), 1)
	assert_eq(saved[0].design, "duck")
	var g2 := _grid()
	g2.persona.global_position = Vector3(-1100, 0.1, -100)
	g2._update_streaming(true)
	await wait_process_frames(2)
	assert_eq(g2.get_tree().get_nodes_in_group(&"player_sprays").size() >= 1, true)


func test_spray_limit():
	for i in Graffiti.PLAYER_LIMIT + 5:
		Graffiti.add_player_spray(c, &"core", Vector3(i, 0, 0), Vector3.BACK)
	assert_eq((c.flags.sprays as Array).size(), Graffiti.PLAYER_LIMIT)
	assert_eq(c.flags.sprays[0].p[0], 5.0, "the oldest fade first")


func test_a_win_leaves_your_sigil_at_the_gate():
	var job := JobBoard.free_job(load("res://data/host_redline.tres"))
	var run := RunState.new(job, c.decker, c.deck, Dice.new(1))
	run.deckers_beaten.append("ivo_petrov")
	Payout.apply(c, job, run, &"success")
	assert_true(c.has_item("trophies", "gate_redline"))
	var g := _grid()
	await wait_process_frames(1)
	assert_not_null(g.find_child("Trophy_gate_redline", false, false))


func test_storm_and_blackout_come_and_go():
	var g := _grid()
	await wait_process_frames(2)
	var base := g.env.ambient_light_energy
	g.force_event(&"storm")
	assert_true(g.weather.code_rain.emitting)
	g.weather.lightning()
	assert_gt(g.weather._bolts.size(), 0)
	g.force_event(&"blackout")
	assert_false(g.weather.code_rain.emitting, "the storm ended")
	await wait_process_frames(3)
	assert_lt(g.env.ambient_light_energy, base)
	g._end_event()
	assert_false(g.weather.active())
	assert_almost_eq(g.env.ambient_light_energy, base, 0.01)


func test_doors_open_as_you_come_near():
	var g := _grid()
	await wait_process_frames(2)
	var veil: Node3D = g.get_tree().get_nodes_in_group(&"facade_veil")[0]
	g.persona.global_position = veil.global_position + Vector3(0, -1.9, 3)
	await wait_process_frames(30)
	assert_true(veil.get_meta("open", false))
	assert_lt(veil.scale.y, 1.0)


func test_dashing_scatters_the_cookie_drones():
	var g := _grid()
	await wait_process_frames(2)
	g.persona.global_position = Vector3(0, 0.1, 20)
	g.persona.velocity = Vector3(30, 0, 0)
	await wait_process_frames(2)
	assert_gt(g.touches.scatter, 0.0)


func test_travelling_to_a_ruin_lands_you_on_its_platform():
	var g := _grid()
	for nid in g.map.nodes:
		g.discovered[nid] = true
	await wait_process_frames(2)
	for gid in [&"gate_commons", &"gate_friendloop", &"gate_mutual"]:
		assert_true(g.travel_to(gid))
		await wait_physics_frames(40)
		assert_gt(g.persona.global_position.y, g.map.node(gid).pos.y - 4.0, "%s: still standing" % gid)
		assert_true(g.persona.is_on_floor(), String(gid))
