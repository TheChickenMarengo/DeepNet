extends GutTest
## Atmosphere: district-coloured air, light shafts, living signs, room haze.


func test_the_air_takes_the_district_colour():
	var g: Grid = preload("res://scenes/grid/grid.tscn").instantiate()
	g.setup(null)
	add_child_autofree(g)
	await wait_process_frames(2)
	g.persona.global_position = Vector3(1150, 0.1, -60)
	for i in 120:
		g._tick_air(0.1)
	var want: Color = Grid.DISTRICT_FOG[&"harbour"][0]
	assert_almost_eq(g.env.fog_light_color.g, want.g, 0.02)
	assert_gt(g.env.fog_light_color.b, g.env.fog_light_color.r, "teal in the Harbour")


func test_light_shaft_points_where_asked_and_sweeps():
	var root := Node3D.new()
	add_child_autofree(root)
	var sh := Decor.light_shaft(root, Vector3.ZERO, Vector3.DOWN, 10.0, 2.0, Color.WHITE, 0.3)
	assert_true(sh.is_in_group(&"sweep"))
	var tip: Vector3 = sh.basis * Vector3(0, 0, -1)
	assert_almost_eq(tip.y, -1.0, 0.01, "shines down")


func test_signs_get_an_animation():
	var d := District.new().setup(NetMap.load_default(), &"core", 1)
	add_child_autofree(d)
	var kinds := {}
	for i in 40:
		var l := d.add_sign("SIGN %d" % i, Vector3(i, 0, 0), Color.RED)
		kinds[int(l.get_meta("anim"))] = true
	assert_gte(kinds.size(), 5, "steady, buzzing, scrolling, broken and pulsing signs")


func test_rooms_have_haze_shafts_and_dust():
	var c := Career.new()
	var m := NetMap.load_default()
	var s := InteriorScene.new().setup(m.node(&"sprawl_chat"), c, Color.MAGENTA)
	add_child_autofree(s)
	assert_not_null(s.find_child("Dust", true, false))
	assert_gte(s.find_children("Shaft*", "", false, false).size() + s.get_children().filter(func(n): return String(n.name).begins_with("Shaft") or String(n.name).contains("Shaft")).size(), 1)
	var env: WorldEnvironment = s.find_children("*", "WorldEnvironment", false, false)[0]
	assert_true(env.environment.fog_enabled)
