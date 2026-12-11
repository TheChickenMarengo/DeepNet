extends GutTest

var grid: Grid
var job: JobDef

func before_each():
	job = load("res://data/job_halvorsen_ledger.tres")
	grid = preload("res://scenes/grid/grid.tscn").instantiate()
	grid.setup(job)
	add_child_autofree(grid)

func test_builds_four_icons_and_persona():
	assert_not_null(grid.icon_area("Kessler-Mori Financial"))
	assert_not_null(grid.persona)

func test_interact_at_kessler_mori_chooses_host():
	watch_signals(grid)
	grid.set_near("Kessler-Mori Financial")
	assert_true(grid.try_interact())
	assert_signal_emitted_with_parameters(grid, "host_chosen", [job.host])

func test_other_icons_have_no_contract():
	watch_signals(grid)
	grid.set_near("Redline Clinic")
	assert_false(grid.try_interact())
	assert_signal_not_emitted(grid, "host_chosen")
	assert_signal_emitted(grid, "message")

func test_interact_far_from_icons_does_nothing():
	assert_false(grid.try_interact())

func test_you_stand_on_the_street():
	await wait_physics_frames(3)
	for i in 30:
		grid.persona.step(1.0 / 60.0)
	assert_true(grid.persona.is_on_floor())
	assert_almost_eq(grid.persona.global_position.y, 0.0, 0.2)

func test_highways_can_be_ridden():
	assert_gte(grid.highways.size(), 3)
	for h in grid.highways:
		assert_true(h.is_in_group(Runner.RAIL_GROUP))

func test_the_avenue_to_kessler_mori_is_open():
	var space := grid.get_world_3d().direct_space_state
	await wait_physics_frames(2)
	var q := PhysicsRayQueryParameters3D.create(Vector3(0, 1.0, 15), Vector3(0, 1.0, -205))
	q.exclude = [grid.persona.get_rid()]
	assert_true(space.intersect_ray(q).is_empty(), "nothing blocks the street")

func test_only_nearby_districts_are_built():
	assert_true(grid.is_built(&"core"))
	assert_false(grid.is_built(&"sprawl"))
	assert_false(grid.is_built(&"deadzone"))

func test_start_node_is_discovered_others_are_not():
	assert_true(grid.discovered.has(&"core_plaza"))
	assert_false(grid.discovered.has(&"sprawl_safehouse"))

func test_cannot_travel_to_an_undiscovered_node():
	assert_false(grid.travel_to(&"sprawl_safehouse"))

func test_travel_builds_the_district_and_frees_the_old_one():
	grid.discovered[&"sprawl_safehouse"] = true
	watch_signals(grid)
	assert_true(grid.travel_to(&"sprawl_safehouse"))
	assert_signal_emitted(grid, "traveled")
	assert_true(grid.is_built(&"sprawl"))
	assert_false(grid.is_built(&"core"), "the Core is far away now")
	assert_eq(grid.current_district, &"sprawl")
	assert_lt(grid.persona.global_position.distance_to(grid.map.node(&"sprawl_safehouse").pos), 8.0)

func test_you_land_on_floor_after_travel():
	grid.discovered[&"harbour_market"] = true
	grid.travel_to(&"harbour_market")
	await wait_physics_frames(3)
	for i in 40:
		grid.persona.step(1.0 / 60.0)
	assert_true(grid.persona.is_on_floor())

func test_dead_zone_landing_is_solid():
	grid.discovered[&"dead_landing"] = true
	grid.travel_to(&"dead_landing")
	await wait_physics_frames(3)
	for i in 40:
		grid.persona.step(1.0 / 60.0)
	assert_true(grid.persona.is_on_floor())
	assert_almost_eq(grid.persona.global_position.y, 0.0, 0.3)

func test_dead_zone_chains_are_jumpable():
	grid.discovered[&"dead_landing"] = true
	grid.travel_to(&"dead_landing")
	var dz: DeadZoneDistrict = grid.districts[&"deadzone"]
	assert_gt(dz.tiles.size(), 20)
	# Every tile has a neighbour within a running jump (except where chains start).
	for t in dz.tiles:
		var best := INF
		for o in dz.tiles:
			if o == t:
				continue
			var flat := Vector2(o.position.x - t.position.x, o.position.z - t.position.z).length()
			if o.position.y - t.position.y <= DeadZoneDistrict.MAX_RISE + 0.01:
				best = minf(best, flat)
		assert_lt(best, 30.0, "a tile near %s" % t.position)

