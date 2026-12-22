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
	assert_gt(life.sim.citizens.size(), 20, "people in the district")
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


## Walks every district's people about for two minutes, checking them against
## the real walls.
func test_people_stay_out_of_buildings():
	var g := _grid()
	g.set_process(false)
	g.set_physics_process(false)
	g.life.set_process(false)
	await wait_physics_frames(1)
	var space := g.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.exclude = [g.persona.get_rid()]
	for did in [&"core", &"sprawl", &"harbour", &"strip"]:
		g._ensure_district(did)
		await wait_physics_frames(3)
		var streets := StreetMap.create(g.map, did)
		var sim := CitizenSim.create(streets, CitizenSim.mood(did), 80, 5)
		var you := streets.at(streets.stops[0]) + Vector3(0, 0, 12)
		sim.seed_mid_activity(you)
		var inside := {}
		var looked := 0
		for i in 120:
			for k in 10:
				sim.advance(0.1, you)
			for c in sim.citizens:
				if not c.seen() or c.act in [CitizenSim.Act.RIDE, CitizenSim.Act.INSIDE]:
					continue
				looked += 1
				q.transform.origin = c.pos + Vector3.UP
				for hit in space.intersect_shape(q, 1):
					inside[str(c.pos.snappedf(1.0))] = "%s: %s in %s" % [CitizenSim.Act.find_key(c.act), c.pos.snappedf(0.1), hit.collider.get_path()]
		assert_gt(looked, 3000)
		assert_eq(inside.size(), 0, "%s: %s" % [did, "; ".join(inside.values().slice(0, 4))])
