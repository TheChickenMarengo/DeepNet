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
