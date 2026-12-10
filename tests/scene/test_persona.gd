extends GutTest

var persona: Persona

func before_each():
	persona = preload("res://scenes/persona/persona.tscn").instantiate()
	add_child_autofree(persona)

func after_each():
	Input.action_release("move_forward")

func _fly(seconds: float):
	var frames := int(seconds * 60.0)
	for i in frames:
		persona._physics_process(1.0 / 60.0)

func test_flies_forward():
	var start := persona.global_position
	Input.action_press("move_forward")
	_fly(1.0)
	assert_gt(start.distance_to(persona.global_position), 5.0)
	assert_lt(persona.global_position.z, start.z)

func test_speed_capped():
	Input.action_press("move_forward")
	_fly(3.0)
	assert_almost_eq(persona.velocity.length(), Persona.MAX_SPEED, 0.01)

func test_no_input_when_disabled():
	persona.input_enabled = false
	var start := persona.global_position
	Input.action_press("move_forward")
	_fly(1.0)
	assert_eq(persona.global_position, start)

func test_drifts_to_stop():
	Input.action_press("move_forward")
	_fly(1.0)
	Input.action_release("move_forward")
	_fly(2.0)
	assert_lt(persona.velocity.length(), 0.5)

func test_has_camera():
	assert_not_null(persona.camera)

func test_apply_look_replaces_body():
	var old := persona.visual
	var l := PersonaLook.default_look()
	l.parts[&"head"] = &"head_helm"
	persona.apply_look(l)
	assert_ne(persona.visual, old)
	assert_not_null(persona.visual.get_node_or_null("Head"))
	assert_eq(persona.look.parts[&"head"], &"head_helm")

func test_gear_follows_deck():
	var d: DeckDef = (load("res://data/deck_premade.tres") as DeckDef).duplicate(true)
	d.armor = 2
	persona.apply_look(PersonaLook.default_look(), d)
	assert_eq(persona.visual.get_node("Gear/Plates").get_child_count(), 2)

func test_motion_styles_do_not_change_speed():
	var distances := []
	persona.position = Vector3(0, -500, 0)   # keep the shared persona out of the way
	var x := 0.0
	for style in PersonaLook.MOTIONS:
		var p: Persona = preload("res://scenes/persona/persona.tscn").instantiate()
		x += 100.0   # far apart, so the test personas never collide
		p.position = Vector3(x, 0, 0)
		add_child_autofree(p)
		var l := PersonaLook.default_look()
		l.motion = style
		p.apply_look(l)
		var start := p.global_position
		Input.action_press("move_forward")
		for i in 60:
			p._physics_process(1.0 / 60.0)
			p._process(1.0 / 60.0)
		Input.action_release("move_forward")
		distances.append(start.distance_to(p.global_position))
	assert_almost_eq(distances[1], distances[0], 0.001)
	assert_almost_eq(distances[2], distances[0], 0.001)

func test_trail_only_when_chosen():
	var l := PersonaLook.default_look()
	l.trail = &"none"
	persona.apply_look(l)
	assert_null(persona.get_node_or_null("Trail"))
	l.trail = &"ribbon"
	persona.apply_look(l)
	var t := persona.get_node_or_null("Trail")
	assert_not_null(t)
	assert_eq(t.kind, &"ribbon")
