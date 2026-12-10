extends GutTest

var rs: RunState
var dice: Dice
var hs: HostScene

func before_each():
	dice = Dice.new(1)
	rs = RunState.new(load("res://data/job_halvorsen_ledger.tres"), load("res://data/decker_premade.tres"), load("res://data/deck_premade.tres"), dice)
	hs = preload("res://scenes/host/host_scene.tscn").instantiate()
	add_child_autofree(hs)
	hs.setup(rs)

func _log_on():
	var vals: Array[int] = []
	for i in 5:
		vals.append_array([6, 1] as Array[int])
	for i in 8:
		vals.append(1)
	dice.force_next(vals)
	rs.start_operation(&"log_on", 0)
	rs.tick(3.0)

func test_one_room_per_node():
	assert_eq(hs.rooms.size(), 5)
	assert_eq(hs.room_areas.size(), 5)

func test_entering_room_moves_run():
	_log_on()
	dice.force_next([1, 1, 1, 1] as Array[int])
	hs.on_persona_entered_node(&"nave")
	assert_eq(rs.current_node, &"nave")

func test_refused_move_emits_and_pushes_back():
	watch_signals(hs)
	hs.on_persona_entered_node(&"nave")   # not logged on
	assert_signal_emitted(hs, "move_refused")
	assert_eq(rs.current_node, &"entry")

func test_ic_spawn_creates_avatar_in_entry_room():
	_log_on()
	rs.tally.add(5)
	assert_eq(hs.avatars.size(), 1)
	var av: ICAvatar = hs.avatars.values()[0]
	assert_lt(av.position.distance_to(hs.room_center(&"entry")), 6.0)

func test_data_store_in_file_room():
	var store := hs.get_node("DataStore") as Node3D
	assert_eq(store.position, hs.room_center(&"vault"))

func test_hunting_ic_closes_in_within_your_room():
	_log_on()
	rs.tally.add(5)   # Watcher spawns hunting in the entry room, where you are
	var who: ICInstance = rs.ic[0]
	var av: ICAvatar = hs.avatars[who]
	hs.persona.global_position = hs.room_center(&"entry") + Vector3(7, 0.1, 7)
	var start := av.global_position.distance_to(hs.persona.global_position)
	for i in 120:
		hs._physics_process(1.0 / 60.0)
		av._process(1.0 / 60.0)
	assert_lt(av.global_position.distance_to(hs.persona.global_position), minf(start, rs.detection_radius()))


func test_every_room_has_a_floor():
	await wait_physics_frames(2)
	var space := hs.get_world_3d().direct_space_state
	for id in hs.rooms:
		var c: Vector3 = hs.room_center(id) + Vector3(3, 0, 3)
		var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 2, 0), c - Vector3(0, 2, 0))
		q.exclude = [hs.persona.get_rid()]
		assert_false(space.intersect_ray(q).is_empty(), "floor in %s" % id)

func test_passages_are_walkable():
	await wait_physics_frames(2)
	var space := hs.get_world_3d().direct_space_state
	var a := hs.room_center(&"entry")
	var b := hs.room_center(&"nave")
	var mid := Vector3(0, 0, -16)    # between the narthex and the nave
	var q := PhysicsRayQueryParameters3D.create(mid + Vector3(0, 3, 0), mid - Vector3(0, 3, 0))
	q.exclude = [hs.persona.get_rid()]
	assert_false(space.intersect_ray(q).is_empty(), "a bridge between %s and %s" % [a, b])

func test_falling_off_puts_you_back():
	hs.persona.global_position = Vector3(500, -200, 500)
	hs._physics_process(1.0 / 60.0)
	assert_gt(hs.persona.global_position.y, -10.0)

func test_ic_avatars_animate_and_show_their_reach():
	_log_on()
	rs.tally.add(5)
	var av: ICAvatar = hs.avatars.values()[0]
	assert_true(av.anim.has_animation("idle"))
	assert_true(av.anim.has_animation("hunt"))
	hs._physics_process(1.0 / 60.0)
	assert_almost_eq(av.cone.scale.z * 9.0, rs.detection_radius(), 0.01)

func test_movement_programs_on_the_deck_are_loaded():
	var d: DeckDef = (load("res://data/deck_premade.tres") as DeckDef).duplicate(true)
	var p := ProgramDef.new()
	p.id = &"blink"
	p.rating = 4
	d.programs.append(p)
	var rs2 := RunState.new(load("res://data/job_halvorsen_ledger.tres"), load("res://data/decker_premade.tres"), d, Dice.new(1))
	var hs2: HostScene = preload("res://scenes/host/host_scene.tscn").instantiate()
	add_child_autofree(hs2)
	hs2.setup(rs2)
	var ids := hs2.persona.programs.map(func(pr): return pr.id)
	assert_eq(ids, [&"overclock", &"blink"])   # the pre-made Overclock, then the added one

func test_freeze_frames_you_and_the_ic():
	_log_on()
	rs.tally.add(5)
	var who: ICInstance = rs.ic[0]
	hs.begin_freeze([who])
	assert_true(hs.freeze_camera.current)
	hs.end_freeze()
	assert_true(hs.persona.camera.current)

func _floor_under(space: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.5, 0), p - Vector3(0, 2.5, 0))
	q.exclude = [hs.persona.get_rid()]
	return not space.intersect_ray(q).is_empty()

func test_no_gaps_between_rooms_and_bridges():
	await wait_physics_frames(2)
	var space := hs.get_world_3d().direct_space_state
	for n in rs.host.nodes:
		for l in n.links:
			var a := hs.room_center(n.id)
			var b := hs.room_center(l)
			var flat := Vector3(b.x - a.x, 0, b.z - a.z)
			var dir := flat.normalized()
			var ea := CathedralKit._edge_distance(dir, CathedralKit.room_size(hs._kinds[n.id]))
			var eb := flat.length() - CathedralKit._edge_distance(dir, CathedralKit.room_size(hs._kinds[l]))
			for i in 61:
				var d := flat.length() * i / 60.0
				var p := a + dir * d   # floor height: flat in rooms, ramped between
				p.y = a.y if d <= ea else (b.y if d >= eb else lerpf(a.y, b.y, (d - ea) / (eb - ea)))
				assert_true(_floor_under(space, p), "floor on the way %s -> %s at %s" % [n.id, l, p])

func test_choir_rails_leave_room_for_the_bridge():
	await wait_physics_frames(2)
	var choir: StringName = &""
	for id in hs._kinds:
		if hs._kinds[id] == &"choir":
			choir = id
	if choir == &"":
		pass_test("no choir in this host")
		return
	var space := hs.get_world_3d().direct_space_state
	var c := hs.room_center(choir)
	var half := CathedralKit.room_size(&"choir").x * 0.5
	var q := PhysicsRayQueryParameters3D.create(c + Vector3(-half - 1.5, 0.6, 0), c + Vector3(0, 0.6, 0))
	q.exclude = [hs.persona.get_rid()]
	assert_true(space.intersect_ray(q).is_empty(), "nothing blocks the way into the loft")

func test_being_put_back_is_not_a_hard_landing():
	await wait_physics_frames(2)
	watch_signals(hs.persona)
	hs.persona.global_position = Vector3(500, -200, 500)
	hs._physics_process(1.0 / 60.0)
	await wait_physics_frames(30)
	assert_signal_not_emitted(hs.persona, "noise")
