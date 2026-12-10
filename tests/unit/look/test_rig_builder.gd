extends GutTest
## RigBuilder dresses the animated CC0 body as a Street ghost or Vector punk.

var deck: DeckDef

func before_each():
	deck = (load("res://data/deck_premade.tres") as DeckDef).duplicate(true)

func _ghost() -> PersonaLook:
	return PersonaLook.default_look()

func _punk() -> PersonaLook:
	var l := PersonaLook.default_look()
	l.kit = &"punk"
	return l.clamped()

func _build(l: PersonaLook, d: DeckDef = null, web := false) -> Node3D:
	return autofree(RigBuilder.build(l, d, web))

func _shaders(n: Node) -> int:
	var count := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m = mi.material_override
		while m != null:
			if m is ShaderMaterial:
				count += 1
			m = m.next_pass
	return count

func _has(root: Node, name: String) -> bool:
	return root.find_child(name, true, false) != null

func test_builds_an_animated_body():
	var r := _build(_ghost())
	assert_not_null(RigBuilder.animation_player(r))
	assert_eq(r.find_children("*", "Skeleton3D", true, false).size(), 1)

func test_ghost_options_add_and_remove_gear():
	var l := _ghost()
	assert_true(_has(_build(l), "Coat"))
	assert_true(_has(_build(l), "Visor"))
	assert_true(_has(_build(l), "Blade"))
	l.options[&"coat"] = &"none"
	l.options[&"visor"] = &"none"
	l.options[&"back"] = &"deck"
	var r := _build(l)
	assert_false(_has(r, "Coat"))
	assert_false(_has(r, "Visor"))
	assert_false(_has(r, "Blade"))
	assert_true(_has(r, "DeckPack"))

func test_punk_crest_styles():
	var l := _punk()
	assert_eq(_build(l).find_child("Crest", true, false).get_child_count(), 6)
	l.options[&"crest"] = &"spikes"
	assert_eq(_build(l).find_child("Crest", true, false).get_child_count(), 3)
	l.options[&"crest"] = &"none"
	assert_false(_has(_build(l), "Crest"))

func test_gear_touches_follow_the_deck():
	deck.armor = 3
	deck.hot = true
	var r := _build(_ghost(), deck)
	assert_eq(r.find_child("Plating", true, false).get_child_count(), 3)
	assert_true(_has(r, "HotFlicker"))
	assert_true(_has(r, "MaskShimmer"))

func test_hidden_gear_and_no_deck_add_nothing():
	deck.hot = true
	var l := _ghost()
	l.show_gear = false
	var r := _build(l, deck)
	assert_false(_has(r, "Plating"))
	assert_false(_has(r, "HotFlicker"))
	assert_false(_has(_build(_ghost()), "Plating"))

func test_plating_is_capped():
	deck.armor = 12
	assert_eq(_build(_punk(), deck).find_child("Plating", true, false).get_child_count(), RigBuilder.MAX_PLATES)

func test_sigil_patch_has_three_layers():
	assert_eq(_build(_ghost()).find_child("Sigil", true, false).get_child_count(), 3)

func test_web_build_uses_no_shaders():
	assert_gt(_shaders(_build(_ghost())), 0)
	assert_gt(_shaders(_build(_punk())), 0)
	assert_eq(_shaders(_build(_ghost(), null, true)), 0)
	assert_eq(_shaders(_build(_punk(), null, true)), 0)

func test_height_scales_the_body():
	var l := _ghost()
	l.height = 1.1
	assert_almost_eq(_build(l).scale.y, 1.1, 0.001)

func test_gear_budget():
	deck.armor = 12
	deck.hot = true
	for l in [_ghost(), _punk()]:
		var r := _build(l, deck)
		assert_lte(r.find_children("*", "MeshInstance3D", true, false).size(), RigBuilder.MAX_MESHES)
