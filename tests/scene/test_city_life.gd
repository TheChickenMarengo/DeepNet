extends GutTest
## The city beyond and above: horizon towers, sky traffic, leviathans, crowds.

var c: Career


func _grid() -> Grid:
	c = Career.create("Vex", load("res://data/decker_premade.tres"), &"balanced")
	var g: Grid = preload("res://scenes/grid/grid.tscn").instantiate()
	g.setup(null)
	g.career = c
	add_child_autofree(g)
	return g


func test_everything_is_built():
	var g := _grid()
	await wait_process_frames(2)
	var life := g.life
	assert_not_null(life)
	assert_gt(life.horizon.multimesh.instance_count, 50, "a megacity on the horizon")
	assert_gt(life.lanes.size(), 2, "sky traffic")
	assert_gt(life.leviathans.size(), 0, "something huge in the sky")
	assert_gt(life.crowds.size(), 2, "people in the districts")
	assert_eq(g.persona.camera.far, CityLife.CAMERA_FAR, "you can see the horizon")


func test_horizon_stays_outside_the_districts():
	var g := _grid()
	await wait_process_frames(1)
	assert_eq(g.life.towers.size(), g.life.horizon.multimesh.instance_count)
	for i in g.life.towers.size():
		var p: Vector3 = g.life.towers[i]
		assert_gte(Vector2(p.x - CityLife.CENTER.x, p.z - CityLife.CENTER.z).length(), CityLife.RING_MIN - 1.0)
		assert_eq(g.map.district_at(p), &"", "tower %d is out past the districts" % i)


func test_things_move():
	var g := _grid()
	await wait_process_frames(2)
	var life := g.life
	var lane: Dictionary = life.lanes[0]
	var before: float = lane.offsets[0]
	var head: Node3D = life.leviathans[0].segments[0]
	var h0 := head.global_position
	await wait_seconds(0.5)
	var moved := absf(float(lane.offsets[0]) - before)
	moved = minf(moved, float(lane.length) - moved)      # it may have looped round
	assert_gt(moved, 5.0, "craft fly")
	assert_gt(head.global_position.distance_to(h0), 1.0, "leviathans swim")


func test_crowds_stay_out_of_buildings():
	var g := _grid()
	await wait_process_frames(2)
	for crowd in g.life.crowds:
		for w in crowd.walkers:
			if not (w.arc as Array).is_empty():
				for a in [w.arc[0], w.arc[1]]:
					assert_gt(sin(a), 0.0, "walk-in nodes: people stay in front of the door")
