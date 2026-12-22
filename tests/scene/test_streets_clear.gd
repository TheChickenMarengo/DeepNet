extends GutTest
## Every street, queue and gathering spot is free of buildings.

const BODY := 0.4


func test_nothing_solid_in_the_way():
	var g: Grid = preload("res://scenes/grid/grid.tscn").instantiate()
	g.setup(null)
	add_child_autofree(g)
	g.set_process(false)
	g.set_physics_process(false)      # or it unloads the districts you aren't in
	var space := g.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = BODY
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.exclude = [g.persona.get_rid()]
	for did in [&"core", &"sprawl", &"harbour", &"strip"]:
		g._ensure_district(did)
		await wait_physics_frames(3)
		assert_true(g.districts.has(did))
		var s := StreetMap.create(g.map, did)
		var dice := Dice.new(11)
		for a in s.stops:
			for b in g.map.node(a).links:
				if String(a) > String(b) or not s.stops.has(b):
					continue
				var p := s.path(a, b)
				assert_eq(s.path_room(a, b).size(), p.size() - 1, "%s to %s: side room for every leg" % [a, b])
				for k in p.size() - 1:
					q.transform.origin = p[k] + Vector3.UP
					q.motion = p[k + 1] - p[k]
					var hit := space.cast_motion(q)
					assert_eq(hit[0], 1.0, "%s to %s, leg %d is blocked" % [a, b, k])
			q.motion = Vector3.ZERO
			var inside := 0
			for i in 60:
				q.transform.origin = s.gather_spot(a, dice) + Vector3.UP
				inside += 1 if not space.intersect_shape(q, 1).is_empty() else 0
			assert_eq(inside, 0, "people gathering at %s stand clear" % a)
			if s.is_gate(a):
				for i in 6:
					q.transform.origin = s.queue_spot(a, i) + Vector3.UP
					assert_true(space.intersect_shape(q, 1).is_empty(), "queue spot %d at %s" % [i, a])
