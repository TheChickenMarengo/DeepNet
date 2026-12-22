extends GutTest
## Where citizens can walk, queue, enter and ride.

const BUSY: Array[StringName] = [&"core", &"sprawl", &"harbour", &"strip"]


func test_paths_join_up_and_stay_in_the_district():
	var m := NetMap.load_default()
	for did in BUSY:
		var s := StreetMap.create(m, did)
		assert_gt(s.stops.size(), 3)
		for a in s.stops:
			for b in s.stops:
				if a == b:
					continue
				var p := s.path(a, b)
				assert_gt(p.size(), 1, "%s to %s" % [a, b])
				var ok := true
				for q in p:
					ok = ok and m.district_at(q) == did and q.y == 0.0
				assert_true(ok, "%s to %s stays on the district's ground" % [a, b])
				var back := s.path(b, a).duplicate()
				back.reverse()
				assert_eq(back, p, "the same street both ways")


func test_queues_doors_and_pads():
	var m := NetMap.load_default()
	var core := StreetMap.create(m, &"core")
	assert_almost_eq(core.queue_spot(&"gate_kessler", 0).distance_to(core.queue_spot(&"gate_kessler", 1)), 1.3, 0.01)
	assert_ne(core.door(&"core_mixer"), Vector3.INF, "a lounge has a door")
	assert_eq(core.door(&"core_info"), Vector3.INF, "a message board does not")
	assert_eq(core.pads().size(), 4, "highways to the other four districts")
	for did in [&"sprawl", &"harbour", &"strip"]:
		var pads := StreetMap.create(m, did).pads()
		assert_eq(pads.size(), 1, "%s has the stream back to the Core" % did)
		assert_eq(m.district_at(pads[0].start), did)


func test_the_dead_zone_has_only_its_landing():
	assert_eq(StreetMap.create(NetMap.load_default(), &"deadzone").stops, [&"dead_landing"] as Array[StringName])


func test_gather_spots_are_near_and_in_front_of_doors():
	var s := StreetMap.create(NetMap.load_default(), &"strip")
	var dice := Dice.new(5)
	for stop in s.stops:
		for i in 40:
			var p := s.gather_spot(stop, dice)
			assert_between(p.distance_to(s.at(stop)), 3.99, 14.01)
			if s.door(stop) != Vector3.INF:
				assert_gt(p.z, s.at(stop).z, "in front of %s" % stop)
