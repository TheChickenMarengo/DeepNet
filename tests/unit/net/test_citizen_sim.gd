extends GutTest
## People with places to go: the simulation behind the crowds.

const Act := CitizenSim.Act
const NOWHERE := Vector3(9999, 0, 9999)


func _sim(did := &"core", count := 120, seed_value := 77) -> CitizenSim:
	return CitizenSim.create(StreetMap.create(NetMap.load_default(), did), CitizenSim.mood(did), count, seed_value)


func _run(s: CitizenSim, seconds: float, player := NOWHERE, each := Callable()) -> void:
	for i in roundi(seconds / 0.1):
		s.advance(0.1, player)
		if each.is_valid():
			each.call()


func _plaza(s: CitizenSim) -> Vector3:
	return s.streets.at(&"core_plaza")


func test_same_seed_same_city():
	var a := _sim()
	var b := _sim()
	for s in [a, b]:
		s.seed_mid_activity(_plaza(s))
		_run(s, 60.0, _plaza(s))
	var same := true
	for i in a.citizens.size():
		same = same and a.citizens[i].pos == b.citizens[i].pos and a.citizens[i].act == b.citizens[i].act
	assert_true(same)


func test_citizens_reach_their_goals():
	var s := _sim()
	s.seed_mid_activity(_plaza(s))
	var first := {}
	var went := {}
	for c in s.citizens:
		first[c.id] = c.stop
	_run(s, 300.0, _plaza(s), func():
		for c in s.citizens:
			if c.stop != first[c.id] or c.act in [Act.INSIDE, Act.RIDE]:
				went[c.id] = true)
	assert_gte(went.size(), int(s.citizens.size() * 0.8), "%d of %d got somewhere" % [went.size(), s.citizens.size()])


func test_every_activity_happens():
	var wanted := {&"core": [Act.WALK, Act.LOOK, Act.TALK, Act.QUEUE, Act.RIDE, Act.INSIDE],
		&"strip": [Act.DANCE, Act.TALK], &"harbour": [Act.WORK], &"sprawl": [Act.WORK, Act.TALK, Act.QUEUE]}
	for did in wanted:
		var s := _sim(did)
		var seen := {}
		_run(s, 200.0, NOWHERE, func():
			for c in s.citizens:
				seen[c.act] = true)
		for act in wanted[did]:
			assert_true(seen.has(act), "%s: %s" % [did, Act.find_key(act)])


func test_busy_from_the_first_moment():
	for did in [&"core", &"sprawl", &"harbour", &"strip"]:
		var s := _sim(did)
		s.seed_mid_activity(s.streets.at(s.streets.stops[0]))
		var acts := {}
		for c in s.citizens:
			acts[c.act] = acts.get(c.act, 0) + 1
		assert_gte(acts.size(), 4, "%s: a mix of activities" % did)
		assert_lte(acts.get(Act.OFFLINE, 0), int(s.citizens.size() * 0.25), did)


func test_people_gather_near_you():
	var s := _sim()
	s.seed_mid_activity(_plaza(s))
	_run(s, 120.0, _plaza(s))
	var near := s.citizens.filter(func(c): return c.seen() and c.pos.distance_to(_plaza(s)) < 60.0).size()
	assert_gte(near, 25, "%d people around you" % near)


func test_queue_moves_up():
	var s := _sim()
	s.seed_mid_activity(_plaza(s))
	var state := {"front": {}, "worst": 0.0, "longest": 0, "ok": true}
	_run(s, 180.0, NOWHERE, func():
		for gate in s.queues:
			var q: Array = s.queues[gate]
			state.longest = maxi(state.longest, q.size())
			for i in q.size():
				state.ok = state.ok and q.count(q[i]) == 1 and s.citizens[q[i]].act == Act.QUEUE
			var front: int = q[0] if not q.is_empty() else -1
			var was: Array = state.front.get(gate, [-1, 0.0])
			state.front[gate] = [front, was[1] + 0.1 if front == was[0] and front >= 0 else 0.0]
			state.worst = maxf(state.worst, state.front[gate][1]))
	assert_true(state.ok, "each person is in the queue once, and queueing")
	assert_between(state.longest, 2, CitizenSim.QUEUE_MAX)
	assert_lte(state.worst, 7.2, "the front goes through")
	for gate in s.queues:
		for i in s.queues[gate].size():
			var c: CitizenSim.Citizen = s.citizens[s.queues[gate][i]]
			assert_lt(c.pos.distance_to(s.streets.queue_spot(gate, i)), 9.0, "in line at %s" % gate)


