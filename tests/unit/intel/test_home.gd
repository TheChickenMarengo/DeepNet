extends GutTest
## Your server as a home: tiers, storage, furniture, themes, pets, trophies.

var c: Career


func before_each():
	c = Career.new()
	c.credits = 50000


func test_tiers_grow_the_room_and_storage():
	assert_eq(Trade.space(c), Trade.SPACE)
	assert_true(Home.upgrade(c))
	assert_eq(Trade.space(c), Trade.SPACE + 10)
	assert_true(Home.upgrade(c))
	assert_false(Home.upgrade(c), "no tier above Private cluster")
	assert_gt(Home.size(c).x, Home.TIERS[0].size.x)
	assert_eq(c.credits, 50000 - 3000 - 9000)


func test_buying_items_and_themes():
	assert_true(Home.buy(c, "koi_tank"))
	assert_false(Home.buy(c, "koi_tank"), "once")
	assert_false(Home.buy(c, "jacuzzi"))
	assert_true(Home.set_theme(c, "ice"))
	assert_eq(Home.theme_colour(c), Home.THEMES["ice"].colour)


func test_pets_are_bought_once_and_swapped_free():
	assert_true(Home.get_pet(c, "cat"))
	var after := c.credits
	assert_true(Home.get_pet(c, "orb"))
	assert_true(Home.get_pet(c, "cat"))
	assert_eq(c.credits, after - int(Home.PETS["orb"].price))
	assert_eq(Home.pet(c), "cat")


func test_every_item_builds_in_every_tier():
	for t in Home.TIERS.size():
		c.flags["home_tier"] = t
		c.flags["home_items"] = Home.ITEMS.keys()
		c.add_item("relics", "ghostkey")
		var m := NetMap.load_default()
		var s := InteriorScene.new().setup(m.node(&"sprawl_safehouse"), c, Color.WHITE)
		add_child_autofree(s)
		var uses := s.find_children("Use_*", "Area3D", false, false).map(func(a): return a.get_meta("use").label)
		assert_has(uses, "Decorate")
		assert_has(uses, "Your cabinet")
		assert_lt(abs(s.size.x - Home.size(c).x), 0.01)
		s.free()


func test_trophy_wall_lists_your_wins():
	c.add_item("relics", "patchwork")
	c.add_item("deckers_beaten", "sparkplug")
	c.add_item("trophies", "gate_redline")
	var t := Home.trophies(c)
	assert_eq(t.size(), 3)
	assert_string_contains(" ".join(t), "Patchwork")


func test_home_panel_and_pet_follow():
	var p: HomePanel = NodePanels.make(&"home", {"id": &"home", "label": "Decorate"}, c)
	add_child_autofree(p)
	await wait_process_frames(1)
	(p.find_child("Pet_fox", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	assert_eq(Home.pet(c), "fox")
	var who := Node3D.new()
	add_child_autofree(who)
	var pet := PetDaemon.make("fox", who)
	add_child_autofree(pet)
	who.global_position = Vector3(100, 0, 0)
	await wait_process_frames(3)
	assert_lt(pet.global_position.distance_to(who.global_position), 5.0, "catches up when you travel")
