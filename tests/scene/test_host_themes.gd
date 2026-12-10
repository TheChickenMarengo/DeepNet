extends GutTest
## Every host, in every layout: floors in every room, no gaps along passages,
## the data store in the vault, and solid ground at the entrance.

const CASES := [
	["res://data/host_kessler_mori.tres", 0],
	["res://data/host_kessler_mori.tres", 1],
	["res://data/host_redline.tres", 0],
	["res://data/host_rustjaw.tres", 0],
]

func _build(path: String, layout: int) -> HostScene:
	var h: HostDef = load(path)
	var j := JobDef.new()
	j.host = h
	j.file_node = h.vault_node()
	j.file_size = 1
	j.layout = layout
	var rs := RunState.new(j, load("res://data/decker_premade.tres"), load("res://data/deck_premade.tres"), Dice.new(1))
	var hs: HostScene = preload("res://scenes/host/host_scene.tscn").instantiate()
	add_child_autofree(hs)
	hs.setup(rs)
	return hs

func _floor_under(hs: HostScene, p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.5, 0), p - Vector3(0, 2.5, 0))
	q.exclude = [hs.persona.get_rid()]
	return not hs.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func test_every_host_is_whole():
	for c in CASES:
		var hs := _build(c[0], c[1])
		await wait_physics_frames(2)
		var name := "%s/%d" % [String(c[0]).get_file(), c[1]]
		assert_eq(hs.rooms.size(), hs.run.host.nodes.size(), name)
		assert_eq(hs.theme.layout, c[1], name)
		for id in hs.rooms:
			assert_true(_floor_under(hs, hs.room_center(id)), "%s: floor in %s" % [name, id])
		for n in hs.run.host.nodes:
			for l in n.links:
				var a := hs.room_center(n.id)
				var b := hs.room_center(l)
				var flat := Vector3(b.x - a.x, 0, b.z - a.z)
				var dir := flat.normalized()
				var ea := HostTheme.edge_distance(dir, hs.theme.room_size(hs._kinds[n.id]))
				var eb := flat.length() - HostTheme.edge_distance(dir, hs.theme.room_size(hs._kinds[l]))
				for i in 41:
					var d := flat.length() * i / 40.0
					var p := a + dir * d
					p.y = a.y if d <= ea else (b.y if d >= eb else lerpf(a.y, b.y, (d - ea) / (eb - ea)))
					assert_true(_floor_under(hs, p), "%s: floor %s -> %s at %s" % [name, n.id, l, p])
				var slope := rad_to_deg(atan2(absf(b.y - a.y), maxf(eb - ea, 0.01)))
				assert_lt(slope, 45.0, "%s: %s -> %s walkable slope" % [name, n.id, l])
		assert_eq(hs.get_node("DataStore").position, hs.room_center(hs.run.job.file_node), name)
		hs.queue_free()

func test_you_stand_in_every_entrance():
	for c in CASES:
		var hs := _build(c[0], c[1])
		await wait_physics_frames(3)
		for i in 40:
			hs.persona.step(1.0 / 60.0)
		assert_true(hs.persona.is_on_floor(), "%s/%d entrance floor" % [String(c[0]).get_file(), c[1]])
		hs.queue_free()

func test_new_hosts_open_from_their_gates():
	var m := NetMap.load_default()
	assert_eq(m.host_def(&"gate_redline").display_name, "Redline Clinic")
	assert_eq(m.host_def(&"gate_rustjaw").grade, 2)