func test_groups_face_each_other():
	var s := _sim(&"sprawl")
	s.seed_mid_activity(s.streets.at(&"sprawl_safehouse"))
	var bad := []
	var seen := [0]
	_run(s, 120.0, NOWHERE, func():
		var talking := {}
		for c in s.citizens:
			if c.act == Act.TALK:
				talking[c.group] = talking.get(c.group, 0) + 1
				var to: Vector3 = s.groups[c.group].centre - c.pos
				if absf(angle_difference(c.yaw, atan2(to.x, to.z))) > deg_to_rad(20):
					bad.append(c.id)
		seen[0] = maxi(seen[0], talking.size())
		for g in talking:
			if talking[g] < 2 or talking[g] > 4:
				bad.append("group of %d" % talking[g]))
	assert_gt(seen[0], 2, "several groups at once")
	assert_eq(bad.size(), 0, str(bad.slice(0, 5)))


func test_nobody_walks_through_you():
	var s := _sim()
	s.seed_mid_activity(_plaza(s))
	var you := _plaza(s) + Vector3(1.5, 0, -8)
	var close := {}
	var worst := [0.0]
	_run(s, 120.0, you, func():
		for c in s.citizens:
			var near: bool = c.seen() and c.act != Act.RIDE and c.pos.distance_to(you) < 0.6
			close[c.id] = close.get(c.id, 0.0) + 0.1 if near else 0.0
			worst[0] = maxf(worst[0], close[c.id]))
	assert_lte(worst[0], 0.5)


func test_blocked_door_or_queue_recovers():
	for you in ["door", "queue"]:
		var s := _sim()
		var at: Vector3 = s.streets.door(&"core_mixer") if you == "door" else s.streets.queue_spot(&"gate_kessler", 0)
		s.seed_mid_activity(at)
		var held := {}
		var worst := [0.0]
		_run(s, 90.0, at, func():
			for c in s.citizens:
				var h: Array = held.get(c.id, [Vector3.INF, 0.0])
				if c.act == Act.WALK and c.pos.distance_to(h[0]) < 0.5:
					h[1] += 0.1
				else:
					h = [c.pos, 0.0]
				held[c.id] = h
				worst[0] = maxf(worst[0], h[1]))
		assert_lte(worst[0], 8.0, "standing on the %s: nobody walks on the spot for long" % you)


func test_long_frame_does_not_teleport():
	var s := _sim()
	s.seed_mid_activity(_plaza(s))
	for round in 20:
		_run(s, 3.0, _plaza(s))
		var before := {}
		for c in s.citizens:
			before[c.id] = [c.pos, c.act]
		s.advance(30.0, _plaza(s))
		for c in s.citizens:
			var b: Array = before[c.id]
			if c.act in [Act.OFFLINE, Act.INSIDE] or b[1] in [Act.OFFLINE, Act.INSIDE]:
				continue
			var far := 45.0 if Act.RIDE in [c.act, b[1]] else 5.0
			if c.pos.distance_to(b[0]) > far:
				fail_test("%s moved %.1f m" % [Act.find_key(c.act), c.pos.distance_to(b[0])])
	pass_test("no jumps")


func test_dead_zone_is_almost_empty():
	var s := _sim(&"deadzone")
	assert_eq(s.citizens.size(), 1)
	var you := s.streets.at(&"dead_landing")
	s.seed_mid_activity(you)
	var c := s.citizens[0]
	_run(s, 60.0, you)
	assert_true(c.seen(), "someone is out there")
	assert_between(c.pos.distance_to(you), 59.0, 91.0)
	_run(s, 1.0, c.pos + Vector3(30, 0, 0))
	assert_false(c.seen(), "and gone when you come near")
	_run(s, 50.0, you)
	assert_false(c.seen(), "for a while")


func test_it_is_cheap():
	var s := _sim(&"strip")
	s.seed_mid_activity(s.streets.at(&"strip_arrivals"))
	var t := Time.get_ticks_usec()
	for i in 600:
		s.advance(0.016, s.streets.at(&"strip_arrivals"))
	var each := (Time.get_ticks_usec() - t) / 600.0
	gut.p("PRINT advance(0.016) with %d citizens: %.0f us" % [s.citizens.size(), each])
	assert_lt(each, 4000.0, "well inside a frame even on a busy test machine")
