extends GutTest
## Rooms full of people with something to do.

const ROOMS: Array[StringName] = [&"strip_concert", &"strip_arena", &"strip_casino", &"strip_arcade", &"sprawl_arcade", &"harbour_bazaar",
	&"sprawl_pawn", &"harbour_market", &"sprawl_chat", &"core_mixer", &"strip_karaoke", &"dead_chat"]


func _room(nid: StringName) -> InteriorScene:
	var n: Dictionary = NetMap.load_default().node(nid)
	var s := InteriorScene.new().setup(n, Career.create("Vex", load("res://data/decker_premade.tres"), &"balanced"), Color(0.3, 0.9, 1.0))
	add_child_autofree(s)
	return s


func _crowd(s: InteriorScene) -> IndoorCrowd:
	return s.find_child("IndoorCrowd", false, false)


func _clip(p: Dictionary) -> String:
	return (p.ap as AnimationPlayer).current_animation


func test_every_room_has_busy_people_who_leave_you_room():
	for nid in ROOMS:
		var s := _room(nid)
		var c := _crowd(s)
		assert_not_null(c, nid)
		assert_between(c.people.size(), 2, IndoorCrowd.MOST, nid)
		var before := c.people.map(func(p): return p.ap.current_animation_position)
		await wait_seconds(0.3)
		for i in c.people.size():
			var p: Dictionary = c.people[i]
			assert_ne(_clip(p), "", "%s: person %d is doing something" % [nid, i])
			assert_ne(p.ap.current_animation_position, before[i], "%s: person %d moves" % [nid, i])
			for use in s._uses:
				var d := Vector2(p.home.x - use.position.x, p.home.z - use.position.z).length()
				assert_gte(d, 1.2, "%s: person %d leaves room at %s" % [nid, i, use.name])
		s.queue_free()
		await wait_process_frames(1)


func test_pulse_hall_dances_facing_the_stage():
	var c := _crowd(_room(&"strip_concert"))
	assert_eq(c.people.size(), 14)
	var front := 0
	for p in c.people:
		assert_eq(StringName(_clip(p)), Clips.resolve(p.ap, &"Dance_Loop"))
		assert_lt(cos(p.yaw), -0.7, "facing the stage")
		front += 1 if p.home.z < -2.0 else 0
	assert_gte(front, 9, "thickest near the stage")


func test_the_arena_cheers_a_blow():
	var s := _room(&"strip_arena")
	var c := _crowd(s)
	var fight: ArenaFight = s.find_child("ArenaFight", false, false)
	fight.set_process(false)
	for p in c.people:
		p.showy = false
	fight.strike()
	await wait_for_signal(fight.blow, 2.0)
	var cheered := {}
	for i in 45:
		await wait_process_frames(1)
		for k in c.people.size():
			if c.people[k].back > 0.0:
				cheered[k] = true
	await wait_seconds(0.4)
	for k in c.people.size():
		if c.people[k].back > 0.0:
			cheered[k] = true
	assert_gte(cheered.size(), 5, "%d of %d cheer" % [cheered.size(), c.people.size()])
	await wait_seconds(2.5)
	for p in c.people:
		assert_eq(StringName(_clip(p)), Clips.resolve(p.ap, &"Idle_Loop"), "back to watching")
		assert_almost_eq(p.rig.position.y, p.home.y, 0.01, "feet on the stand")


func test_browsers_move_and_never_enter_a_stall():
	var c := _crowd(_room(&"harbour_bazaar"))
	var walked := {}
	c.set_process(false)
	for i in 800:
		for k in c.people.size():
			walked[k] = walked.get(k, 0.0)
		var before := c.people.map(func(p): return p.rig.position)
		c._process(0.05)
		for k in c.people.size():
			var at: Vector3 = c.people[k].rig.position
			walked[k] += at.distance_to(before[k])
			for stall in 6:
				var o := at - Vector3(-10.0 + (stall % 3) * 10.0, 0, -7.0 + (stall / 3) * 9.0)
				if absf(o.x) < 2.7 and absf(o.z) < 1.0:
					fail_test("browser %d is in stall %d" % [k, stall])
	for k in walked:
		assert_gt(walked[k], 2.0, "browser %d gets about" % k)


func test_sitters_are_on_their_seats():
	for nid in [&"sprawl_chat", &"strip_casino", &"strip_karaoke"]:
		var s := _room(nid)
		await wait_seconds(0.2)
		var seated := 0
		for p in _crowd(s).people:
			if p.act == &"sit_talk":
				seated += 1
				var sk: Skeleton3D = p.rig.find_children("*", "Skeleton3D", true, false)[0]
				var hips: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("DEF-hips"))).origin
				assert_almost_eq(hips.y, 0.5, 0.15, nid)
		assert_gte(seated, 2, nid)
