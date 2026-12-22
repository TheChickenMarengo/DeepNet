extends GutTest
## Drawing the crowd: full bodies near you, cheap figures far away.

const Act := CitizenSim.Act
var settings: Node
var was := 1


func before_each():
	settings = get_node("/root/Settings")
	was = settings.crowd_density


func after_each():
	settings.crowd_density = was


func _grid() -> Grid:
	var g: Grid = preload("res://scenes/grid/grid.tscn").instantiate()
	g.setup(null)
	add_child_autofree(g)
	return g


func _renderer(sim: CitizenSim, pool := 24) -> CrowdRenderer:
	var r := CrowdRenderer.new()
	add_child_autofree(r)
	r.setup(pool)
	r.show_sim(sim)
	return r


func _sim(count := 120) -> CitizenSim:
	var s := CitizenSim.create(StreetMap.create(NetMap.load_default(), &"core"), CitizenSim.mood(&"core"), count, 21)
	s.seed_mid_activity(s.streets.at(&"core_plaza"))
	return s


func test_near_people_are_animated_far_are_not():
	var s := _sim()
	var r := _renderer(s, 200)
	var you := s.streets.at(&"core_plaza")
	for i in 100:
		s.advance(0.1, you)
		r.draw(you, 0.1)
	var near := 0
	for c in s.citizens:
		var d: float = c.pos.distance_to(you)
		if c.seen() and d < CrowdRenderer.NEAR:
			near += 1
			assert_not_null(r.rig_for(c.id))
		elif d > CrowdRenderer.FAR or not c.seen():
			assert_null(r.rig_for(c.id))
	assert_gt(near, 8)


func test_the_nearest_get_the_bodies_when_there_are_too_few():
	var s := _sim()
	var r := _renderer(s, 8)
	var you := s.streets.at(&"core_plaza")
	r.draw(you, 0.1)
	for kit in PersonaLook.KITS:
		var worn := []
		var bare := []
		for c in s.citizens:
			if c.seen() and c.kit == kit:
				(worn if r.rig_for(c.id) else bare).append(c.pos.distance_to(you))
		assert_eq(worn.size(), 4)
		assert_lte(worn.max(), bare.min() + 6.1, "nobody close is left as a cheap figure")


func test_pool_never_grows():
	var s := _sim()
	var r := _renderer(s)
	var you := s.streets.at(&"core_plaza")
	var kids := r.get_child_count()
	for i in 200:
		s.advance(0.1, you)
		r.draw(you, 0.1)
	assert_eq(r.pool.size(), 24)
	assert_eq(r.get_child_count(), kids)


func test_no_flip_flop_at_the_edge():
	var s := _sim(1)
	var r := _renderer(s)
	var c := s.citizens[0]
	c.act = Act.LOOK
	c.fade = 1.0
	for start in [20.0, 60.0]:
		c.pos = Vector3(start, 0, 0)
		r.draw(Vector3.ZERO, 0.1)
		var first := r.rig_for(0)
		var flips := 0
		for i in 40:
			c.pos = Vector3(35.0 if i % 2 == 0 else 39.0, 0, 0)
			r.draw(Vector3.ZERO, 0.1)
			flips += 1 if r.rig_for(0) != first else 0
		assert_eq(flips, 0, "from %d m" % start)


func test_fast_travel_is_busy_and_clean():
	var g := _grid()
	await wait_process_frames(3)
	assert_eq(g.life.sim_district, &"core")
	g.discovered[&"strip_arrivals"] = true
	assert_true(g.travel_to(&"strip_arrivals"))
	await wait_process_frames(2)
	assert_eq(g.life.sim_district, &"strip")
	var you := g.persona.global_position
	var near := g.life.sim.citizens.filter(func(c): return c.seen() and c.pos.distance_to(you) < 60.0).size()
	assert_gte(near, 10, "busy at once")
	for rig in g.life.crowd.pool:
		if rig.visible:
			assert_lt(rig.global_position.distance_to(you), CrowdRenderer.FAR + 1.0, "no bodies left behind")


func test_density_changes_live():
	settings.crowd_density = 1
	var g := _grid()
	await wait_process_frames(2)
	assert_eq(g.life.crowd.pool.size(), 24)
	assert_eq(g.life.sim.citizens.size(), 96, "120 people, times the Core's 0.8")
	var old: Node3D = g.life.crowd.pool[0]
	settings.crowd_density = 0
	await wait_process_frames(2)
	assert_eq(g.life.crowd.pool.size(), 12)
	assert_eq(g.life.sim.citizens.size(), 48)
	assert_false(is_instance_valid(old), "old bodies are gone")
	settings.crowd_density = 2
	await wait_process_frames(2)
	assert_eq(g.life.crowd.pool.size(), 34)


func test_rig_faces_where_it_walks():
	var s := _sim()
	var r := _renderer(s)
	var you := s.streets.at(&"core_plaza")
	var angles := []
	for i in 300:
		var before := {}
		for c in s.citizens:
			before[c.id] = c.pos
		s.advance(0.1, you)
		r.draw(you, 0.1)
		for c in s.citizens:
			var move: Vector3 = c.pos - before[c.id]
			if r.rig_for(c.id) and c.act == Act.WALK and move.length() > 0.08:
				angles.append(rad_to_deg(r.rig_for(c.id).global_basis.z.angle_to(move)))
	angles.sort()
	assert_gt(angles.size(), 200)
	assert_lt(angles[int(angles.size() * 0.9)], 25.0, "nine steps in ten (the rest are turning a corner)")