func test_walking_near_a_node_discovers_it():
	watch_signals(grid)
	grid.persona.global_position = grid.map.node(&"core_jobs").pos + Vector3(3, 0.1, 3)
	grid._check_discovery()
	assert_true(grid.discovered.has(&"core_jobs"))
	assert_signal_emitted(grid, "node_discovered")

func test_falling_into_the_void_puts_you_back():
	grid.persona.global_position = Vector3(0, -200, 2000)
	grid._physics_process(1.0 / 60.0)
	assert_gt(grid.persona.global_position.y, -10.0)

func test_host_alert_makes_its_gate_pulse():
	grid.set_host_alert(&"gate_kessler", 2)
	grid._process(0.3)
	var g: Dictionary = grid._gates[&"gate_kessler"]
	assert_ne(g.light.light_energy, g.base_energy)

func test_news_reaches_the_tickers():
	grid.post_news("TEST // A breach at Redline")
	assert_true(grid._ticker_text.begins_with("TEST // A breach at Redline"))

func test_other_public_nodes_describe_themselves():
	watch_signals(grid)
	grid.set_near("Your Server")
	assert_false(grid.try_interact())
	assert_signal_emitted(grid, "message")

func _career_grid() -> Career:
	var c := Career.create("Vex", CareerRules.recommended_decker(), &"balanced")
	grid.queue_free()
	grid = preload("res://scenes/grid/grid.tscn").instantiate()
	grid.setup(job, c.discovered)
	grid.career = c
	add_child_autofree(grid)
	return c

func test_career_public_nodes_open_panels():
	_career_grid()
	watch_signals(grid)
	grid.set_near("Your Server")
	grid.try_interact()
	assert_signal_emitted_with_parameters(grid, "node_used", [&"sprawl_safehouse"])

func test_caches_spawn_and_pay_once():
	var c := _career_grid()
	assert_gt(grid.caches.size(), 0, "the Core has caches")
	var cid: String = grid.caches.keys()[0]
	var before := c.credits + c.owned.size()
	grid.collect_cache(cid)
	assert_gt(c.credits + c.owned.size(), before)
	assert_true(c.has_item("caches", cid))
	var after := c.credits
	grid.collect_cache(cid)
	assert_eq(c.credits, after, "once only")

func test_every_district_has_cache_spots():
	_career_grid()
	for did in [&"sprawl", &"harbour", &"deadzone"]:
		grid.discovered[grid.map.nodes_in(did)[0]] = true
		grid.travel_to(grid.map.nodes_in(did)[0])
		var n := 0
		for cid in grid.caches:
			if String(cid).begins_with(String(did)):
				n += 1
		assert_gt(n, 0, "%s has caches" % did)

func test_courier_delivers_for_credits_and_blocks_travel():
	var c := _career_grid()
	assert_true(grid.start_courier())
	assert_true(grid.courier_active())
	assert_false(grid.travel_to(&"core_plaza"), "no map travel while carrying")
	var before := c.credits
	grid.persona.global_position = grid.map.node(grid.courier_target).pos
	grid._tick_courier(0.1)
	assert_false(grid.courier_active())
	assert_gt(c.credits, before)

func test_courier_fails_when_time_runs_out():
	var c := _career_grid()
	grid.start_courier()
	var before := c.credits
	grid._tick_courier(9999.0)
	assert_false(grid.courier_active())
	assert_eq(c.credits, before)

func test_tapping_a_highway_has_a_cooldown():
	_career_grid()
	grid.tap_highway()
	assert_gt(grid._tap_cd, 0.0)
	assert_eq(grid.tap_highway(), 0)

func test_couriers_are_capped_per_run():
	var c := _career_grid()
	for i in Career.COURIERS_PER_RUN:
		assert_true(grid.start_courier(), "packet %d" % i)
		grid._tick_courier(9999.0)
	assert_false(grid.start_courier(), "cap reached")
	c.runs += 1
	assert_true(grid.start_courier(), "a new run resets it")

func test_a_host_gate_without_a_job_offers_a_free_run():
	_career_grid()
	grid.job = null
	watch_signals(grid)
	grid.set_near("Rustjaw Collective")
	assert_true(grid.try_interact())
	assert_signal_emitted(grid, "free_run")
