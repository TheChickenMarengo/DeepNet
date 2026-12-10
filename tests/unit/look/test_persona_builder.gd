extends GutTest

var deck: DeckDef

func before_each():
	deck = (load("res://data/deck_premade.tres") as DeckDef).duplicate(true)

func _meshes(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out

func _shaders(n: Node) -> int:
	var count := 0
	for m in _meshes(n):
		if m.material_override is ShaderMaterial:
			count += 1
	return count

func _describe(n: Node, depth := 0) -> String:
	var s := "%s%s %s" % ["  ".repeat(depth), n.name, n.get_class()]
	if n is Node3D:
		s += " %s %s %s" % [n.position, n.rotation, n.scale]
	if n is MeshInstance3D:
		s += " %s" % n.mesh.get_class()
	s += "\n"
	for c in n.get_children():
		s += _describe(c, depth + 1)
	return s

func _biggest() -> PersonaLook:
	var l := PersonaLook.default_look()
	l.parts = {&"head": &"head_mask", &"torso": &"torso_plated", &"arms": &"arms_ring",
		&"legs": &"legs_hound", &"back": &"back_pack"}
	l.extras = {&"wings": &"feather", &"halo": &"crown", &"orbiters": 6, &"orbiter_shape": &"prism", &"aura": true}
	for layer in l.sigil:
		layer["shape"] = &"ring"
	return l

func test_slots_built():
	var b: Node3D = autofree(PersonaBuilder.build(PersonaLook.default_look()))
	for n in ["Head", "Torso", "Arms", "Legs", "Back"]:
		assert_not_null(b.get_node_or_null(n), n)

func test_mirrored_arms_have_two_sides():
	var b: Node3D = autofree(PersonaBuilder.build(PersonaLook.default_look()))
	assert_not_null(b.get_node_or_null("Arms/Right"))
	assert_not_null(b.get_node_or_null("Arms/Left"))
	assert_lt(b.get_node("Arms/Left").position.x, 0.0)

func test_mesh_budget():
	var heavy := deck.duplicate(true)
	heavy.armor = 12
	heavy.hot = true
	var b: Node3D = autofree(PersonaBuilder.build(_biggest(), heavy))
	assert_lte(_meshes(b).size(), PersonaBuilder.MAX_MESHES)

func test_armour_plates_match_rating():
	deck.armor = 3
	var b: Node3D = autofree(PersonaBuilder.build(PersonaLook.default_look(), deck))
	assert_eq(b.get_node("Gear/Plates").get_child_count(), 3)

func test_hot_deck_flickers_and_mask_shimmers():
	deck.hot = true
	var b: Node3D = autofree(PersonaBuilder.build(PersonaLook.default_look(), deck))
	assert_not_null(b.get_node_or_null("Gear/HotFlicker"))
	assert_not_null(b.get_node_or_null("Gear/MaskShimmer"))

func test_hidden_gear_adds_nothing():
	deck.hot = true
	var l := PersonaLook.default_look()
	l.show_gear = false
	var b: Node3D = autofree(PersonaBuilder.build(l, deck))
	assert_null(b.get_node_or_null("Gear"))

func test_no_deck_no_gear():
	var b: Node3D = autofree(PersonaBuilder.build(PersonaLook.default_look()))
	assert_null(b.get_node_or_null("Gear"))

func test_surfaces_use_shaders_on_desktop_only():
	var l := PersonaLook.default_look()
	l.surfaces[&"torso"] = &"wire"
	l.surfaces[&"head"] = &"smoke"
	var desk: Node3D = autofree(PersonaBuilder.build(l))
	assert_gt(_shaders(desk), 0)
	var web: Node3D = autofree(PersonaBuilder.build(l, null, true))
	assert_eq(_shaders(web), 0)

func test_deterministic():
	var a: Node3D = autofree(PersonaBuilder.build(_biggest(), deck))
	var b: Node3D = autofree(PersonaBuilder.build(_biggest(), deck))
	assert_eq(_describe(a), _describe(b))

func test_height_scales_body():
	var l := PersonaLook.default_look()
	l.height = 1.2
	var b: Node3D = autofree(PersonaBuilder.build(l))
	assert_almost_eq(b.scale.y, 1.2, 0.001)

func test_extras_and_sigil():
	var b: Node3D = autofree(PersonaBuilder.build(_biggest()))
	assert_eq(b.get_node("Extras/Orbiters").get_child_count(), 6)
	assert_not_null(b.get_node_or_null("Extras/Wings"))
	assert_not_null(b.get_node_or_null("Extras/Halo"))
	assert_not_null(b.get_node_or_null("Extras/Aura"))
	assert_eq(b.get_node("Torso/Sigil").get_child_count(), 3)

func test_every_extra_option_builds():
	for shape in PersonaLook.ORBITER_SHAPES:
		var l := PersonaLook.default_look()
		l.extras[&"orbiters"] = 2
		l.extras[&"orbiter_shape"] = shape
		var b: Node3D = autofree(PersonaBuilder.build(l))
		assert_eq(b.get_node("Extras/Orbiters").get_child_count(), 2, String(shape))
	for w in PersonaLook.WINGS:
		for h in PersonaLook.HALOS:
			var l := PersonaLook.default_look()
			l.extras[&"wings"] = w
			l.extras[&"halo"] = h
			assert_not_null(autofree(PersonaBuilder.build(l)))

func test_steady_pulse_keeps_built_brightness():
	var l := PersonaLook.default_look()
	l.surfaces[&"torso"] = &"glass"
	l.surfaces[&"head"] = &"chrome"
	var b: Node3D = PersonaBuilder.build(l)
	add_child_autofree(b)
	var before := {}
	for m in b.materials:
		if m is StandardMaterial3D:
			before[m] = m.emission_energy_multiplier
	b._process(0.1)
	for m in before:
		assert_almost_eq(m.emission_energy_multiplier, before[m], 0.001)
