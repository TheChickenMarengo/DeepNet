extends GutTest
## The lore shows up in the city: plots, staff with name tags, the High Stack.


func test_plots_and_staff_spots_stay_clear_of_routes():
	var m := NetMap.load_default()
	var d := District.new().setup(m, &"core", 1)
	for plot in LoreScenery.CORE_PLOTS:
		assert_false(Lore.entity(plot[0]).is_empty(), plot[0])
		assert_eq(m.district_at(plot[1]), &"core", plot[0])
		assert_true(d.is_clear(d.to_local_pos(plot[1]), 20.0, float(plot[3]) * 0.5 + 25.0), "%s plot is clear" % plot[0])
	for s in LoreScenery.STAFF_SPOTS:
		assert_gte(Lore.staff(s[0]).size(), 1, s[0])
		assert_ne(m.district_at(s[1]), &"", s[0])
	d.free()


func test_core_builds_plots_and_tagged_staff():
	var m := NetMap.load_default()
	var d := CoreDistrict.new().setup(m, &"core", 7)
	add_child_autofree(d)
	d.build()
	assert_not_null(d.find_child("Plot_valcourt", true, false))
	var staff := d.find_children("Staff_*", "", true, false)
	assert_gte(staff.size(), 3)
	var tag := staff[0].find_child("Tag", true, false) as Label3D
	assert_string_contains(tag.text, "·")


func test_high_stack_floats_over_the_core():
	var root := Node3D.new()
	add_child_autofree(root)
	var hs := LoreScenery.high_stack(root)
	assert_gt(hs.position.y, 300.0)
	assert_eq(NetMap.load_default().district_at(hs.position), &"core")


func test_licences_cap_what_your_look_shows():
	var l := PersonaLook.default_look()
	l.glow_strength = 4.0
	l.trail = &"glyphs"
	l.pulse = &"glitch"
	var s := l.licensed(0)
	assert_eq(s.glow_strength, 2.5)
	assert_eq(s.trail, &"particles")
	assert_eq(s.pulse, &"breathe")
	assert_eq(l.licensed(1).trail, &"glyphs")
	assert_eq(l.licensed(2).pulse, &"glitch")
	var d := PersonaLook.default_look()
	assert_eq(d.licensed(0).to_dict(), d.to_dict(), "the default look is street-legal")


func test_buying_licences():
	var c := Career.new()
	c.credits = 20000
	assert_true(c.buy_licence())
	assert_eq(c.licence(), 1)
	assert_true(c.buy_licence())
	assert_false(c.buy_licence())
	assert_eq(c.credits, 20000 - 2500 - 9000)
