extends GutTest
## On-foot movement: driven through runner.intent, stepped by hand at 60 Hz.

const DT := 1.0 / 60.0

var runner: Runner
var course: Node3D


func _block(size: Vector3, pos: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	b.position = pos
	course.add_child(b)
	return b


func before_each():
	course = Node3D.new()
	add_child_autofree(course)
	_block(Vector3(200, 1, 200), Vector3(0, -0.5, 0))    # floor, top at y = 0
	runner = Runner.new()
	runner.use_player_input = false
	course.add_child(runner)
	runner.global_position = Vector3(0, 0.05, 0)
	await wait_physics_frames(2)    # let the physics server pick up the new bodies
	_settle()


func _settle():
	for i in 10:
		_step()


func _step(n := 1):
	for i in n:
		runner.step(DT)
		runner.intent.jump_pressed = false
		runner.intent.dash_pressed = false
		runner.intent.slide_pressed = false
		runner.intent.program_pressed = -1


func _peak_after_jump() -> float:
	var y0 := runner.global_position.y
	var peak := y0
	for i in 120:
		_step()
		peak = maxf(peak, runner.global_position.y)
	return peak - y0


func test_starts_on_the_ground():
	assert_true(runner.is_on_floor())
	assert_eq(runner.move_state, &"ground")


func test_runs_and_sprints():
	runner.intent.move = Vector2(0, 1)
	_step(90)
	var run_speed := Vector2(runner.velocity.x, runner.velocity.z).length()
	assert_almost_eq(run_speed, Runner.RUN_SPEED, 0.5)
	runner.intent.sprint = true
	_step(90)
	var sprint_speed := Vector2(runner.velocity.x, runner.velocity.z).length()
	assert_almost_eq(sprint_speed, Runner.SPRINT_SPEED, 0.5)


func test_jump_is_about_two_metres():
	runner.intent.jump_pressed = true
	runner.intent.jump_held = true
	var h := _peak_after_jump()
	assert_between(h, 1.8, 2.4)


func test_double_jump_goes_higher_and_only_once():
	runner.intent.jump_held = true
	runner.intent.jump_pressed = true
	_step(20)                         # rising
	runner.intent.jump_pressed = true
	_step()
	assert_eq(runner.jumps_used, 2)
	runner.intent.jump_pressed = true
	_step()
	assert_eq(runner.jumps_used, 2, "no third jump without Gravity Hack")
	var peak := runner.global_position.y
	for i in 90:
		_step()
		peak = maxf(peak, runner.global_position.y)
	assert_gt(peak, 3.2)


func test_coyote_time_lets_you_jump_just_off_a_ledge():
	runner.global_position = Vector3(0, 0.05, 0)
	_block(Vector3(200, 1, 200), Vector3(0, -40, 0))     # a low ground far below
	course.get_child(0).queue_free()                    # remove the floor: walking off a ledge
	await get_tree().process_frame
	_step(3)                                            # now falling for ~0.05 s
	runner.intent.jump_pressed = true
	_step()
	assert_gt(runner.velocity.y, 5.0)


func test_air_dash_once_per_jump_and_loud():
	watch_signals(runner)
	runner.intent.jump_pressed = true
	_step(10)
	runner.intent.move = Vector2(1, 0)
	runner.intent.dash_pressed = true
	_step()
	assert_eq(runner.move_state, &"dash")
	assert_gt(Vector2(runner.velocity.x, runner.velocity.z).length(), 20.0)
	assert_signal_emitted(runner, "noise")
	_step(15)
	runner.intent.dash_pressed = true
	_step()
	assert_ne(runner.move_state, &"dash", "one air dash per jump")


func test_slide_only_from_a_sprint():
	runner.intent.move = Vector2(0, 1)
	_step(60)
	runner.intent.slide_pressed = true
	_step()
	assert_ne(runner.move_state, &"slide")
	runner.intent.sprint = true
	_step(60)
	runner.intent.slide_pressed = true
	_step()
	assert_eq(runner.move_state, &"slide")
	assert_gt(Vector2(runner.velocity.x, runner.velocity.z).length(), Runner.SPRINT_SPEED)


func test_wall_run_holds_you_up_then_runs_out():
	_block(Vector3(1, 20, 60), Vector3(1.0, 10, -30))     # a wall on your right, along -Z
	runner.intent.move = Vector2(0, 1)
	runner.intent.sprint = true
	_step(40)
	runner.intent.move = Vector2(0.4, 1)                  # lean into the wall
	runner.intent.jump_pressed = true
	runner.intent.jump_held = true
	var ran := false
	for i in 40:
		_step()
		if runner.move_state == &"wallrun":
			ran = true
			assert_gt(runner.velocity.y, -Runner.WALLRUN_MAX_FALL - 0.01)
	assert_true(ran, "caught the wall")
	_step(90)
	assert_ne(runner.move_state, &"wallrun", "wall runs run out")


func test_vaults_low_obstacles():
	_block(Vector3(4, 1.0, 1), Vector3(0, 0.5, -6))
	runner.intent.move = Vector2(0, 1)
	runner.intent.sprint = true
	for i in 90:
		_step()
	assert_lt(runner.global_position.z, -7.0, "got over the low wall")


func test_hard_landing_is_loud():
	runner.global_position = Vector3(0, 9, 0)
	watch_signals(runner)
	_step(90)
	assert_true(runner.is_on_floor())
	assert_signal_emitted(runner, "noise")


func test_blink_jumps_forward_by_its_distance():
	runner.load_program(&"blink", 4)
	var z0 := runner.global_position.z
	runner.intent.program_pressed = 0
	_step()
	assert_almost_eq(z0 - runner.global_position.z, MovePrograms.blink_distance(4), 0.3)


func test_fizzled_program_does_nothing_but_cools_down():
	runner.load_program(&"blink", 4)
	runner.program_handler = func(id: StringName) -> MoveResult:
		var r := MoveResult.new()
		r.program = id
		r.ran = false
		return r
	var z0 := runner.global_position.z
	runner.intent.program_pressed = 0
	_step()
	assert_almost_eq(runner.global_position.z, z0, 0.05)
	assert_gt(runner.cooldown_left(&"blink"), 0.0)


func test_overclock_raises_speed_for_its_duration():
	runner.load_program(&"overclock", 4)
	runner.intent.move = Vector2(0, 1)
	runner.intent.sprint = true
	runner.intent.program_pressed = 0
	_step(90)
	var fast := Vector2(runner.velocity.x, runner.velocity.z).length()
	assert_almost_eq(fast, Runner.SPRINT_SPEED * MovePrograms.speed_multiplier(4), 0.6)
	_step(int(60 * MovePrograms.duration(&"overclock", 4)) + 60)
	var after := Vector2(runner.velocity.x, runner.velocity.z).length()
	assert_almost_eq(after, Runner.SPRINT_SPEED, 0.6)


func test_gravity_hack_gives_a_third_jump():
	runner.load_program(&"gravity", 4)
	runner.intent.program_pressed = 0
	_step()
	runner.intent.jump_held = true
	for k in 3:
		runner.intent.jump_pressed = true
		_step(12)
	assert_eq(runner.jumps_used, 3)


func test_programs_wait_for_their_cooldown():
	runner.load_program(&"blink", 4)
	runner.intent.program_pressed = 0
	_step()
	var z1 := runner.global_position.z
	runner.intent.program_pressed = 0
	_step()
	assert_almost_eq(runner.global_position.z, z1, 0.05)


func test_rides_a_data_highway():
	var path := Path3D.new()
	var c := Curve3D.new()
	c.add_point(Vector3(0, 3, 0))
	c.add_point(Vector3(0, 3, -80))
	path.curve = c
	path.add_to_group(Runner.RAIL_GROUP)
	course.add_child(path)
	runner.intent.jump_pressed = true
	runner.intent.jump_held = true
	runner.intent.move = Vector2(0, 1)
	var rode := false
	for i in 90:
		_step()
		if runner.move_state == &"ride":
			rode = true
	assert_true(rode)
	assert_lt(runner.global_position.z, -10.0)


func test_tether_zips_to_an_anchor():
	var a := Marker3D.new()
	a.add_to_group(Runner.ANCHOR_GROUP)
	course.add_child(a)
	a.global_position = Vector3(0, 8, -12)
	runner.load_program(&"tether", 4)
	runner.intent.program_pressed = 0
	_step(60)
	assert_lt(runner.global_position.distance_to(a.global_position), 2.5)


func test_blink_stops_at_a_wall():
	_block(Vector3(10, 6, 1), Vector3(0, 3, -2.5))
	await wait_physics_frames(2)
	runner.load_program(&"blink", 4)
	runner.intent.program_pressed = 0
	_step()
	assert_gt(runner.global_position.z, -2.0, "not through or inside the wall")


func test_tether_without_an_anchor_is_not_rolled():
	runner.load_program(&"tether", 3)
	var calls := [0]
	runner.program_handler = func(id: StringName) -> MoveResult:
		calls[0] += 1
		var r := MoveResult.new()
		r.program = id
		r.ran = true
		return r
	runner.intent.program_pressed = 0
	_step()
	assert_eq(calls[0], 0)
	assert_eq(runner.cooldown_left(&"tether"), 0.0)


func test_frozen_runner_does_not_drift():
	runner.global_position = Vector3(0, 5, 0)
	runner.input_enabled = false
	await wait_physics_frames(10)
	assert_almost_eq(runner.global_position.y, 5.0, 0.01)


func _long_rail() -> Path3D:
	var path := Path3D.new()
	var c := Curve3D.new()
	c.add_point(Vector3(0, 3, 0))
	c.add_point(Vector3(0, 3, -600))
	path.curve = c
	path.add_to_group(Runner.RAIL_GROUP)
	course.add_child(path)
	return path


func test_merging_with_a_stream_speeds_you_up_smoothly():
	_long_rail()
	runner.global_position = Vector3(1.2, 3.0 - Runner.BODY_CENTER, -2)
	runner.move_state = &"air"
	runner.velocity = Vector3(0, 0, -6)
	runner._try_catch_rail()
	assert_eq(runner.move_state, &"ride")
	_step(1)
	assert_gt(absf(runner.global_position.x), 0.5, "you slide onto the stream, you don't snap")
	assert_lt(runner.velocity.length(), Runner.STREAM_SPEED * 0.7, "merging starts slower")
	_step(40)
	assert_almost_eq(runner.global_position.x, 0.0, 0.05, "merged: on the stream's centre")
	assert_almost_eq(runner.velocity.length(), Runner.STREAM_SPEED, 0.5, "then full stream speed")
	runner.intent.jump_pressed = true
	_step(1)
	runner.intent.jump_pressed = false
	assert_eq(runner.move_state, &"air")
	assert_lte(Vector3(runner.velocity.x, 0, runner.velocity.z).length(), Runner.STREAM_EXIT_SPEED + 0.01, "thrown out at a speed you can control")
