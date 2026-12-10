extends GutTest

var grid: Grid
var job: JobDef

func before_each():
	job = load("res://data/job_halvorsen_ledger.tres")
	grid = preload("res://scenes/grid/grid.tscn").instantiate()
	grid.setup(job)
	add_child_autofree(grid)

func test_builds_four_icons_and_persona():
	assert_not_null(grid.icon_area("Kessler-Mori Financial"))
	assert_not_null(grid.persona)

func test_interact_at_kessler_mori_chooses_host():
	watch_signals(grid)
	grid.set_near("Kessler-Mori Financial")
	assert_true(grid.try_interact())
	assert_signal_emitted_with_parameters(grid, "host_chosen", [job.host])

func test_other_icons_have_no_contract():
	watch_signals(grid)
	grid.set_near("Redline Clinic")
	assert_false(grid.try_interact())
	assert_signal_not_emitted(grid, "host_chosen")
	assert_signal_emitted(grid, "message")

func test_interact_far_from_icons_does_nothing():
	assert_false(grid.try_interact())

func test_you_stand_on_the_street():
	await wait_physics_frames(3)
	for i in 30:
		grid.persona.step(1.0 / 60.0)
	assert_true(grid.persona.is_on_floor())
	assert_almost_eq(grid.persona.global_position.y, 0.0, 0.2)

func test_highways_can_be_ridden():
	assert_gte(grid.highways.size(), 3)
	for h in grid.highways:
		assert_true(h.is_in_group(Runner.RAIL_GROUP))

func test_the_avenue_to_kessler_mori_is_open():
	var space := grid.get_world_3d().direct_space_state
	await wait_physics_frames(2)
	var q := PhysicsRayQueryParameters3D.create(Vector3(0, 1.0, 15), Vector3(0, 1.0, -205))
	q.exclude = [grid.persona.get_rid()]
	assert_true(space.intersect_ray(q).is_empty(), "nothing blocks the street")
