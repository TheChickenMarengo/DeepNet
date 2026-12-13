extends GutTest
## Riding a data stream: you dissolve into light and re-form when you leave.


func test_you_become_light_and_come_back_whole():
	var course := Node3D.new()
	add_child_autofree(course)
	var path := Path3D.new()
	var c := Curve3D.new()
	c.add_point(Vector3(0, 3, 0))
	c.add_point(Vector3(0, 3, -600))
	path.curve = c
	path.add_to_group(Runner.RAIL_GROUP)
	course.add_child(path)
	var p: Persona = preload("res://scenes/persona/persona.tscn").instantiate()
	p.use_player_input = false
	course.add_child(p)
	p.apply_look(PersonaLook.default_look(), load("res://data/deck_premade.tres"))
	await wait_process_frames(2)
	var rig: Node3D = p.animator.rig
	var size := rig.scale
	p.global_position = Vector3(0.5, 3.0 - Runner.BODY_CENTER, -2)
	p.move_state = &"air"
	p.velocity = Vector3(0, 0, -6)
	p._try_catch_rail()
	await wait_seconds(0.5)
	assert_true(p.animator.in_stream)
	assert_false(rig.visible, "merged: your body is gone")
	assert_true(p.animator.stream_form.visible, "you travel as light")
	p.intent.jump_pressed = true
	await wait_physics_frames(2)
	p.intent.jump_pressed = false
	await wait_seconds(0.5)
	assert_false(p.animator.in_stream)
	assert_true(rig.visible, "re-formed")
	assert_almost_eq(rig.scale.x, size.x, 0.01, "at your proper size")
	assert_false(p.animator.stream_form.visible)
