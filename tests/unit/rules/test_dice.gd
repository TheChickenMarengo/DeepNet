extends GutTest

func _forced(values: Array[int]) -> Dice:
	var d := Dice.new(1)
	d.force_next(values)
	return d

func test_success_counts():
	# The 6 explodes into 6 + 3 = 9.
	var r := _forced([5, 4, 2, 6, 3]).roll(4, 4)
	assert_eq(r.successes, 3)

func test_tn_above_six_needs_explosion():
	assert_eq(_forced([5, 5, 5]).roll(3, 7).successes, 0)

func test_explosion_reaches_high_tn():
	assert_eq(_forced([6, 2]).roll(1, 8).successes, 1)

func test_tn_clamped_to_two():
	var r := _forced([1, 2]).roll(2, 0)
	assert_eq(r.tn, 2)
	assert_eq(r.successes, 1)

func test_critical_failure_all_ones():
	assert_true(_forced([1, 1, 1]).roll(3, 4).critical_failure)

func test_not_critical_when_any_die_above_one():
	assert_false(_forced([1, 2, 1]).roll(3, 4).critical_failure)

func test_zero_pool_not_critical():
	var r := Dice.new(1).roll(0, 4)
	assert_eq(r.successes, 0)
	assert_false(r.critical_failure)

func test_negative_pool_is_zero():
	assert_eq(Dice.new(1).roll(-3, 4).dice.size(), 0)

func test_pool_spend_clamped():
	assert_eq(Dice.clamp_pool_spend(5, 3), 3)
	assert_eq(Dice.clamp_pool_spend(-2, 3), 0)

func test_seed_reproducible():
	assert_eq(Dice.new(42).roll(10, 4).dice, Dice.new(42).roll(10, 4).dice)

func test_d6_in_range():
	var d := Dice.new(7)
	for i in 200:
		var v := d.d6()
		assert_between(v, 1, 6)
