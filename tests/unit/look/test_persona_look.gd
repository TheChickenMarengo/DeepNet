extends GutTest
## PersonaLook v2: a style kit (Street ghost or Vector punk) with its options.

func test_default_is_a_street_ghost():
	var l := PersonaLook.default_look()
	assert_eq(l.version, 2)
	assert_eq(l.kit, &"ghost")
	for k in PersonaLook.KIT_OPTIONS[&"ghost"]:
		assert_true(l.options.has(k), "option %s" % k)
	assert_true(l.show_gear)
	assert_eq(l.sigil.size(), 3)

func test_switching_kit_fills_its_options():
	var l := PersonaLook.default_look()
	l.kit = &"punk"
	var c := l.clamped()
	for k in PersonaLook.KIT_OPTIONS[&"punk"]:
		assert_true(c.options.has(k), "punk option %s" % k)

func test_clamped_limits_values():
	var l := PersonaLook.default_look()
	l.kit = &"nonsense"
	l.height = 5.0
	l.glow_strength = -1.0
	l.pulse = &"nope"
	var c := l.clamped()
	assert_eq(c.kit, &"ghost")
	assert_eq(c.height, PersonaLook.HEIGHT_MAX)
	assert_eq(c.glow_strength, 0.0)
	assert_eq(c.pulse, &"steady")
	assert_eq(l.height, 5.0, "clamped() returns a copy")

func test_options_are_clamped_to_their_spec():
	var l := PersonaLook.default_look()
	l.kit = &"punk"
	l = l.clamped()
	l.options[&"crest"] = &"antlers"
	l.options[&"crest_height"] = 9.0
	var c := l.clamped()
	assert_eq(c.options[&"crest"], PersonaLook.KIT_OPTIONS[&"punk"][&"crest"].values[0])
	assert_eq(c.options[&"crest_height"], PersonaLook.KIT_OPTIONS[&"punk"][&"crest_height"].max)

func test_round_trip():
	var l := PersonaLook.default_look()
	l.kit = &"punk"
	l = l.clamped()
	l.primary = Color(1, 0, 0.5)
	l.motion = &"floaty"
	l.show_gear = false
	l.sigil[1] = {"shape": &"triangle", "rotation": 30.0, "color": Color(0, 1, 0)}
	var back := PersonaLook.from_dict(l.to_dict())
	assert_eq(back.to_dict(), l.to_dict())

func test_v1_look_migrates_keeping_colours_and_sigil():
	var v1 := {"version": 1, "parts": {"head": &"head_helm"}, "primary": Color(0.9, 0.2, 0.1),
		"accent": Color(0.1, 0.2, 0.9), "glow": Color(0.3, 0.9, 0.3), "trail": &"ribbon", "motion": &"twitchy",
		"show_gear": false, "sigil": [{"shape": &"square", "rotation": 45.0, "color": Color(1, 1, 0)}]}
	var l := PersonaLook.from_dict(v1)
	assert_eq(l.version, 2)
	assert_eq(l.kit, &"ghost")
	assert_eq(l.primary, Color(0.9, 0.2, 0.1))
	assert_eq(l.trail, &"ribbon")
	assert_eq(l.motion, &"twitchy")
	assert_false(l.show_gear)
	assert_eq(l.sigil[0]["shape"], &"square")

func test_unknown_keys_and_bad_types_ignored():
	var back := PersonaLook.from_dict({"motion": 7, "wobble": true, "kit": &"punk", "options": {"crest": &"spikes", "tail": 1}})
	assert_eq(back.motion, &"smooth")
	assert_eq(back.kit, &"punk")
	assert_eq(back.options[&"crest"], &"spikes")
	assert_false(back.options.has(&"tail"))

func test_whole_numbers_load_as_floats():
	var back := PersonaLook.from_dict({"height": 1, "glow_strength": 3})
	assert_eq(back.height, 1.0)
	assert_eq(back.glow_strength, 3.0)
