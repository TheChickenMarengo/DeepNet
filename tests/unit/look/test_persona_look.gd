extends GutTest

func test_default_look_is_humanoid_with_every_slot():
	var l := PersonaLook.default_look()
	assert_eq(l.archetype, &"humanoid")
	for slot in PersonaLook.SLOTS:
		assert_true(l.parts.has(slot), "part for %s" % slot)
		assert_true(l.surfaces.has(slot), "surface for %s" % slot)
		assert_eq(l.scale[slot], Vector3.ONE)
	assert_true(l.show_gear)
	assert_eq(l.sigil.size(), 3)

func test_clamped_limits_values():
	var l := PersonaLook.default_look()
	l.height = 5.0
	l.glow_strength = -1.0
	l.scale[&"arms"] = Vector3(0.1, 9.0, 1.0)
	l.extras[&"orbiters"] = 40
	l.pulse = &"nonsense"
	var c := l.clamped()
	assert_eq(c.height, PersonaLook.HEIGHT_MAX)
	assert_eq(c.glow_strength, 0.0)
	assert_eq(c.scale[&"arms"], Vector3(PersonaLook.SCALE_MIN, PersonaLook.SCALE_MAX, 1.0))
	assert_eq(c.extras[&"orbiters"], PersonaLook.ORBITERS_MAX)
	assert_eq(c.pulse, &"steady")
	assert_eq(l.height, 5.0, "clamped() returns a copy")

func test_round_trip():
	var l := PersonaLook.default_look()
	l.primary = Color(1, 0, 0.5)
	l.parts[&"head"] = &"head_visor"
	l.motion = &"floaty"
	l.show_gear = false
	l.sigil[1] = {"shape": &"triangle", "rotation": 30.0, "color": Color(0, 1, 0)}
	var back := PersonaLook.from_dict(l.to_dict())
	assert_eq(back.to_dict(), l.to_dict())

func test_old_dict_gets_defaults():
	var back := PersonaLook.from_dict({"version": 1, "motion": &"twitchy"})
	assert_eq(back.motion, &"twitchy")
	assert_eq(back.parts, PersonaLook.default_look().parts)
	assert_true(back.show_gear)

func test_unknown_keys_and_bad_types_ignored():
	var back := PersonaLook.from_dict({"motion": 7, "wobble": true, "parts": {"head": &"head_orb", "tail": &"x"}})
	assert_eq(back.motion, &"smooth")
	assert_eq(back.parts[&"head"], &"head_orb")
	assert_false(back.parts.has(&"tail"))

func test_bad_part_ids_fall_back_to_defaults():
	var l := PersonaLook.default_look()
	l.parts[&"head"] = &"arms_ring"     # wrong slot
	l.parts[&"legs"] = &"no_such_part"
	var c := l.clamped()
	assert_eq(c.parts[&"head"], PersonaLook.DEFAULT_PARTS[&"head"])
	assert_eq(c.parts[&"legs"], PersonaLook.DEFAULT_PARTS[&"legs"])

func test_whole_numbers_load_as_floats():
	var back := PersonaLook.from_dict({"height": 1, "glow_strength": 3})
	assert_eq(back.height, 1.0)
	assert_eq(back.glow_strength, 3.0)
