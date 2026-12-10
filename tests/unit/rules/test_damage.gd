extends GutTest

func _dice(values: Array[int]) -> Dice:
	var d := Dice.new(1)
	d.force_next(values)
	return d

func test_stage_clamps():
	assert_eq(Damage.stage(Damage.Level.DEADLY, 2), Damage.Level.DEADLY)
	assert_eq(Damage.stage(Damage.Level.LIGHT, -3), Damage.Level.NONE)
	assert_eq(Damage.stage(Damage.Level.LIGHT, 1), Damage.Level.MODERATE)

func test_boxes_table():
	assert_eq(Damage.BOXES[Damage.Level.LIGHT], 1)
	assert_eq(Damage.BOXES[Damage.Level.MODERATE], 3)
	assert_eq(Damage.BOXES[Damage.Level.SERIOUS], 6)
	assert_eq(Damage.BOXES[Damage.Level.DEADLY], 10)

func test_miss_on_zero_attack_successes():
	var r := Damage.resolve_attack(_dice([1, 2, 3]), 3, 4, 4, Damage.Level.MODERATE, 3, 3)
	assert_false(r.hit)
	assert_eq(r.boxes, 0)

func test_miss_when_evasion_ties():
	# attacker 2 successes, evader 2 successes
	var r := Damage.resolve_attack(_dice([5, 5, 1, 5, 5, 1]), 3, 4, 4, Damage.Level.MODERATE, 3, 3)
	assert_false(r.hit)

func test_two_net_successes_stage_up():
	var vals: Array[int] = [5, 5, 5, 5, 5, 5, 1, 1, 1, 2, 3]
	var r := Damage.resolve_attack(_dice(vals), 4, 4, 4, Damage.Level.MODERATE, 4, 3)
	assert_true(r.hit)
	assert_eq(r.final_level, Damage.Level.SERIOUS)
	assert_eq(r.boxes, 6)

func test_resist_stages_down():
	var vals: Array[int] = [5, 5, 5, 5, 1, 1, 1, 1, 5, 5, 5, 5]
	var r := Damage.resolve_attack(_dice(vals), 4, 4, 4, Damage.Level.MODERATE, 4, 4)
	assert_eq(r.final_level, Damage.Level.MODERATE)
	assert_eq(r.boxes, 3)

func test_resisted_to_none_is_zero_boxes():
	# 1 attack success, 0 evasion → Light; resist 2 successes → None
	var vals: Array[int] = [5, 1, 1, 5, 5]
	var r := Damage.resolve_attack(_dice(vals), 1, 4, 4, Damage.Level.LIGHT, 2, 2)
	assert_true(r.hit)
	assert_eq(r.final_level, Damage.Level.NONE)
	assert_eq(r.boxes, 0)

func test_no_evasion_pool():
	var vals: Array[int] = [5, 1]
	var r := Damage.resolve_attack(_dice(vals), 1, 4, 4, Damage.Level.MODERATE, 0, 1)
	assert_true(r.hit)
	assert_eq(r.boxes, 3)

func test_track_clamps_and_full():
	var t := ConditionTrack.new(10)
	t.apply(15)
	assert_eq(t.filled, 10)
	assert_true(t.is_full())
	t.apply(-20)
	assert_eq(t.filled, 0)

func test_wound_penalty():
	var t := ConditionTrack.new(10)
	t.apply(7)
	assert_eq(t.wound_penalty(), 2)

func test_dumpshock_hot_is_serious_base():
	var r := Damage.dumpshock(_dice([1, 2, 3, 4]), 4, true, 3)
	assert_eq(r.final_level, Damage.Level.SERIOUS)
	assert_eq(r.boxes, 6)

func test_dumpshock_cold_moderate_resisted():
	# power 6; two successes stage down to Light
	var r := Damage.dumpshock(_dice([6, 1, 6, 1, 1, 1]), 4, false, 3)
	assert_eq(r.final_level, Damage.Level.LIGHT)
