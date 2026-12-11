extends GutTest
## Buildings you walk into: every enterable kind gets a furnished room with a
## way out, its people and things to use; Main takes you in and back out.

var c: Career


func before_each():
	c = Career.new()


func _interior(nid: StringName) -> InteriorScene:
	var m := NetMap.load_default()
	var n := m.node(nid)
	var s := InteriorScene.new().setup(n, c, m.district(n.district).color)
	add_child_autofree(s)
	return s


func _uses(s: InteriorScene) -> Array:
	var out := []
	for a in s.find_children("Use_*", "Area3D", false, false):
		out.append(a.get_meta("use"))
	return out


func test_every_enterable_node_builds_a_room_with_a_door():
	var m := NetMap.load_default()
	for nid in m.nodes:
		if not InteriorScene.enterable(m.node(nid).kind):
			continue
		var s := _interior(nid)
		var kinds := _uses(s).map(func(u): return String(u.kind))
		assert_has(kinds, "exit", String(nid))
		assert_true(kinds.has("panel") or kinds.has("talk"), "%s has something to use" % nid)
		assert_not_null(s.persona, String(nid))
		s.free()


func test_lounge_has_its_regulars_inside():
	var s := _interior(&"sprawl_chat")
	var handles := _uses(s).filter(func(u): return u.kind == "talk").map(func(u): return u.handle)
	for h in Lounges.people("sprawl_chat"):
		assert_has(handles, h)
	var got := []
	s.talk_used.connect(func(info): got.append(info.handle))
	s.set_near("VOLTA")
	assert_true(s.try_use())
	assert_eq(got, ["VOLTA"])


func test_server_room_uses():
	var s := _interior(&"sprawl_safehouse")
	var panels := []
	s.panel_used.connect(func(k, _n): panels.append(k))
	s.set_near("Terminal")
	s.try_use()
	s.set_near("Intel wall")
	s.try_use()
	assert_eq(panels, [&"safehouse", &"intel"])
	var left := [false]
	s.exit_requested.connect(func(): left[0] = true)
	s.set_near("Leave")
	s.try_use()
	assert_true(left[0])


func test_bazaar_stalls_open_the_market():
	var s := _interior(&"harbour_bazaar")
	var stalls := _uses(s).filter(func(u): return u.kind == "panel" and u.panel == "bazaar")
	assert_gte(stalls.size(), 6)
	assert_eq(String(stalls[0].node), "harbour_bazaar")


func test_main_walks_you_in_and_out():
	var main: Main = load("res://scenes/main/main.tscn").instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	main.career = c
	main.look = c.look
	main.enter_deepnet()
	await wait_process_frames(2)
	main.open_node_panel(&"sprawl_chat")
	await wait_process_frames(2)
	assert_eq(main.state, &"interior")
	assert_true(main.world is InteriorScene)
	(main.world as InteriorScene).set_near("Room chat")
	(main.world as InteriorScene).try_use()
	await wait_process_frames(2)
	assert_true(main.node_panel is ChatPanel)
	main.close_node_panel()
	main.leave_interior()
	await wait_process_frames(2)
	assert_eq(main.state, &"grid")
	var g: Grid = main.world
	assert_lt(g.persona.global_position.distance_to(g.map.node(&"sprawl_chat").pos), 10.0)


func test_decor_builds():
	var root := Node3D.new()
	add_child_autofree(root)
	var t := Decor.holo_tree(root, Vector3.ZERO, Color.CYAN, 6.0, 3)
	assert_gt(t.get_child_count(), 8, "branches")
	for k in 4:
		Decor.tower_variant(root, Vector3(k * 30, 0, 0), 12.0, 60.0, k, CityKit.tower_material(), Color.RED)
	assert_gt(root.find_children("*", "StaticBody3D", true, false).size(), 3)
