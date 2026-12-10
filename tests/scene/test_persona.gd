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
