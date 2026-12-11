extends GutTest
## The internet touches: addresses on nodes, AI assistants, cookie drones.


func test_every_node_has_an_address():
	var m := NetMap.load_default()
	for nid in m.nodes:
		assert_true(m.node(nid).has("address"), String(nid))


func test_assistant_builds_with_a_tag():
	var root := Node3D.new()
	add_child_autofree(root)
	var a := NetTouches.assistant(root, Vector3.ZERO, "GIGI", "licensed gig assistant")
	assert_eq(String(a.name), "Assistant_GIGI")
	assert_not_null(a.find_child("*", false, false))


func test_cookie_drones_follow_you_in_the_core_only():
	var g: Grid = preload("res://scenes/grid/grid.tscn").instantiate()
	g.setup(null)
	add_child_autofree(g)
	await wait_process_frames(3)
	g.persona.global_position = Vector3(0, 0.1, 20)
	await wait_process_frames(3)
	assert_true(g.touches.drones[0].visible, "core")
	g.persona.global_position = Vector3(-1100, 0.1, -100)
	await wait_process_frames(3)
	assert_false(g.touches.drones[0].visible, "tangle")
